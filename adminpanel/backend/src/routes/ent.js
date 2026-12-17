const express = require('express');
const router = express.Router();
const crypto = require('crypto');
const axios = require('axios');
const prisma = require('../prisma');
const { authenticate, requireAdmin } = require('../middleware/auth');
const { resolveCity, cleanCityName } = require('../utils/city');

function toIso(value) {
  if (!value) return null;
  return value instanceof Date ? value.toISOString() : value;
}

function serializeReview(review) {
  return {
    id: review.id,
    entId: review.entId,
    experienceId: review.entId,
    userName: review.userName,
    rating: review.rating,
    comment: review.comment || '',
    createdAt: toIso(review.createdAt),
  };
}

function serializeCategory(category, count = 0) {
  return {
    id: category.id,
    name: category.name,
    slug: category.slug,
    tagline: category.tagline || '',
    icon: category.icon || '',
    color: category.color || '',
    imageUrl: category.imageUrl || '',
    displayOrder: category.displayOrder ?? 0,
    isActive: category.isActive !== false,
    createdAt: toIso(category.createdAt),
    updatedAt: toIso(category.updatedAt),
    activitiesCount: count,
    count,
  };
}

function serializeExperience(item, reviews) {
  const data = {
    id: item.id,
    title: item.title,
    tagline: item.tagline || '',
    city: item.city,
    cityId: item.cityId || null,
    locationDetails: item.locationDetails || '',
    categoryId: item.categoryId || '',
    category: item.category || item.categoryRef?.name || '',
    rating: item.rating ?? 0,
    reviewsCount: item.reviewsCount ?? 0,
    startingPrice: item.startingPrice,
    originalPrice: item.originalPrice ?? null,
    discountBadge: item.discountBadge || '',
    duration: item.duration || '',
    groupSize: item.groupSize || '',
    minAge: item.minAge ?? null,
    difficulty: item.difficulty || '',
    imageUrl: item.imageUrl || '',
    gallery: item.gallery || [],
    inclusions: item.inclusions || [],
    safetyGuidelines: item.safetyGuidelines || [],
    slots: item.slots || [],
    reportingPoint: item.reportingPoint || '',
    vendorId: item.vendorId || '',
    vendorName: item.vendorName || '',
    vendorBusiness: item.vendorBusiness || '',
    vendorPhone: item.vendorPhone || '',
    isFeatured: !!item.isFeatured,
    isActive: item.isActive !== false,
    createdAt: toIso(item.createdAt),
    updatedAt: toIso(item.updatedAt),
  };
  if (reviews !== undefined) {
    data.reviews = (reviews || []).map(serializeReview);
  }
  return data;
}

function serializeBooking(booking) {
  return {
    id: booking.id,
    bookingCode: booking.bookingCode,
    entId: booking.entId || '',
    experienceId: booking.entId || '',
    experienceTitle: booking.experienceTitle || booking.title || '',
    title: booking.title || booking.experienceTitle || '',
    city: booking.city || '',
    cityId: booking.cityId || null,
    category: booking.category || '',
    imageUrl: booking.imageUrl || '',
    reportingPoint: booking.reportingPoint || '',
    vendorId: booking.vendorId || '',
    vendorName: booking.vendorName || '',
    vendorBusiness: booking.vendorBusiness || '',
    vendorPhone: booking.vendorPhone || '',
    userId: booking.userId,
    travelerName: booking.travelerName,
    travelerPhone: booking.travelerPhone,
    travelDate: booking.travelDate,
    timeSlot: booking.timeSlot,
    guestsCount: booking.guestsCount,
    unitPrice: booking.unitPrice,
    baseAmount: booking.baseAmount,
    taxGST: booking.taxGST,
    totalAmount: booking.totalAmount,
    currency: booking.currency || 'INR',
    notes: booking.notes || '',
    razorpayPaymentId: booking.razorpayPaymentId || '',
    razorpayOrderId: booking.razorpayOrderId || '',
    status: booking.status,
    paymentStatus: booking.paymentStatus,
    cancelReason: booking.cancelReason || '',
    refundStatus: booking.refundStatus || '',
    cancelledAt: toIso(booking.cancelledAt),
    createdAt: toIso(booking.createdAt),
    updatedAt: toIso(booking.updatedAt),
  };
}

async function resolveCanonicalCity(raw) {
  const resolved = await resolveCity(raw);
  const name = resolved.name && resolved.name !== 'All' ? resolved.name : cleanCityName(raw);
  return { name, id: resolved.id || null, all: resolved.all };
}

function toStringArray(value) {
  return Array.isArray(value) ? value.map((v) => String(v)) : [];
}

async function resolveEntCategory({ categoryId, category }) {
  if (categoryId) {
    const match = await prisma.entCategory.findFirst({
      where: {
        OR: [
          { id: categoryId },
          { slug: categoryId },
          { name: { equals: categoryId, mode: 'insensitive' } },
        ],
      },
      select: { id: true, name: true },
    });
    if (match) return { id: match.id, name: match.name };
  }
  if (category && String(category).trim()) {
    const clean = String(category).trim();
    const match = await prisma.entCategory.findFirst({
      where: {
        OR: [
          { name: { equals: clean, mode: 'insensitive' } },
          { id: { equals: clean, mode: 'insensitive' } },
          { slug: { equals: clean, mode: 'insensitive' } },
        ],
      },
      select: { id: true, name: true },
    });
    if (match) return { id: match.id, name: match.name };
    return { id: null, name: clean };
  }
  return { id: null, name: '' };
}

function getCityFilter(rawCity) {
  if (!rawCity || !String(rawCity).trim() || String(rawCity).trim().toLowerCase() === 'all') {
    return null;
  }
  return String(rawCity).trim();
}

// -------------------------------------------------------------
// 1. GET ENT Items: /, /items, /list, /experiences
// Query params: city, category, categoryId, search, featured, minPrice, maxPrice, sortBy
// -------------------------------------------------------------
const getEntListHandler = async (req, res) => {
  try {
    const { city, category, categoryId, search, featured, minPrice, maxPrice, sortBy } = req.query;
    const where = { isActive: true };
    const and = [];

    if (getCityFilter(city)) {
      const resolved = await resolveCanonicalCity(city);
      where.city = { equals: resolved.name, mode: 'insensitive' };
    }

    if (categoryId && String(categoryId).toLowerCase() !== 'all') {
      const cat = await prisma.entCategory.findFirst({
        where: {
          OR: [
            { id: { equals: String(categoryId), mode: 'insensitive' } },
            { slug: { equals: String(categoryId), mode: 'insensitive' } },
          ],
        },
        select: { id: true },
      });
      where.categoryId = cat ? cat.id : String(categoryId);
    }

    if (category && String(category).toLowerCase() !== 'all') {
      const cat = await prisma.entCategory.findFirst({
        where: {
          OR: [
            { name: { equals: String(category), mode: 'insensitive' } },
            { id: { equals: String(category), mode: 'insensitive' } },
            { slug: { equals: String(category), mode: 'insensitive' } },
          ],
        },
        select: { id: true, name: true },
      });
      const catOr = [{ category: { equals: cat ? cat.name : String(category), mode: 'insensitive' } }];
      if (cat) catOr.push({ categoryId: cat.id });
      and.push({ OR: catOr });
    }

    if (featured === 'true') {
      where.isFeatured = true;
    }

    if (minPrice !== undefined && minPrice !== '' && !isNaN(Number(minPrice))) {
      where.startingPrice = { ...(where.startingPrice || {}), gte: Number(minPrice) };
    }

    if (maxPrice !== undefined && maxPrice !== '' && !isNaN(Number(maxPrice))) {
      where.startingPrice = { ...(where.startingPrice || {}), lte: Number(maxPrice) };
    }

    if (search && String(search).trim() !== '') {
      const q = String(search).trim();
      and.push({
        OR: [
          { title: { contains: q, mode: 'insensitive' } },
          { tagline: { contains: q, mode: 'insensitive' } },
          { city: { contains: q, mode: 'insensitive' } },
          { category: { contains: q, mode: 'insensitive' } },
        ],
      });
    }

    if (and.length > 0) where.AND = and;

    let orderBy;
    if (sortBy === 'price_asc') {
      orderBy = [{ startingPrice: 'asc' }];
    } else if (sortBy === 'price_desc') {
      orderBy = [{ startingPrice: 'desc' }];
    } else if (sortBy === 'rating') {
      orderBy = [{ rating: 'desc' }, { reviewsCount: 'desc' }];
    } else {
      orderBy = [{ isFeatured: 'desc' }, { reviewsCount: 'desc' }, { createdAt: 'desc' }];
    }

    const list = await prisma.entExperience.findMany({
      where,
      orderBy,
    });

    res.json({
      success: true,
      category: 'ENT',
      categoryTitle: 'Entertainment & Adventures',
      count: list.length,
      data: list.map((item) => serializeExperience(item)),
    });
  } catch (error) {
    console.error('Failed to fetch ENT items:', error);
    res.status(500).json({
      success: false,
      message: 'Failed to fetch ENT items',
      error: error.message,
    });
  }
};

router.get('/', getEntListHandler);
router.get('/items', getEntListHandler);
router.get('/list', getEntListHandler);
router.get('/experiences', getEntListHandler);

// -------------------------------------------------------------
// 2. Metadata: /cities & /categories
// -------------------------------------------------------------
router.get('/cities', async (req, res) => {
  try {
    const rows = await prisma.entExperience.findMany({
      where: { isActive: true },
      select: { city: true },
      distinct: ['city'],
    });
    const seen = new Set();
    const cities = [];
    for (const row of rows) {
      const name = cleanCityName(row.city);
      if (!name) continue;
      const key = name.toLowerCase();
      if (seen.has(key)) continue;
      seen.add(key);
      cities.push(name);
    }
    cities.sort((a, b) => a.localeCompare(b));
    res.json({ success: true, cities: ['All', ...cities] });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

router.get('/categories', async (req, res) => {
  try {
    const city = getCityFilter(req.query.city);
    let cityName = null;
    if (city) {
      const resolved = await resolveCanonicalCity(city);
      cityName = resolved.name;
    }

    const categories = await prisma.entCategory.findMany({
      where: { isActive: true },
      orderBy: [{ displayOrder: 'asc' }, { createdAt: 'asc' }],
    });

    const items = await prisma.entExperience.findMany({
      where: {
        isActive: true,
        ...(cityName ? { city: { equals: cityName, mode: 'insensitive' } } : {}),
      },
      select: { categoryId: true, category: true },
    });

    const categoriesWithCount = categories.map((cat) => {
      const count = items.filter(
        (item) =>
          (item.categoryId && item.categoryId.toLowerCase() === cat.id.toLowerCase()) ||
          (item.category && item.category.toLowerCase() === cat.name.toLowerCase())
      ).length;
      return serializeCategory(cat, count);
    });

    const categoryNames = ['All', ...categoriesWithCount.map((c) => c.name)];
    res.json({
      success: true,
      categories: categoryNames,
      data: categoriesWithCount,
      items: categoriesWithCount,
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Dynamic Category: Create
router.post('/categories', authenticate, requireAdmin, async (req, res) => {
  try {
    const { name, tagline, icon, color, imageUrl, displayOrder, isActive } = req.body;
    if (!name || !String(name).trim()) {
      return res.status(400).json({ success: false, message: 'Category name is required' });
    }

    const cleanName = String(name).trim();
    const slug = cleanName.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
    const id = `cat_${slug || Date.now().toString(36)}`;

    const existing = await prisma.entCategory.findFirst({
      where: {
        OR: [
          { id },
          { slug },
          { name: { equals: cleanName, mode: 'insensitive' } },
        ],
      },
    });
    if (existing) {
      return res.status(400).json({ success: false, message: 'Category with this name already exists' });
    }

    let order = displayOrder !== undefined ? Number(displayOrder) : NaN;
    if (isNaN(order)) {
      const last = await prisma.entCategory.findFirst({ orderBy: { displayOrder: 'desc' }, select: { displayOrder: true } });
      order = (last?.displayOrder || 0) + 1;
    }

    const created = await prisma.entCategory.create({
      data: {
        id,
        name: cleanName,
        slug,
        tagline: tagline ? String(tagline).trim() : '',
        icon: icon || '',
        color: color || '',
        imageUrl: imageUrl || '',
        displayOrder: order,
        isActive: isActive !== false,
      },
    });

    res.status(201).json({
      success: true,
      message: 'Category created successfully',
      data: serializeCategory(created, 0),
    });
  } catch (error) {
    if (error.code === 'P2002') {
      return res.status(400).json({ success: false, message: 'Category with this name already exists' });
    }
    res.status(500).json({ success: false, error: error.message });
  }
});

// Dynamic Category: Update
router.put('/categories/:id', authenticate, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const { name, tagline, icon, color, imageUrl, isActive, displayOrder } = req.body;

    const existing = await prisma.entCategory.findFirst({
      where: { OR: [{ id }, { slug: id }] },
    });
    if (!existing) {
      return res.status(404).json({ success: false, message: 'Category not found' });
    }

    const data = {};
    if (name !== undefined && String(name).trim()) data.name = String(name).trim();
    if (tagline !== undefined) data.tagline = tagline ? String(tagline).trim() : '';
    if (icon !== undefined) data.icon = icon;
    if (color !== undefined) data.color = color;
    if (imageUrl !== undefined) data.imageUrl = imageUrl;
    if (isActive !== undefined) data.isActive = Boolean(isActive);
    if (displayOrder !== undefined) data.displayOrder = Number(displayOrder) || 0;

    const oldName = existing.name;
    const newName = data.name || oldName;

    const [updated] = await prisma.$transaction([
      prisma.entCategory.update({ where: { id: existing.id }, data }),
      ...(data.name && newName.toLowerCase() !== oldName.toLowerCase()
        ? [
            prisma.entExperience.updateMany({
              where: {
                OR: [
                  { categoryId: existing.id },
                  { category: { equals: oldName, mode: 'insensitive' } },
                ],
              },
              data: { category: newName, categoryId: existing.id },
            }),
          ]
        : []),
    ]);

    res.json({
      success: true,
      message: 'Category updated successfully',
      data: serializeCategory(updated),
    });
  } catch (error) {
    if (error.code === 'P2002') {
      return res.status(400).json({ success: false, message: 'Category with this name already exists' });
    }
    res.status(500).json({ success: false, error: error.message });
  }
});

// Dynamic Category: Delete
router.delete('/categories/:id', authenticate, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const category = await prisma.entCategory.findFirst({
      where: { OR: [{ id }, { slug: id }] },
    });
    if (!category) {
      return res.status(404).json({ success: false, message: 'Category not found' });
    }

    await prisma.entCategory.delete({ where: { id: category.id } });

    res.json({
      success: true,
      message: 'Category removed successfully',
      id: category.id,
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// Dynamic Category: Get linked experiences
router.get('/categories/:id/experiences', async (req, res) => {
  try {
    const { id } = req.params;
    const cat = await prisma.entCategory.findFirst({
      where: {
        OR: [
          { id },
          { slug: id },
          { name: { equals: id, mode: 'insensitive' } },
        ],
      },
    });

    const where = { isActive: true };
    if (cat) {
      where.OR = [
        { categoryId: cat.id },
        { category: { equals: cat.name, mode: 'insensitive' } },
      ];
    } else {
      where.OR = [
        { categoryId: { equals: id, mode: 'insensitive' } },
        { category: { equals: id, mode: 'insensitive' } },
      ];
    }

    if (getCityFilter(req.query.city)) {
      const resolved = await resolveCanonicalCity(req.query.city);
      where.city = { equals: resolved.name, mode: 'insensitive' };
    }

    const items = await prisma.entExperience.findMany({
      where,
      orderBy: [{ isFeatured: 'desc' }, { createdAt: 'desc' }],
    });

    res.json({
      success: true,
      category: cat ? serializeCategory(cat) : { id, name: id },
      count: items.length,
      data: items.map((item) => serializeExperience(item)),
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// -------------------------------------------------------------
// 3. Bookings: /bookings , /my-bookings/:userId , /bookings/:bookingCode
// -------------------------------------------------------------
router.post('/bookings', authenticate, async (req, res) => {
  try {
    const {
      experienceId,
      entId,
      travelerName,
      travelerPhone,
      date,
      timeSlot,
      guestsCount = 1,
      notes,
      razorpayPaymentId,
      razorpayOrderId,
      razorpaySignature,
    } = req.body;
    const userId = req.user.id;
    const targetId = entId || experienceId;

    if (!targetId || !travelerName || !travelerPhone || !date || !timeSlot) {
      return res.status(400).json({
        success: false,
        message: 'Missing required booking fields (entId / experienceId, travelerName, travelerPhone, date, timeSlot)',
      });
    }

    const ent = await prisma.entExperience.findUnique({ where: { id: targetId } });
    if (!ent) {
      return res.status(404).json({
        success: false,
        message: 'ENT item not found',
      });
    }

    const guests = Math.max(1, parseInt(guestsCount, 10) || 1);
    const unitPrice = Number(ent.startingPrice) || 0;
    const baseAmount = unitPrice * guests;
    const taxes = Math.round(baseAmount * 0.05); // 5% GST
    const totalAmount = baseAmount + taxes;

    // Mandatory payment verification for ENT bookings
    const rzKey = process.env.RAZORPAY_KEY_ID;
    const rzSecret = process.env.RAZORPAY_KEY_SECRET || process.env.RAZORPAY_SECRET;

    if (!razorpayPaymentId || !razorpayOrderId || !razorpaySignature) {
      return res.status(400).json({
        success: false,
        message: 'Payment verification required: razorpayPaymentId, razorpayOrderId, and razorpaySignature are mandatory for ENT bookings',
      });
    }

    if (rzSecret) {
      const hmac = crypto.createHmac('sha256', rzSecret);
      hmac.update(`${razorpayOrderId}|${razorpayPaymentId}`);
      const digest = hmac.digest('hex');
      if (digest !== razorpaySignature) {
        return res.status(400).json({
          success: false,
          message: 'Payment signature verification failed. ENT booking cannot be confirmed.',
        });
      }
    }

    if (rzKey && rzSecret) {
      try {
        const auth = Buffer.from(`${rzKey}:${rzSecret}`).toString('base64');
        const paymentRes = await axios.get(
          `https://api.razorpay.com/v1/payments/${razorpayPaymentId}`,
          {
            headers: {
              Authorization: `Basic ${auth}`,
              'Content-Type': 'application/json',
            },
            timeout: 10000,
          }
        );
        const paymentData = paymentRes.data;
        if (paymentData.status !== 'captured') {
          return res.status(400).json({
            success: false,
            message: `Payment is not captured (status: ${paymentData.status}). Booking rejected.`,
          });
        }
        if (paymentData.order_id && paymentData.order_id !== razorpayOrderId) {
          return res.status(400).json({
            success: false,
            message: 'Payment order_id mismatch.',
          });
        }
        const paidAmount = paymentData.amount / 100;
        if (Math.abs(paidAmount - totalAmount) > 1) {
          return res.status(400).json({
            success: false,
            message: `Payment amount mismatch: expected ₹${totalAmount}, got ₹${paidAmount}`,
          });
        }
      } catch (rzErr) {
        console.error('ENT payment verification API error:', rzErr.response?.data || rzErr.message);
        return res.status(400).json({
          success: false,
          message: 'Unable to verify payment with payment gateway. Booking creation rejected.',
        });
      }
    }

    const bookingCode = `ENT-${Date.now().toString(36).toUpperCase()}-${Math.floor(100 + Math.random() * 900)}`;
    const resolvedCity = ent.cityId
      ? { name: ent.city, id: ent.cityId }
      : await resolveCanonicalCity(ent.city);

    const created = await prisma.entBooking.create({
      data: {
        id: `booking_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
        bookingCode,
        entId: ent.id,
        experienceTitle: ent.title,
        title: ent.title,
        city: ent.city,
        cityId: ent.cityId || resolvedCity.id || null,
        category: ent.category || '',
        imageUrl: ent.imageUrl || '',
        reportingPoint: ent.reportingPoint || '',
        vendorId: ent.vendorId || '',
        vendorName: ent.vendorName || '',
        vendorBusiness: ent.vendorBusiness || '',
        vendorPhone: ent.vendorPhone || '',
        userId: String(userId),
        travelerName: String(travelerName),
        travelerPhone: String(travelerPhone),
        travelDate: String(date),
        timeSlot: String(timeSlot),
        guestsCount: guests,
        unitPrice,
        baseAmount,
        taxGST: taxes,
        totalAmount,
        currency: 'INR',
        notes: notes || '',
        razorpayPaymentId,
        razorpayOrderId,
        status: 'CONFIRMED',
        paymentStatus: 'PAID',
      },
    });

    const newBooking = serializeBooking(created);

    // If socket.io is active, notify admin, user, and vendor in real-time
    const io = req.app.get('io');
    if (io) {
      io.to('admin_room').emit('new_ent_booking', {
        message: `New ENT adventure booked: ${ent.title} in ${ent.city}`,
        booking: newBooking,
      });
      if (newBooking.userId) {
        io.to(`user_${newBooking.userId}`).emit('new_ent_booking', {
          booking: newBooking,
        });
      }
      if (newBooking.vendorId) {
        io.to(`vendor_${newBooking.vendorId}`).emit('vendor_adventure_booking', newBooking);
      }
    }

    res.status(201).json({
      success: true,
      message: 'ENT booking confirmed successfully!',
      booking: newBooking,
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to create ENT booking',
      error: error.message,
    });
  }
});

router.get('/my-bookings/:userId', authenticate, async (req, res) => {
  try {
    const { userId } = req.params;
    const isAdmin = req.user.role === 'ADMIN';
    const isOwner = req.user.id === userId || (req.user.phone && req.user.phone === userId);

    if (!isAdmin && !isOwner) {
      return res.status(403).json({
        success: false,
        message: 'Forbidden: You cannot access bookings of another user',
      });
    }

    let where;
    if (isAdmin) {
      const cleanId = String(userId || '').trim();
      where = {
        OR: [
          { userId: { equals: cleanId, mode: 'insensitive' } },
          { travelerPhone: { equals: cleanId } },
        ],
      };
    } else {
      where = {
        OR: [
          { userId: req.user.id },
          ...(req.user.phone ? [{ travelerPhone: req.user.phone }] : []),
        ],
      };
    }

    const bookings = await prisma.entBooking.findMany({
      where,
      orderBy: { createdAt: 'desc' },
    });

    res.json({
      success: true,
      count: bookings.length,
      bookings: bookings.map(serializeBooking),
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to retrieve user ENT bookings',
      error: error.message,
    });
  }
});

router.get('/bookings/:bookingCode', authenticate, async (req, res) => {
  try {
    const { bookingCode } = req.params;
    const booking = await prisma.entBooking.findFirst({
      where: {
        OR: [{ bookingCode }, { id: bookingCode }],
      },
    });

    if (!booking) {
      return res.status(404).json({ success: false, message: 'ENT booking not found' });
    }

    const isAdmin = req.user.role === 'ADMIN';
    const isOwner = booking.userId === req.user.id || (req.user.phone && booking.travelerPhone === req.user.phone);
    const isVendor = req.user.role === 'VENDOR' && booking.vendorId === req.user.vendorId;

    if (!isAdmin && !isOwner && !isVendor) {
      return res.status(403).json({ success: false, message: 'Forbidden: You cannot view this booking' });
    }

    res.json({ success: true, booking: serializeBooking(booking) });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

router.patch('/bookings/:id/cancel', authenticate, async (req, res) => {
  try {
    const { id } = req.params;
    const { reason } = req.body;
    const booking = await prisma.entBooking.findFirst({
      where: { OR: [{ id }, { bookingCode: id }] },
    });

    if (!booking) {
      return res.status(404).json({ success: false, message: 'Booking not found' });
    }

    const isAdmin = req.user.role === 'ADMIN';
    const isOwner = booking.userId === req.user.id || (req.user.phone && booking.travelerPhone === req.user.phone);

    if (!isAdmin && !isOwner) {
      return res.status(403).json({ success: false, message: 'Forbidden: You cannot cancel this booking' });
    }

    const updated = await prisma.entBooking.update({
      where: { id: booking.id },
      data: {
        status: 'CANCELLED',
        cancelReason: reason || '',
        refundStatus: 'INITIATED',
        cancelledAt: new Date(),
      },
    });
    const serialized = serializeBooking(updated);

    const io = req.app.get('io');
    if (io) {
      io.to('admin_room').emit('ent_booking_updated', {
        action: 'CANCELLED',
        booking: serialized,
      });
      if (serialized.userId) {
        io.to(`user_${serialized.userId}`).emit('ent_booking_updated', {
          action: 'CANCELLED',
          booking: serialized,
        });
      }
    }

    res.json({
      success: true,
      message: 'Booking cancelled successfully. Refund initiated.',
      booking: serialized,
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

router.patch('/bookings/:id/reschedule', authenticate, async (req, res) => {
  try {
    const { id } = req.params;
    const { date, timeSlot } = req.body;

    if (!date || !timeSlot) {
      return res.status(400).json({ success: false, message: 'Date and timeSlot are required' });
    }

    const booking = await prisma.entBooking.findFirst({
      where: { OR: [{ id }, { bookingCode: id }] },
    });
    if (!booking) {
      return res.status(404).json({ success: false, message: 'Booking not found' });
    }

    const isAdmin = req.user.role === 'ADMIN';
    const isOwner = booking.userId === req.user.id || (req.user.phone && booking.travelerPhone === req.user.phone);

    if (!isAdmin && !isOwner) {
      return res.status(403).json({ success: false, message: 'Forbidden: You cannot reschedule this booking' });
    }

    const updated = await prisma.entBooking.update({
      where: { id: booking.id },
      data: { travelDate: String(date), timeSlot: String(timeSlot) },
    });

    res.json({
      success: true,
      message: 'Booking rescheduled successfully',
      booking: serializeBooking(updated),
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
});

// -------------------------------------------------------------
// 4. Admin Management & Stats: /admin/bookings , /admin/stats
// -------------------------------------------------------------
router.get('/admin/bookings', authenticate, requireAdmin, async (req, res) => {
  try {
    const { status, city } = req.query;
    const where = {};

    if (status && String(status) !== 'All') {
      where.status = { equals: String(status), mode: 'insensitive' };
    }

    if (getCityFilter(city)) {
      const resolved = await resolveCanonicalCity(city);
      where.city = { equals: resolved.name, mode: 'insensitive' };
    }

    const bookings = await prisma.entBooking.findMany({
      where,
      orderBy: { createdAt: 'desc' },
    });

    res.json({ success: true, total: bookings.length, bookings: bookings.map(serializeBooking) });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// GET /api/v1/ent/vendor/bookings - Specific to an adventure vendor
router.get('/vendor/bookings', authenticate, async (req, res) => {
  try {
    const { status, search } = req.query;
    let targetVendorId = req.query.vendorId;
    if (req.user.role === 'VENDOR') {
      targetVendorId = req.user.vendorId || req.user.id;
    } else if (req.user.role !== 'ADMIN' && req.user.role !== 'SUPER_ADMIN') {
      return res.status(403).json({ success: false, message: 'Forbidden: Access restricted to vendors and admins' });
    }

    const where = {};
    if (targetVendorId && targetVendorId !== 'ALL') {
      where.vendorId = String(targetVendorId);
    }
    if (status && String(status) !== 'All') {
      where.status = { equals: String(status), mode: 'insensitive' };
    }
    if (search && String(search).trim()) {
      const q = String(search).trim();
      where.OR = [
        { travelerName: { contains: q, mode: 'insensitive' } },
        { travelerPhone: { contains: q, mode: 'insensitive' } },
        { experienceTitle: { contains: q, mode: 'insensitive' } },
        { bookingCode: { contains: q, mode: 'insensitive' } },
      ];
    }

    const bookings = await prisma.entBooking.findMany({
      where,
      orderBy: { createdAt: 'desc' },
    });

    res.json({ success: true, total: bookings.length, bookings: bookings.map(serializeBooking) });
  } catch (err) {
    res.status(500).json({ success: false, message: err.message });
  }
});

router.patch('/admin/bookings/:id/status', authenticate, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    const { status } = req.body;
    const booking = await prisma.entBooking.findFirst({
      where: { OR: [{ id }, { bookingCode: id }] },
    });

    if (!booking) {
      return res.status(404).json({ success: false, message: 'Booking not found' });
    }

    const updated = await prisma.entBooking.update({
      where: { id: booking.id },
      data: { status: String(status) },
    });
    const serialized = serializeBooking(updated);

    const io = req.app.get('io');
    if (io) {
      io.to('admin_room').emit('ent_booking_updated', {
        action: 'STATUS_UPDATED',
        status,
        booking: serialized,
      });
    }

    res.json({
      success: true,
      message: `Booking status updated to ${status}`,
      booking: serialized,
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

router.get('/admin/stats', authenticate, requireAdmin, async (req, res) => {
  try {
    const [items, bookings] = await Promise.all([
      prisma.entExperience.findMany({ orderBy: { createdAt: 'desc' } }),
      prisma.entBooking.findMany({ orderBy: { createdAt: 'desc' } }),
    ]);

    const totalEntItems = items.length;
    const activeEntItems = items.filter((e) => e.isActive !== false).length;
    const totalBookings = bookings.length;
    const confirmedBookings = bookings.filter((b) => b.status === 'CONFIRMED').length;
    const cancelledBookings = bookings.filter((b) => b.status === 'CANCELLED').length;

    const totalRevenue = bookings
      .filter((b) => b.status === 'CONFIRMED')
      .reduce((acc, curr) => acc + (curr.totalAmount || 0), 0);

    const cityBreakdown = {};
    items.forEach((e) => {
      cityBreakdown[e.city] = (cityBreakdown[e.city] || 0) + 1;
    });

    const categoryBreakdown = {};
    items.forEach((e) => {
      categoryBreakdown[e.category] = (categoryBreakdown[e.category] || 0) + 1;
    });

    res.json({
      success: true,
      stats: {
        totalEntItems,
        totalExperiences: totalEntItems,
        activeEntItems,
        totalBookings,
        confirmedBookings,
        cancelledBookings,
        totalRevenue,
        currency: 'INR',
        cityBreakdown,
        categoryBreakdown,
        recentBookings: bookings.slice(0, 5).map(serializeBooking),
      },
    });
  } catch (error) {
    res.status(500).json({ success: false, error: error.message });
  }
});

// -------------------------------------------------------------
// 5. Create new ENT item: POST / , /items , /experiences
// -------------------------------------------------------------
const createEntHandler = async (req, res) => {
  try {
    const {
      title,
      tagline,
      city,
      locationDetails,
      categoryId,
      category,
      startingPrice,
      originalPrice,
      duration,
      imageUrl,
      gallery,
      inclusions,
      safetyGuidelines,
      slots,
      reportingPoint,
      groupSize,
      minAge,
      difficulty,
      discountBadge,
      isFeatured,
    } = req.body;

    if (!title || !city || startingPrice === undefined || startingPrice === null || startingPrice === '') {
      return res.status(400).json({
        success: false,
        message: 'Title, city, and startingPrice are required fields',
      });
    }

    const resolvedCity = await resolveCanonicalCity(city);
    if (!resolvedCity.name) {
      return res.status(400).json({ success: false, message: 'A valid city is required' });
    }

    const resolvedCategory = await resolveEntCategory({ categoryId, category });
    const prefix = resolvedCity.name.substring(0, 3).toLowerCase();
    const newId = `ent_${prefix}_${Date.now().toString(36)}`;

    const created = await prisma.entExperience.create({
      data: {
        id: newId,
        title: String(title).trim(),
        tagline: tagline || '',
        city: resolvedCity.name,
        cityId: resolvedCity.id,
        locationDetails: locationDetails || '',
        categoryId: resolvedCategory.id,
        category: resolvedCategory.name,
        rating: 0,
        reviewsCount: 0,
        startingPrice: Number(startingPrice),
        originalPrice: originalPrice ? Number(originalPrice) : null,
        discountBadge: discountBadge || '',
        duration: duration || '',
        groupSize: groupSize || '',
        minAge: minAge !== undefined && minAge !== null && minAge !== '' ? Number(minAge) : null,
        difficulty: difficulty || '',
        imageUrl: imageUrl || '',
        gallery: toStringArray(gallery),
        inclusions: toStringArray(inclusions),
        safetyGuidelines: toStringArray(safetyGuidelines),
        slots: toStringArray(slots),
        reportingPoint: reportingPoint || '',
        vendorId: req.body.vendorId || null,
        vendorName: req.body.vendorName || '',
        vendorBusiness: req.body.vendorBusiness || '',
        vendorPhone: req.body.vendorPhone || '',
        isFeatured: !!isFeatured,
        isActive: true,
      },
    });

    res.status(201).json({
      success: true,
      message: 'New ENT item created successfully',
      data: serializeExperience(created),
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to create ENT item',
      error: error.message,
    });
  }
};

router.post('/', authenticate, requireAdmin, createEntHandler);
router.post('/items', authenticate, requireAdmin, createEntHandler);
router.post('/experiences', authenticate, requireAdmin, createEntHandler);

// -------------------------------------------------------------
// 6. Reviews & Ratings: GET & POST /:id/reviews
// -------------------------------------------------------------
const getEntReviewsHandler = async (req, res) => {
  try {
    const { id } = req.params;
    const reviews = await prisma.entReview.findMany({
      where: { entId: id },
      orderBy: { createdAt: 'desc' },
    });
    res.json({ success: true, count: reviews.length, reviews: reviews.map(serializeReview) });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

const addEntReviewHandler = async (req, res) => {
  try {
    const { id } = req.params;
    const { userName, rating, comment } = req.body;

    if (!userName || !rating) {
      return res.status(400).json({ success: false, message: 'User name and rating (1-5) are required' });
    }

    const parsedRating = Math.max(1, Math.min(5, Number(rating)));
    const ent = await prisma.entExperience.findUnique({ where: { id } });
    if (!ent) {
      return res.status(404).json({ success: false, message: 'ENT item not found' });
    }

    const newReview = await prisma.$transaction(async (tx) => {
      const review = await tx.entReview.create({
        data: {
          id: `rev_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
          entId: id,
          userName: String(userName).trim(),
          rating: parsedRating,
          comment: comment ? String(comment).trim() : '',
        },
      });

      const agg = await tx.entReview.aggregate({
        where: { entId: id },
        _avg: { rating: true },
        _count: { _all: true },
      });
      const avgRating = Number((agg._avg.rating || 0).toFixed(1));
      const reviewsCount = agg._count._all;

      await tx.entExperience.update({
        where: { id },
        data: { rating: avgRating, reviewsCount },
      });

      return { review, avgRating, reviewsCount };
    });

    res.status(201).json({
      success: true,
      message: 'Review submitted successfully',
      review: serializeReview(newReview.review),
      rating: newReview.avgRating,
      reviewsCount: newReview.reviewsCount,
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

router.get('/experiences/:id/reviews', getEntReviewsHandler);
router.get('/:id/reviews', getEntReviewsHandler);
router.post('/experiences/:id/reviews', authenticate, addEntReviewHandler);
router.post('/:id/reviews', authenticate, addEntReviewHandler);

// -------------------------------------------------------------
// 7. Single ENT Item Details: GET /:id or /experiences/:id
// -------------------------------------------------------------
const getSingleEntHandler = async (req, res) => {
  try {
    const item = await prisma.entExperience.findUnique({
      where: { id: req.params.id },
      include: { categoryRef: { select: { name: true } } },
    });

    if (!item) {
      return res.status(404).json({
        success: false,
        message: 'ENT item not found',
      });
    }

    const reviews = await prisma.entReview.findMany({
      where: { entId: item.id },
      orderBy: { createdAt: 'desc' },
    });

    res.json({
      success: true,
      data: serializeExperience(item, reviews),
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      message: 'Failed to fetch ENT item details',
      error: error.message,
    });
  }
};

// -------------------------------------------------------------
// 8. Update ENT Item: PUT /:id or /experiences/:id
// -------------------------------------------------------------
const updateEntHandler = async (req, res) => {
  try {
    const { id } = req.params;
    const existing = await prisma.entExperience.findUnique({ where: { id } });
    if (!existing) {
      return res.status(404).json({ success: false, message: 'ENT item not found' });
    }

    const data = {};
    const body = req.body || {};
    if (body.title !== undefined) data.title = String(body.title).trim();
    if (body.tagline !== undefined) data.tagline = body.tagline || '';
    if (body.locationDetails !== undefined) data.locationDetails = body.locationDetails || '';
    if (body.startingPrice !== undefined) data.startingPrice = Number(body.startingPrice);
    if (body.originalPrice !== undefined) {
      data.originalPrice = body.originalPrice ? Number(body.originalPrice) : null;
    }
    if (body.discountBadge !== undefined) data.discountBadge = body.discountBadge || '';
    if (body.duration !== undefined) data.duration = body.duration || '';
    if (body.groupSize !== undefined) data.groupSize = body.groupSize || '';
    if (body.minAge !== undefined) {
      data.minAge = body.minAge !== null && body.minAge !== '' ? Number(body.minAge) : null;
    }
    if (body.difficulty !== undefined) data.difficulty = body.difficulty || '';
    if (body.imageUrl !== undefined) data.imageUrl = body.imageUrl || '';
    if (body.gallery !== undefined) data.gallery = toStringArray(body.gallery);
    if (body.inclusions !== undefined) data.inclusions = toStringArray(body.inclusions);
    if (body.safetyGuidelines !== undefined) data.safetyGuidelines = toStringArray(body.safetyGuidelines);
    if (body.slots !== undefined) data.slots = toStringArray(body.slots);
    if (body.reportingPoint !== undefined) data.reportingPoint = body.reportingPoint || '';
    if (body.vendorId !== undefined) data.vendorId = body.vendorId || null;
    if (body.vendorName !== undefined) data.vendorName = body.vendorName || '';
    if (body.vendorBusiness !== undefined) data.vendorBusiness = body.vendorBusiness || '';
    if (body.vendorPhone !== undefined) data.vendorPhone = body.vendorPhone || '';
    if (body.isFeatured !== undefined) data.isFeatured = Boolean(body.isFeatured);
    if (body.isActive !== undefined) data.isActive = Boolean(body.isActive);

    if (body.city !== undefined) {
      const resolved = await resolveCanonicalCity(body.city);
      if (!resolved.name) {
        return res.status(400).json({ success: false, message: 'A valid city is required' });
      }
      data.city = resolved.name;
      data.cityId = resolved.id;
    }

    if (body.categoryId !== undefined || body.category !== undefined) {
      const resolvedCategory = await resolveEntCategory({
        categoryId: body.categoryId !== undefined ? body.categoryId : existing.categoryId,
        category: body.category !== undefined ? body.category : existing.category,
      });
      data.categoryId = resolvedCategory.id;
      data.category = resolvedCategory.name;
    }

    const updated = await prisma.entExperience.update({
      where: { id: existing.id },
      data,
      include: { categoryRef: { select: { name: true } } },
    });

    res.json({
      success: true,
      message: 'ENT item updated successfully',
      data: serializeExperience(updated),
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

// -------------------------------------------------------------
// 9. Delete / Deactivate ENT Item: DELETE /:id or /experiences/:id
// -------------------------------------------------------------
const deleteEntHandler = async (req, res) => {
  try {
    const { id } = req.params;
    const { permanent } = req.query;
    const existing = await prisma.entExperience.findUnique({ where: { id } });
    if (!existing) {
      return res.status(404).json({ success: false, message: 'ENT item not found' });
    }

    if (permanent === 'true') {
      await prisma.entExperience.delete({ where: { id } });
      return res.json({ success: true, message: 'ENT item permanently removed' });
    }

    const updated = await prisma.entExperience.update({
      where: { id },
      data: { isActive: false },
      include: { categoryRef: { select: { name: true } } },
    });

    res.json({
      success: true,
      message: 'ENT item deactivated successfully',
      data: serializeExperience(updated),
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

router.put('/experiences/:id', authenticate, requireAdmin, updateEntHandler);
router.put('/:id', authenticate, requireAdmin, updateEntHandler);
router.delete('/experiences/:id', authenticate, requireAdmin, deleteEntHandler);
router.delete('/:id', authenticate, requireAdmin, deleteEntHandler);

// -------------------------------------------------------------
// 10. Toggle Active/Featured: PATCH /:id/toggle
// -------------------------------------------------------------
const toggleEntHandler = async (req, res) => {
  try {
    const { id } = req.params;
    const { field } = req.body;
    const ent = await prisma.entExperience.findUnique({ where: { id } });
    if (!ent) {
      return res.status(404).json({ success: false, message: 'ENT item not found' });
    }

    const targetField = field === 'isActive' ? 'isActive' : 'isFeatured';
    const updated = await prisma.entExperience.update({
      where: { id },
      data: { [targetField]: !ent[targetField] },
      include: { categoryRef: { select: { name: true } } },
    });

    res.json({
      success: true,
      message: `${targetField} toggled to ${updated[targetField]}`,
      data: serializeExperience(updated),
    });
  } catch (error) {
    res.status(500).json({ success: false, message: error.message });
  }
};

router.patch('/experiences/:id/toggle', authenticate, requireAdmin, toggleEntHandler);
router.patch('/:id/toggle', authenticate, requireAdmin, toggleEntHandler);

// Generic single item route must be registered after all specific GET routes
router.get('/experiences/:id', getSingleEntHandler);
router.get('/items/:id', getSingleEntHandler);
router.get('/:id', getSingleEntHandler);

module.exports = router;
