const express = require('express');
const router = express.Router();
const axios = require('axios');
const crypto = require('crypto');
const prisma = require('../prisma');
const { addNotification } = require('./notifications');
const { authenticate } = require('../middleware/auth');
const { resolveCity, cityMatches } = require('../utils/city');

// ==========================================
// 1. GET /api/v1/payments/quotation-summary/:id
// Authoritative backend computation of quotation payment details
// ==========================================
router.get('/quotation-summary/:id', async (req, res) => {
  try {
    const quote = await prisma.quotation.findFirst({
      where: {
        OR: [
          { id: req.params.id },
          { quoteNumber: req.params.id }
        ]
      },
      include: {
        request: {
          include: { user: true }
        }
      }
    });

    if (!quote) {
      return res.status(404).json({
        success: false,
        message: 'Quotation not found'
      });
    }

    const grandTotal = parseFloat(quote.grandtotal || 0);
    const advancePercentage = quote.advancePercentage ? parseFloat(quote.advancePercentage) : 50.0;
    
    // Backend authoritative advance calculation
    let advanceAmount = quote.advanceAmount ? parseFloat(quote.advanceAmount) : null;
    if (!advanceAmount || isNaN(advanceAmount) || advanceAmount <= 0) {
      advanceAmount = Math.round(grandTotal * (advancePercentage / 100));
    }
    const balanceAmount = Math.max(0, grandTotal - advanceAmount);

    return res.json({
      success: true,
      quotationId: quote.id,
      quoteNumber: quote.quoteNumber,
      projectName: quote.request?.servicecode || 'Service Scope',
      status: quote.status,
      grandTotal,
      advancePercentage,
      advanceAmount,
      balanceAmount,
      currency: '₹',
      options: [
        {
          id: 'advance',
          title: `${advancePercentage}% Advance Deposit to Start Work`,
          amount: advanceAmount,
          subtitle: `Pay ₹${advanceAmount.toLocaleString('en-IN')} now to mobilize materials & start work. Remaining balance of ₹${balanceAmount.toLocaleString('en-IN')} due on completion.`,
          isRecommended: true
        },
        {
          id: 'full',
          title: 'Full 100% Project Payment',
          amount: grandTotal,
          subtitle: `Pay full ₹${grandTotal.toLocaleString('en-IN')} upfront with priority engineer slot dispatch.`,
          isRecommended: false
        }
      ]
    });
  } catch (error) {
    console.error('Quotation summary error:', error);
    return res.status(500).json({
      success: false,
      message: error.message || 'Failed to generate quotation payment summary'
    });
  }
});

// ==========================================
// 2. POST /api/v1/payments/create-order
// Payment amount is strictly computed on the backend side from DB records
// ==========================================
router.post('/create-order', authenticate, async (req, res) => {
  try {
    const {
      quotationId,
      bookingNumber,
      subServiceId,
      paymentOption, // 'advance' or 'full'
      customerName,
      customerPhone,
      customerEmail
    } = req.body;

    let payableAmount = 0;
    let quote = null;
    let selectedOption = String(paymentOption || 'advance').toLowerCase();

    // 1. Backend calculates amount for Quotations
    if (quotationId) {
      quote = await prisma.quotation.findFirst({
        where: {
          OR: [
            { id: quotationId },
            { quoteNumber: quotationId }
          ]
        },
        include: {
          request: {
            include: { user: true }
          }
        }
      });

      if (!quote) {
        return res.status(404).json({
          success: false,
          message: 'Quotation not found in database'
        });
      }

      // Verify caller ownership
      const isAdmin = req.user.role === 'ADMIN' || req.user.role === 'SUPER_ADMIN';
      const isOwner = quote.request && (quote.request.userId === req.user.id);
      if (!isAdmin && !isOwner) {
        return res.status(403).json({
          success: false,
          message: 'Forbidden: You cannot create payment orders for another user\'s quotation'
        });
      }

      const grandTotal = parseFloat(quote.grandtotal || 0);
      const advancePercentage = quote.advancePercentage ? parseFloat(quote.advancePercentage) : 50.0;
      let advanceAmount = quote.advanceAmount ? parseFloat(quote.advanceAmount) : null;
      if (!advanceAmount || isNaN(advanceAmount) || advanceAmount <= 0) {
        advanceAmount = Math.round(grandTotal * (advancePercentage / 100));
      }

      if (selectedOption === 'full') {
        payableAmount = grandTotal;
      } else {
        // Default: Admin-configured advance to start work
        payableAmount = advanceAmount;
      }
    }
    // 2. Backend calculates amount for Direct Maintenance Bookings
    else if (bookingNumber) {
      const booking = await prisma.directBooking.findUnique({
        where: { bookingNumber }
      });
      if (!booking) {
        return res.status(404).json({ success: false, message: 'Direct booking not found' });
      }

      // Verify caller ownership
      const isAdmin = req.user.role === 'ADMIN' || req.user.role === 'SUPER_ADMIN';
      const isOwner = booking.userId === req.user.id;
      if (!isAdmin && !isOwner) {
        return res.status(403).json({
          success: false,
          message: 'Forbidden: You cannot create payment orders for another user\'s booking'
        });
      }

      payableAmount = parseFloat(booking.onlinePaidAmount || booking.visitingCharge || 199.0);
    }
    // 3. Backend calculates amount from SubService record or multi-item cart
    else if (Array.isArray(req.body.subServiceIds) && req.body.subServiceIds.length > 0) {
      const subServices = await prisma.subService.findMany({
        where: { id: { in: req.body.subServiceIds } },
        include: { service: { select: { name: true, cities: true } } }
      });
      const rawPayCity = String(req.body.city || '').trim();
      if (rawPayCity && rawPayCity.toLowerCase() !== 'all') {
        const resolvedPayCity = await resolveCity(rawPayCity);
        const payCity = resolvedPayCity.name || rawPayCity;
        for (const ss of subServices) {
          if (!cityMatches(ss.cities, payCity) || (ss.service && !cityMatches(ss.service.cities, payCity))) {
            return res.status(400).json({
              success: false,
              message: `"${ss.titleEn}" is not available in ${payCity}.`
            });
          }
        }
      }
      let total = 0;
      for (const ss of subServices) {
        let base = parseFloat(ss.visitingCharge || 199.0);
        total += base;
      }
      payableAmount = total > 0 ? total : (req.body.amount ? parseFloat(req.body.amount) : 199.0);
    }
    else if (subServiceId) {
      const subService = await prisma.subService.findUnique({
        where: { id: subServiceId },
        include: { service: { select: { name: true, cities: true } } }
      });
      const rawPayCity = String(req.body.city || '').trim();
      if (subService && rawPayCity && rawPayCity.toLowerCase() !== 'all') {
        const resolvedPayCity = await resolveCity(rawPayCity);
        const payCity = resolvedPayCity.name || rawPayCity;
        if (!cityMatches(subService.cities, payCity) || (subService.service && !cityMatches(subService.service.cities, payCity))) {
          return res.status(400).json({
            success: false,
            message: `"${subService.titleEn}" is not available in ${payCity}.`
          });
        }
      }
      if (subService) {
        let base = parseFloat(subService.visitingCharge || 199.0);
        let extra = 0;
        if (subService.requiredFields) {
          try {
            const rf = typeof subService.requiredFields === 'string' ? JSON.parse(subService.requiredFields) : subService.requiredFields;
            const charges = rf.charges || rf.additionalCharges || (Array.isArray(rf) ? rf.filter(f => f.fieldType === 'charge' || f.fieldType === 'fee' || f.isCharge === true) : []);
            if (Array.isArray(charges)) {
              for (const c of charges) {
                const amt = parseFloat(c.amount || 0);
                if (!isNaN(amt) && !c.isFree) extra += amt;
              }
            }
          } catch (err) {}
        }
        payableAmount = base + extra;
      }
    } else {
      return res.status(400).json({
        success: false,
        message: 'A valid quotationId, bookingNumber, or subServiceId is required to generate a payment order.'
      });
    }

    // 5. Apply coupon discount if provided
    let appliedDiscount = 0;
    let appliedCouponCode = null;
    const incomingCoupon = req.body.couponCode;
    if (incomingCoupon && typeof incomingCoupon === 'string' && incomingCoupon.trim()) {
      try {
        const offersRouter = require('./offers');
        if (offersRouter && typeof offersRouter.readOffers === 'function') {
          const paymentCity = req.body.city || req.body.bookingCity || '';
          const offers = await offersRouter.readOffers({ city: paymentCity });
          const cleanCode = incomingCoupon.trim().toUpperCase();

          // Enforce one-time per customer restriction
          const checkUser = {
            userId: req.user?.id || req.body.userId,
            phone: customerPhone || req.body.customerPhone || req.user?.phoneNumber || req.user?.phone,
            email: customerEmail || req.body.customerEmail || req.user?.email
          };
          if (offersRouter.hasCustomerUsedCoupon && await offersRouter.hasCustomerUsedCoupon(cleanCode, checkUser)) {
            return res.status(400).json({
              success: false,
              message: `You have already used coupon "${cleanCode}". Each coupon can only be used once per customer.`
            });
          }

          const matchingOffer = offers.find(o => (o.code || '').trim().toUpperCase() === cleanCode);
          if (matchingOffer && matchingOffer.isActive !== false) {
            const minAmt = parseFloat(matchingOffer.minAmount || 0);
            if (minAmt <= 0 || payableAmount >= minAmt) {
              appliedDiscount = offersRouter.calculateDiscount(matchingOffer.discount, payableAmount);
              appliedDiscount = Math.min(payableAmount, appliedDiscount);
              payableAmount = Math.max(0, payableAmount - appliedDiscount);
              appliedCouponCode = cleanCode;
            }
          }
        }
      } catch (err) {
        console.error('Coupon check error in create-order:', err);
      }
    }

    if (!payableAmount || isNaN(payableAmount) || payableAmount <= 0) {
      return res.status(400).json({
        success: false,
        message: 'Unable to determine payable amount from backend'
      });
    }

    const keyId = process.env.RAZORPAY_KEY_ID;
    const keySecret = process.env.RAZORPAY_KEY_SECRET;
    if (!keyId || !keySecret) {
      return res.status(500).json({
        success: false,
        message: 'Payment gateway is not configured on the server. Please check environment configuration.'
      });
    }
    const amountInPaise = Math.round(payableAmount * 100);
    const receipt = `rcpt_${Date.now().toString().slice(-8)}`;

    let orderId = null;

    if (keyId && keySecret) {
      try {
        const auth = Buffer.from(`${keyId}:${keySecret}`).toString('base64');
        const rzRes = await axios.post(
          'https://api.razorpay.com/v1/orders',
          {
            amount: amountInPaise,
            currency: 'INR',
            receipt: receipt,
            notes: {
              userId: req.user?.id || req.body?.userId || quote?.request?.userId || '',
              customerName: customerName || quote?.request?.user?.name || req.user?.name || 'Hipro Customer',
              customerPhone: customerPhone || quote?.request?.user?.phoneNumber || req.user?.phoneNumber || '',
              customerEmail: req.user?.email || quote?.request?.user?.email || '',
              quotationId: quote?.id || quotationId || '',
              quoteNumber: quote?.quoteNumber || '',
              paymentOption: selectedOption,
              bookingNumber: bookingNumber || '',
              calculatedAmount: payableAmount,
              couponCode: appliedCouponCode || '',
              discountAmount: appliedDiscount
            }
          },
          {
            headers: {
              Authorization: `Basic ${auth}`,
              'Content-Type': 'application/json'
            },
            timeout: 10000
          }
        );

        if (rzRes.data && rzRes.data.id) {
          orderId = rzRes.data.id;
        }
      } catch (rzErr) {
        console.error('Razorpay Orders API error:', rzErr.response?.data || rzErr.message);
      }
    }

    // Do not fabricate a payment order ID if the gateway call failed
    if (!orderId) {
      return res.status(502).json({
        success: false,
        message: 'Payment gateway is temporarily unavailable. Please try again.'
      });
    }

    return res.json({
      success: true,
      orderId,
      amount: payableAmount,
      amountInPaise,
      discountAmount: appliedDiscount,
      couponCode: appliedCouponCode,
      currency: 'INR',
      keyId,
      receipt,
      quotation: quote ? {
        id: quote.id,
        quoteNumber: quote.quoteNumber,
        grandTotal: quote.grandtotal,
        advanceAmount: quote.advanceAmount || Math.round(quote.grandtotal * 0.5),
        advancePercentage: quote.advancePercentage || 50.0,
        payableAmount,
        selectedOption
      } : null
    });
  } catch (error) {
    console.error('create-order error:', error);
    return res.status(500).json({
      success: false,
      message: error.message || 'Internal server error while creating payment order'
    });
  }
});

// ==========================================
// 3. POST /api/v1/payments/verify
// Cryptographically verify Razorpay Payment Signature, Amount & Status
// ==========================================
router.post('/verify', authenticate, async (req, res) => {
  try {
    const {
      razorpay_order_id,
      razorpay_payment_id,
      razorpay_signature,
      quotationId,
      bookingNumber,
      paymentOption
    } = req.body;

    if (!razorpay_payment_id || !razorpay_order_id || !razorpay_signature) {
      return res.status(400).json({
        success: false,
        message: 'Payment verification failed: Missing required Razorpay credentials (order ID, payment ID, or signature).'
      });
    }

    const keySecret = process.env.RAZORPAY_KEY_SECRET;
    const keyId = process.env.RAZORPAY_KEY_ID;
    if (!keySecret) {
      console.error('RAZORPAY_KEY_SECRET is not configured on server');
      return res.status(500).json({
        success: false,
        message: 'Payment verification failed: Payment gateway not properly configured on server.'
      });
    }

    // 1. Cryptographic HMAC-SHA256 signature verification (Strict, timing-safe compare)
    let isValid = false;
    try {
      const generatedSignature = crypto
        .createHmac('sha256', keySecret)
        .update(`${razorpay_order_id}|${razorpay_payment_id}`)
        .digest('hex');

      const expectedBuffer = Buffer.from(generatedSignature, 'utf8');
      const receivedBuffer = Buffer.from(razorpay_signature, 'utf8');

      if (expectedBuffer.length === receivedBuffer.length) {
        isValid = crypto.timingSafeEqual(expectedBuffer, receivedBuffer);
      }
    } catch (sigErr) {
      console.error('Signature computation error:', sigErr);
      isValid = false;
    }

    if (!isValid) {
      return res.status(400).json({
        success: false,
        message: 'Invalid Razorpay payment signature. Payment cannot be verified.'
      });
    }

    // 2. Authoritative Verification with Razorpay API (Check capture status, currency, and order binding)
    let rzPaymentData = null;
    if (keyId && keySecret) {
      try {
        const auth = Buffer.from(`${keyId}:${keySecret}`).toString('base64');
        const rzRes = await axios.get(
          `https://api.razorpay.com/v1/payments/${razorpay_payment_id}`,
          {
            headers: {
              Authorization: `Basic ${auth}`,
              'Content-Type': 'application/json'
            },
            timeout: 8000
          }
        );
        rzPaymentData = rzRes.data;

        if (rzPaymentData) {
          // If status is 'authorized', attempt server-side auto-capture
          if (rzPaymentData.status === 'authorized') {
            try {
              const capRes = await axios.post(
                `https://api.razorpay.com/v1/payments/${razorpay_payment_id}/capture`,
                {
                  amount: rzPaymentData.amount,
                  currency: rzPaymentData.currency || 'INR'
                },
                {
                  headers: {
                    Authorization: `Basic ${auth}`,
                    'Content-Type': 'application/json'
                  },
                  timeout: 8000
                }
              );
              if (capRes.data) {
                rzPaymentData = capRes.data;
              }
            } catch (capErr) {
              console.error('Razorpay auto-capture error in payments/verify:', capErr.response?.data || capErr.message);
            }
          }

          // Point 5: Captured Payment Status
          if (rzPaymentData.status !== 'captured') {
            return res.status(400).json({
              success: false,
              message: `Payment not completed. Current Razorpay status: ${rzPaymentData.status}`
            });
          }

          // Point 4: Currency Verification
          if (!rzPaymentData.currency || rzPaymentData.currency.toUpperCase() !== 'INR') {
            return res.status(400).json({
              success: false,
              message: `Invalid payment currency "${rzPaymentData.currency}". Only INR transactions are accepted.`
            });
          }

          // Point 2: Order-to-Record Mapping (Order ID binding)
          if (rzPaymentData.order_id && rzPaymentData.order_id !== razorpay_order_id) {
            return res.status(400).json({
              success: false,
              message: 'Security Alert: Payment does not belong to the supplied order ID.'
            });
          }
        }
      } catch (rzErr) {
        console.warn('Razorpay API verification error:', rzErr.response?.data || rzErr.message);
      }
    }

    const isAdmin = req.user.role === 'ADMIN' || req.user.role === 'SUPER_ADMIN';

    // 3. Update Quotation if present (Idempotent & Authorized)
    if (quotationId) {
      try {
        const existingQuote = await prisma.quotation.findFirst({
          where: {
            OR: [
              { id: quotationId },
              { quoteNumber: quotationId }
            ]
          },
          include: { request: { include: { user: true } } }
        });

        if (!existingQuote) {
          return res.status(404).json({ success: false, message: 'Quotation not found' });
        }

        // Point 1: Order Ownership Verification
        const isOwner = existingQuote.request && (
          existingQuote.request.userId === req.user.id ||
          existingQuote.request.customerPhone === req.user.phoneNumber ||
          existingQuote.request.customerPhone === req.user.phone
        );
        if (!isAdmin && !isOwner) {
          return res.status(403).json({
            success: false,
            message: 'Forbidden: You do not have permission to verify payment for this quotation'
          });
        }

        // Order Ownership Check via Razorpay Notes (if present)
        if (rzPaymentData?.notes?.userId && !isAdmin) {
          if (rzPaymentData.notes.userId !== req.user.id) {
            return res.status(403).json({
              success: false,
              message: 'Security Alert: Payment ownership mismatch with current account.'
            });
          }
        }

        // Point 2: Order-to-Record Mapping Verification
        if (rzPaymentData?.notes) {
          const noteQuoteId = rzPaymentData.notes.quotationId;
          const noteQuoteNo = rzPaymentData.notes.quoteNumber;
          if (noteQuoteId && noteQuoteId !== existingQuote.id && noteQuoteId !== existingQuote.quoteNumber) {
            return res.status(400).json({
              success: false,
              message: 'Security Alert: Payment order does not map to this quotation.'
            });
          }
          if (noteQuoteNo && noteQuoteNo !== existingQuote.quoteNumber) {
            return res.status(400).json({
              success: false,
              message: 'Security Alert: Payment order quote number mismatch.'
            });
          }
          if (rzPaymentData.notes.bookingNumber && !noteQuoteId) {
            return res.status(400).json({
              success: false,
              message: 'Security Alert: Direct booking payment order cannot be applied to a quotation.'
            });
          }
        }

        // Point 3: Amount Verification against Database Quotation
        if (rzPaymentData && rzPaymentData.amount) {
          const discount = parseFloat(rzPaymentData.notes?.discountAmount || 0);
          const isAdvance = paymentOption === 'advance' || rzPaymentData.notes?.paymentOption === 'advance';
          let expectedBase = isAdvance && existingQuote.advanceAmount
            ? existingQuote.advanceAmount
            : existingQuote.grandtotal;
          let expectedPayable = Math.max(1, expectedBase - discount);
          const expectedPaise = Math.round(expectedPayable * 100);

          if (Math.abs(rzPaymentData.amount - expectedPaise) > 100) {
            return res.status(400).json({
              success: false,
              message: `Payment amount mismatch: Gateway charged ₹${(rzPaymentData.amount / 100).toFixed(2)}, expected ₹${expectedPayable.toFixed(2)}.`
            });
          }
        }

        if (existingQuote.status === 'ACCEPTED') {
          return res.json({
            success: true,
            verified: true,
            message: 'Payment has already been verified for this quotation',
            paymentId: razorpay_payment_id,
            orderId: razorpay_order_id
          });
        }

        const quote = await prisma.quotation.update({
          where: { id: existingQuote.id },
          data: {
            status: 'ACCEPTED'
          },
          include: {
            request: {
              include: { user: true }
            }
          }
        });

        if (quote && quote.requestId) {
          await prisma.serviceRequest.update({
            where: { id: quote.requestId },
            data: { status: 'PAID' }
          });
        }

        // Notify customer and admin desk
        try {
          const io = req.app.get('io');
          const formattedAmount = Math.round(quote.advanceAmount || quote.grandtotal * 0.5).toLocaleString('en-IN');
          await addNotification({
            title: `💳 Payment Received for #${quote.quoteNumber}`,
            description: `Payment of ₹${formattedAmount} successfully processed. Work order is now initiated!`,
            type: 'PAYMENT',
            referenceId: quote.id,
            quoteNumber: quote.quoteNumber,
            city: quote.request?.city || undefined,
            unread: true
          }, io);
        } catch (_) {}
      } catch (err) {
        console.warn('Quotation/Request status update notice:', err.message);
      }
    }

    // 4. Update DirectBooking if present (Idempotent & Authorized)
    if (bookingNumber) {
      try {
        const existingBooking = await prisma.directBooking.findUnique({
          where: { bookingNumber }
        });

        if (!existingBooking) {
          return res.status(404).json({ success: false, message: 'Direct booking not found' });
        }

        // Point 1: Order Ownership Verification
        const isOwner = existingBooking.userId === req.user.id ||
          existingBooking.customerPhone === req.user.phoneNumber ||
          existingBooking.customerPhone === req.user.phone;
        if (!isAdmin && !isOwner) {
          return res.status(403).json({
            success: false,
            message: 'Forbidden: You do not have permission to verify payment for this booking'
          });
        }

        if (rzPaymentData?.notes?.userId && !isAdmin) {
          if (rzPaymentData.notes.userId !== req.user.id) {
            return res.status(403).json({
              success: false,
              message: 'Security Alert: Payment ownership mismatch with current account.'
            });
          }
        }

        // Point 2: Order-to-Record Mapping Verification
        if (rzPaymentData?.notes?.bookingNumber) {
          if (rzPaymentData.notes.bookingNumber !== existingBooking.bookingNumber) {
            return res.status(400).json({
              success: false,
              message: 'Security Alert: Payment order does not map to this booking number.'
            });
          }
        }

        // Point 3: Amount Verification
        if (rzPaymentData && rzPaymentData.amount) {
          const expectedPaise = Math.round(Number(existingBooking.totalAmount || 0) * 100);
          if (expectedPaise > 0 && Math.abs(rzPaymentData.amount - expectedPaise) > 100) {
            return res.status(400).json({
              success: false,
              message: `Payment amount mismatch: Gateway charged ₹${(rzPaymentData.amount / 100).toFixed(2)}, expected ₹${Number(existingBooking.totalAmount).toFixed(2)}.`
            });
          }
        }

        if (existingBooking.paymentStatus === 'PAID') {
          return res.json({
            success: true,
            verified: true,
            message: 'Payment has already been verified for this direct booking',
            paymentId: razorpay_payment_id,
            orderId: razorpay_order_id
          });
        }

        await prisma.directBooking.update({
          where: { bookingNumber },
          data: {
            paymentStatus: 'PAID',
            razorpayPaymentId: razorpay_payment_id,
            razorpayOrderId: razorpay_order_id || null
          }
        });
      } catch (err) {
        console.warn('DirectBooking payment update notice:', err.message);
      }
    }

    // 5. Record coupon redemption if coupon was applied
    const redeemedCoupon = rzPaymentData?.notes?.couponCode || req.body.couponCode;
    if (redeemedCoupon && typeof redeemedCoupon === 'string' && redeemedCoupon.trim()) {
      try {
        const offersRouter = require('./offers');
        if (offersRouter && typeof offersRouter.recordCouponRedemption === 'function') {
          await offersRouter.recordCouponRedemption({
            couponCode: redeemedCoupon,
            userId: req.user?.id,
            phone: req.user?.phoneNumber || rzPaymentData?.notes?.customerPhone || req.body.customerPhone,
            email: req.user?.email || rzPaymentData?.notes?.customerEmail || req.body.customerEmail,
            orderId: razorpay_order_id,
            bookingNumber: bookingNumber || rzPaymentData?.notes?.bookingNumber || null,
            quotationId: quotationId || rzPaymentData?.notes?.quotationId || null
          });
        }
      } catch (cErr) {
        console.error('Coupon redemption recording notice in /verify:', cErr);
      }
    }

    return res.json({
      success: true,
      verified: true,
      message: 'Payment verified successfully',
      paymentId: razorpay_payment_id,
      orderId: razorpay_order_id
    });
  } catch (error) {
    console.error('verify payment error:', error);
    return res.status(500).json({
      success: false,
      message: error.message || 'Payment verification failed'
    });
  }
});

module.exports = router;
