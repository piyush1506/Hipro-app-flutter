const express = require('express');
const router = express.Router();
const prisma = require('../prisma');
const { authenticate, requireAdmin, optionalAuth } = require('../middleware/auth');
const { resolveCity, resolveCityList, cityMatches } = require('../utils/city');

function normalizeSection(raw) {
  const sec = String(raw || '').toLowerCase().trim();
  if (sec === 'service') return 'services';
  if (sec === 'ent' || sec === 'entertainment') return 'adventure';
  if (sec === 'grocery') return 'freshinbasket';
  return sec;
}

function normalizePhone(p) {
  if (!p) return null;
  const digits = String(p).replace(/\D/g, '');
  return digits.length >= 10 ? digits.slice(-10) : digits;
}

/**
 * Fetches offers from the cloud DB, optionally scoped to a city.
 * Offers with an empty cities array are treated as global (all cities).
 */
async function readOffers({ city, activeOnly = false } = {}) {
  try {
    let offers = await prisma.offer.findMany({
      orderBy: [{ order: 'asc' }, { createdAt: 'asc' }],
    });

    if (activeOnly) {
      offers = offers.filter((o) => o.isActive !== false);
    }

    if (city && String(city).trim() && String(city).trim().toLowerCase() !== 'all') {
      const resolved = await resolveCity(city);
      const target = resolved.name || String(city).trim();
      offers = offers.filter((o) => cityMatches(o.cities, target));
    }

    return offers;
  } catch (err) {
    console.error('Error reading offers:', err);
    return [];
  }
}

/**
 * Checks whether a customer has already used a specific coupon code.
 * Matches by userId, 10-digit phone, or email to prevent duplicate usage.
 */
async function hasCustomerUsedCoupon(couponCode, { userId, phone, email } = {}) {
  if (!couponCode || typeof couponCode !== 'string') return false;
  const cleanCode = couponCode.trim().toUpperCase();

  const cleanPhone = normalizePhone(phone);
  const cleanEmail = email ? String(email).trim().toLowerCase() : null;
  const cleanUserId = userId ? String(userId).trim() : null;

  try {
    const redemptions = await prisma.couponRedemption.findMany({
      where: { couponCode: { equals: cleanCode, mode: 'insensitive' } },
    });

    return redemptions.some((r) => {
      if ((r.couponCode || '').trim().toUpperCase() !== cleanCode) return false;

      // 1. Match by userId
      if (cleanUserId && r.userId && String(r.userId).trim() === cleanUserId) {
        return true;
      }

      // 2. Match by 10-digit phone number
      if (cleanPhone && r.phone) {
        const rPhone = normalizePhone(r.phone);
        if (rPhone && rPhone === cleanPhone) return true;
      }

      // 3. Match by email address
      if (cleanEmail && r.email && String(r.email).trim().toLowerCase() === cleanEmail) {
        return true;
      }

      return false;
    });
  } catch (err) {
    console.error('Error checking coupon redemptions:', err);
    return false;
  }
}

/**
 * Persists a coupon redemption record when a booking or quotation payment completes.
 */
async function recordCouponRedemption({
  couponCode,
  userId,
  phone,
  email,
  orderId,
  bookingNumber,
  quotationId,
} = {}) {
  if (!couponCode || typeof couponCode !== 'string' || !couponCode.trim()) return;
  const cleanCode = couponCode.trim().toUpperCase();

  try {
    // Guard against duplicate records
    if (await hasCustomerUsedCoupon(cleanCode, { userId, phone, email })) {
      return;
    }

    await prisma.couponRedemption.create({
      data: {
        couponCode: cleanCode,
        userId: userId ? String(userId).trim() : null,
        phone: normalizePhone(phone),
        email: email ? String(email).trim().toLowerCase() : null,
        orderId: orderId || null,
        bookingNumber: bookingNumber || null,
        quotationId: quotationId || null,
      },
    });
  } catch (err) {
    console.error('Error recording coupon redemption:', err);
  }
}

function calculateDiscount(discountStr, amount) {
  if (!discountStr || typeof discountStr !== 'string') return 0;
  const str = discountStr.toUpperCase().trim();

  // Percentage match e.g. "20% OFF", "15%", "FLAT 25%"
  const percentMatch = str.match(/(\d+(?:\.\d+)?)\s*%/);
  if (percentMatch) {
    const pct = parseFloat(percentMatch[1]);
    if (!isNaN(pct) && pct > 0) {
      return Math.round((amount * pct) / 100);
    }
  }

  // Flat rupee match e.g. "₹500 OFF", "RS 500", "500 OFF", "FLAT 200"
  const rupeeMatch = str.match(/(?:₹|RS\.?|FLAT)?\s*(\d+(?:\.\d+)?)/i);
  if (rupeeMatch) {
    const flat = parseFloat(rupeeMatch[1]);
    if (!isNaN(flat) && flat > 0) {
      return Math.min(amount, flat);
    }
  }

  // Free visit match
  if (str.includes('FREE')) {
    return amount;
  }

  return 0;
}

/**
 * Finds the best active offer for a coupon code, optionally restricted to a city.
 */
async function findOfferByCode(code, { city } = {}) {
  const cleanCode = String(code || '').trim().toUpperCase();
  if (!cleanCode) return null;

  try {
    const matching = await prisma.offer.findMany({
      where: { code: { equals: cleanCode, mode: 'insensitive' } },
      orderBy: [{ order: 'asc' }, { createdAt: 'asc' }],
    });

    const active = matching.filter((o) => o.isActive !== false);
    if (!active.length) return null;

    if (city && String(city).trim() && String(city).trim().toLowerCase() !== 'all') {
      const resolved = await resolveCity(city);
      const target = resolved.name || String(city).trim();
      return active.find((o) => cityMatches(o.cities, target)) || null;
    }

    return active[0];
  } catch (err) {
    console.error('Error finding offer by code:', err);
    return null;
  }
}

function matchesSection(offer, section) {
  if (!section || typeof section !== 'string') return true;
  const sec = normalizeSection(section);
  const offerSec = normalizeSection(offer.section || 'services');
  const category = String(offer.category || '').toLowerCase();

  if (sec === 'adventure') {
    return (
      offerSec === 'adventure' ||
      category.includes('adventure') ||
      category.includes('safari') ||
      category.includes('sports')
    );
  }
  if (sec === 'services') {
    return offerSec !== 'adventure';
  }
  if (sec === 'freshinbasket') {
    return offerSec === 'freshinbasket' || offerSec === 'services' || !offer.section;
  }
  return offerSec === sec;
}

// POST /api/v1/offers/validate - Validate coupon code & compute discount
router.post('/validate', optionalAuth, async (req, res) => {
  try {
    const { code, amount, section, userId, phone, email } = req.body;
    const requestedCity = req.body.city || req.query.city || '';

    if (!code || typeof code !== 'string') {
      return res.status(400).json({ success: false, message: 'Coupon code is required' });
    }

    const trimmedCode = code.trim().toUpperCase();
    const orderAmount = parseFloat(amount || 0);

    const allMatches = await prisma.offer.findMany({
      where: { code: { equals: trimmedCode, mode: 'insensitive' } },
      orderBy: [{ order: 'asc' }, { createdAt: 'asc' }],
    });

    if (!allMatches.length) {
      return res.status(404).json({
        success: false,
        message: `Coupon "${trimmedCode}" is invalid.`,
      });
    }

    // City validation
    let cityName = '';
    let cityScoped = allMatches;
    if (requestedCity && String(requestedCity).trim() && String(requestedCity).trim().toLowerCase() !== 'all') {
      const resolved = await resolveCity(requestedCity);
      cityName = resolved.name || String(requestedCity).trim();
      cityScoped = allMatches.filter((o) => cityMatches(o.cities, cityName));
      if (!cityScoped.length) {
        return res.status(400).json({
          success: false,
          message: `Coupon "${trimmedCode}" is not valid in ${cityName}.`,
        });
      }
    }

    const activeScoped = cityScoped.filter((o) => o.isActive !== false);
    if (!activeScoped.length) {
      return res.status(400).json({
        success: false,
        message: `Coupon "${trimmedCode}" is no longer active.`,
      });
    }

    const offer = activeScoped[0];

    // Check one-time per customer restriction
    const customerUserId = req.user?.id || userId;
    const customerPhone = phone || req.body.customerPhone || req.user?.phoneNumber || req.user?.phone;
    const customerEmail = email || req.body.customerEmail || req.user?.email;

    if (await hasCustomerUsedCoupon(trimmedCode, { userId: customerUserId, phone: customerPhone, email: customerEmail })) {
      return res.status(400).json({
        success: false,
        message: `You have already used coupon "${trimmedCode}". Each coupon can only be used once per customer.`,
      });
    }

    // Section validation (Separation between Services & Entertainment/Adventure)
    if (section && typeof section === 'string') {
      const targetSec = normalizeSection(section);
      const offerSec = normalizeSection(offer.section || 'services');

      if (targetSec === 'adventure') {
        if (offerSec === 'services' || offerSec === 'service') {
          return res.status(400).json({
            success: false,
            message: `Coupon "${trimmedCode}" is valid only for Home Services bookings, not for Adventure bookings.`,
          });
        }
      } else if (targetSec === 'services') {
        if (offerSec === 'adventure') {
          return res.status(400).json({
            success: false,
            message: `Coupon "${trimmedCode}" is valid only for Adventure & Entertainment bookings, not for Home Services.`,
          });
        }
      }
    }

    // Check minimum order amount if specified
    const minAmount = parseFloat(offer.minAmount || 0);
    if (minAmount > 0 && orderAmount > 0 && orderAmount < minAmount) {
      return res.status(400).json({
        success: false,
        message: `Coupon requires a minimum booking amount of ₹${minAmount.toLocaleString('en-IN')}. (Current: ₹${orderAmount.toLocaleString('en-IN')})`,
      });
    }

    // Calculate discount amount
    let discountAmount = calculateDiscount(offer.discount, orderAmount);
    if (orderAmount > 0) {
      discountAmount = Math.min(orderAmount, discountAmount);
    }
    const finalAmount = Math.max(0, orderAmount - discountAmount);

    return res.json({
      success: true,
      valid: true,
      coupon: {
        id: offer.id,
        code: offer.code,
        title: offer.title,
        subtitle: offer.subtitle,
        category: offer.category,
        section: offer.section || 'services',
        cities: offer.cities || [],
        discount: offer.discount,
        discountAmount,
        originalAmount: orderAmount,
        finalAmount,
        minAmount,
        terms: offer.terms || '',
      },
      message: `Coupon "${trimmedCode}" applied successfully! You save ₹${discountAmount.toLocaleString('en-IN')}.`,
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to validate coupon', error: err.message });
  }
});

// GET /api/v1/offers - Public endpoint for mobile app (city-scoped)
router.get('/', optionalAuth, async (req, res) => {
  try {
    const { section, phone, userId, email, city } = req.query;
    let active = await readOffers({ city, activeOnly: true });

    active = active.filter((o) => matchesSection(o, section));

    // Filter out coupons that this customer has ALREADY redeemed
    const customerUserId = req.user?.id || userId;
    const customerPhone = phone || req.user?.phoneNumber || req.user?.phone;
    const customerEmail = email || req.user?.email;

    if (customerUserId || customerPhone || customerEmail) {
      const filtered = [];
      for (const o of active) {
        const used = await hasCustomerUsedCoupon(o.code, {
          userId: customerUserId,
          phone: customerPhone,
          email: customerEmail,
        });
        if (!used) filtered.push(o);
      }
      active = filtered;
    }

    return res.json({
      success: true,
      count: active.length,
      offers: active,
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to retrieve offers', error: err.message });
  }
});

// GET /api/v1/offers/admin - Admin endpoint for all offers
router.get('/admin', authenticate, requireAdmin, async (req, res) => {
  try {
    const offers = await readOffers();
    return res.json({
      success: true,
      count: offers.length,
      offers,
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to retrieve offers', error: err.message });
  }
});

// POST /api/v1/offers - Create new offer
router.post(['/', '/admin'], authenticate, requireAdmin, async (req, res) => {
  try {
    const {
      title,
      subtitle,
      category,
      section,
      discount,
      code,
      badge,
      imageUrl,
      minAmount,
      validTill,
      targetRoute,
      terms,
      order,
      isActive,
      cities,
    } = req.body;

    if (!title || !code) {
      return res.status(400).json({ success: false, message: 'Title and Coupon Code are required' });
    }

    const existingCount = await prisma.offer.count();
    const parsedCities = cities !== undefined ? await resolveCityList(cities) : [];

    const newOffer = await prisma.offer.create({
      data: {
        title: String(title).trim(),
        subtitle: subtitle ? String(subtitle).trim() : '',
        category: category ? String(category).trim() : '',
        section: normalizeSection(section) || 'services',
        discount: discount ? String(discount).trim() : '',
        code: String(code).trim().toUpperCase(),
        badge: badge ? String(badge).trim() : '',
        imageUrl: imageUrl ? String(imageUrl).trim() : '',
        minAmount: Number(minAmount) || 0,
        validTill: validTill ? String(validTill).trim() : '',
        targetRoute: targetRoute ? String(targetRoute).trim() : '',
        terms: terms ? String(terms).trim() : '',
        cities: parsedCities,
        order: Number(order) || existingCount + 1,
        isActive: isActive !== false,
      },
    });

    return res.status(201).json({
      success: true,
      message: 'Offer created successfully',
      offer: newOffer,
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to create offer', error: err.message });
  }
});

// PUT /api/v1/offers/:id - Update offer
router.put(['/:id', '/admin/:id'], authenticate, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const existing = await prisma.offer.findUnique({ where: { id } });

    if (!existing) {
      return res.status(404).json({ success: false, message: 'Offer not found' });
    }

    const body = req.body || {};
    const updateData = {};

    if (body.title !== undefined) updateData.title = String(body.title).trim();
    if (body.subtitle !== undefined) updateData.subtitle = String(body.subtitle || '').trim();
    if (body.category !== undefined) updateData.category = String(body.category || '').trim();
    if (body.section !== undefined) updateData.section = normalizeSection(body.section) || existing.section;
    if (body.discount !== undefined) updateData.discount = String(body.discount || '').trim();
    if (body.code !== undefined && String(body.code).trim()) {
      updateData.code = String(body.code).trim().toUpperCase();
    }
    if (body.badge !== undefined) updateData.badge = String(body.badge || '').trim();
    if (body.imageUrl !== undefined) updateData.imageUrl = String(body.imageUrl || '').trim();
    if (body.minAmount !== undefined) updateData.minAmount = Number(body.minAmount) || 0;
    if (body.validTill !== undefined) updateData.validTill = String(body.validTill || '').trim();
    if (body.targetRoute !== undefined) updateData.targetRoute = String(body.targetRoute || '').trim();
    if (body.terms !== undefined) updateData.terms = String(body.terms || '').trim();
    if (body.order !== undefined) updateData.order = Number(body.order) || 0;
    if (body.isActive !== undefined) updateData.isActive = Boolean(body.isActive);
    if (body.cities !== undefined) updateData.cities = await resolveCityList(body.cities);

    const updated = await prisma.offer.update({
      where: { id },
      data: updateData,
    });

    return res.json({
      success: true,
      message: 'Offer updated successfully',
      offer: updated,
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to update offer', error: err.message });
  }
});

// DELETE /api/v1/offers/:id - Delete offer
router.delete(['/:id', '/admin/:id'], authenticate, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const existing = await prisma.offer.findUnique({ where: { id } });

    if (!existing) {
      return res.status(404).json({ success: false, message: 'Offer not found' });
    }

    await prisma.offer.delete({ where: { id } });

    return res.json({
      success: true,
      message: 'Offer deleted successfully',
    });
  } catch (err) {
    return res.status(500).json({ success: false, message: 'Failed to delete offer', error: err.message });
  }
});

router.readOffers = readOffers;
router.findOfferByCode = findOfferByCode;
router.calculateDiscount = calculateDiscount;
router.hasCustomerUsedCoupon = hasCustomerUsedCoupon;
router.recordCouponRedemption = recordCouponRedemption;
module.exports = router;
