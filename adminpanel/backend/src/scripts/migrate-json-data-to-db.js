require('dotenv').config();
const fs = require('fs');
const path = require('path');
const prisma = require('../prisma');
const { resolveCity, cleanCityName } = require('../utils/city');

const DATA_DIR = path.join(__dirname, '../data');

const statements = [
  // ---------------------------------------------------------
  // ENT Categories
  // ---------------------------------------------------------
  `CREATE TABLE IF NOT EXISTS "EntCategory" (
    "id" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "slug" TEXT NOT NULL,
    "tagline" TEXT NOT NULL DEFAULT '',
    "icon" TEXT NOT NULL DEFAULT '',
    "color" TEXT NOT NULL DEFAULT '',
    "imageUrl" TEXT NOT NULL DEFAULT '',
    "displayOrder" INTEGER NOT NULL DEFAULT 0,
    "isActive" BOOLEAN NOT NULL DEFAULT TRUE,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "EntCategory_pkey" PRIMARY KEY ("id")
  )`,
  `CREATE UNIQUE INDEX IF NOT EXISTS "EntCategory_name_key" ON "EntCategory"("name")`,
  `CREATE UNIQUE INDEX IF NOT EXISTS "EntCategory_slug_key" ON "EntCategory"("slug")`,
  `CREATE INDEX IF NOT EXISTS "EntCategory_isActive_idx" ON "EntCategory"("isActive")`,
  `CREATE INDEX IF NOT EXISTS "EntCategory_displayOrder_idx" ON "EntCategory"("displayOrder")`,

  // ---------------------------------------------------------
  // ENT Experiences (city-scoped)
  // ---------------------------------------------------------
  `CREATE TABLE IF NOT EXISTS "EntExperience" (
    "id" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "tagline" TEXT NOT NULL DEFAULT '',
    "city" TEXT NOT NULL,
    "cityId" TEXT,
    "locationDetails" TEXT NOT NULL DEFAULT '',
    "categoryId" TEXT,
    "category" TEXT NOT NULL DEFAULT '',
    "rating" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "reviewsCount" INTEGER NOT NULL DEFAULT 0,
    "startingPrice" DOUBLE PRECISION NOT NULL,
    "originalPrice" DOUBLE PRECISION,
    "discountBadge" TEXT NOT NULL DEFAULT '',
    "duration" TEXT NOT NULL DEFAULT '',
    "groupSize" TEXT NOT NULL DEFAULT '',
    "minAge" INTEGER,
    "difficulty" TEXT NOT NULL DEFAULT '',
    "imageUrl" TEXT NOT NULL DEFAULT '',
    "gallery" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    "inclusions" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    "safetyGuidelines" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    "slots" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    "reportingPoint" TEXT NOT NULL DEFAULT '',
    "vendorId" TEXT,
    "vendorName" TEXT NOT NULL DEFAULT '',
    "vendorBusiness" TEXT NOT NULL DEFAULT '',
    "vendorPhone" TEXT NOT NULL DEFAULT '',
    "isFeatured" BOOLEAN NOT NULL DEFAULT FALSE,
    "isActive" BOOLEAN NOT NULL DEFAULT TRUE,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "EntExperience_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "EntExperience_cityId_fkey" FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT "EntExperience_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES "EntCategory"("id") ON DELETE SET NULL ON UPDATE CASCADE
  )`,
  `CREATE INDEX IF NOT EXISTS "EntExperience_city_idx" ON "EntExperience"("city")`,
  `CREATE INDEX IF NOT EXISTS "EntExperience_cityId_idx" ON "EntExperience"("cityId")`,
  `CREATE INDEX IF NOT EXISTS "EntExperience_categoryId_idx" ON "EntExperience"("categoryId")`,
  `CREATE INDEX IF NOT EXISTS "EntExperience_isActive_idx" ON "EntExperience"("isActive")`,
  `CREATE INDEX IF NOT EXISTS "EntExperience_isFeatured_idx" ON "EntExperience"("isFeatured")`,

  // ---------------------------------------------------------
  // ENT Bookings (city-scoped)
  // ---------------------------------------------------------
  `CREATE TABLE IF NOT EXISTS "EntBooking" (
    "id" TEXT NOT NULL,
    "bookingCode" TEXT NOT NULL,
    "entId" TEXT,
    "experienceTitle" TEXT NOT NULL DEFAULT '',
    "title" TEXT NOT NULL DEFAULT '',
    "city" TEXT NOT NULL DEFAULT '',
    "cityId" TEXT,
    "category" TEXT NOT NULL DEFAULT '',
    "imageUrl" TEXT NOT NULL DEFAULT '',
    "reportingPoint" TEXT NOT NULL DEFAULT '',
    "vendorId" TEXT NOT NULL DEFAULT '',
    "vendorName" TEXT NOT NULL DEFAULT '',
    "vendorBusiness" TEXT NOT NULL DEFAULT '',
    "vendorPhone" TEXT NOT NULL DEFAULT '',
    "userId" TEXT NOT NULL,
    "travelerName" TEXT NOT NULL,
    "travelerPhone" TEXT NOT NULL,
    "travelDate" TEXT NOT NULL,
    "timeSlot" TEXT NOT NULL,
    "guestsCount" INTEGER NOT NULL DEFAULT 1,
    "unitPrice" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "baseAmount" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "taxGST" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "totalAmount" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "currency" TEXT NOT NULL DEFAULT 'INR',
    "notes" TEXT NOT NULL DEFAULT '',
    "razorpayPaymentId" TEXT,
    "razorpayOrderId" TEXT,
    "status" TEXT NOT NULL DEFAULT 'CONFIRMED',
    "paymentStatus" TEXT NOT NULL DEFAULT 'PAID',
    "cancelReason" TEXT,
    "refundStatus" TEXT,
    "cancelledAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "EntBooking_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "EntBooking_entId_fkey" FOREIGN KEY ("entId") REFERENCES "EntExperience"("id") ON DELETE SET NULL ON UPDATE CASCADE,
    CONSTRAINT "EntBooking_cityId_fkey" FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE
  )`,
  `CREATE UNIQUE INDEX IF NOT EXISTS "EntBooking_bookingCode_key" ON "EntBooking"("bookingCode")`,
  `CREATE INDEX IF NOT EXISTS "EntBooking_entId_idx" ON "EntBooking"("entId")`,
  `CREATE INDEX IF NOT EXISTS "EntBooking_city_idx" ON "EntBooking"("city")`,
  `CREATE INDEX IF NOT EXISTS "EntBooking_cityId_idx" ON "EntBooking"("cityId")`,
  `CREATE INDEX IF NOT EXISTS "EntBooking_userId_idx" ON "EntBooking"("userId")`,
  `CREATE INDEX IF NOT EXISTS "EntBooking_vendorId_idx" ON "EntBooking"("vendorId")`,
  `CREATE INDEX IF NOT EXISTS "EntBooking_status_idx" ON "EntBooking"("status")`,

  // ---------------------------------------------------------
  // ENT Reviews
  // ---------------------------------------------------------
  `CREATE TABLE IF NOT EXISTS "EntReview" (
    "id" TEXT NOT NULL,
    "entId" TEXT NOT NULL,
    "userName" TEXT NOT NULL,
    "rating" DOUBLE PRECISION NOT NULL,
    "comment" TEXT NOT NULL DEFAULT '',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "EntReview_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "EntReview_entId_fkey" FOREIGN KEY ("entId") REFERENCES "EntExperience"("id") ON DELETE CASCADE ON UPDATE CASCADE
  )`,
  `CREATE INDEX IF NOT EXISTS "EntReview_entId_idx" ON "EntReview"("entId")`,

  // ---------------------------------------------------------
  // Chat Threads & Messages (DB-backed)
  // ---------------------------------------------------------
  `CREATE TABLE IF NOT EXISTS "ChatThread" (
    "id" TEXT NOT NULL,
    "customerId" TEXT,
    "customerName" TEXT NOT NULL DEFAULT 'Client',
    "customerPhone" TEXT NOT NULL DEFAULT '',
    "contextType" TEXT NOT NULL DEFAULT 'GENERAL',
    "contextTag" TEXT NOT NULL DEFAULT '',
    "quoteNumber" TEXT NOT NULL DEFAULT '',
    "requestNumber" TEXT NOT NULL DEFAULT '',
    "bookingNumber" TEXT NOT NULL DEFAULT '',
    "vendorId" TEXT,
    "city" TEXT,
    "cityId" TEXT,
    "lastMessage" TEXT NOT NULL DEFAULT '',
    "lastMessageTime" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "unreadCountAdmin" INTEGER NOT NULL DEFAULT 0,
    "unreadCountCustomer" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "ChatThread_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "ChatThread_cityId_fkey" FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE
  )`,
  `CREATE INDEX IF NOT EXISTS "ChatThread_customerId_idx" ON "ChatThread"("customerId")`,
  `CREATE INDEX IF NOT EXISTS "ChatThread_vendorId_idx" ON "ChatThread"("vendorId")`,
  `CREATE INDEX IF NOT EXISTS "ChatThread_city_idx" ON "ChatThread"("city")`,
  `CREATE INDEX IF NOT EXISTS "ChatThread_lastMessageTime_idx" ON "ChatThread"("lastMessageTime")`,

  `CREATE TABLE IF NOT EXISTS "ChatMessage" (
    "id" TEXT NOT NULL,
    "threadId" TEXT NOT NULL,
    "sender" TEXT NOT NULL,
    "senderName" TEXT NOT NULL DEFAULT '',
    "text" TEXT NOT NULL,
    "isRead" BOOLEAN NOT NULL DEFAULT FALSE,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "ChatMessage_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "ChatMessage_threadId_fkey" FOREIGN KEY ("threadId") REFERENCES "ChatThread"("id") ON DELETE CASCADE ON UPDATE CASCADE
  )`,
  `CREATE INDEX IF NOT EXISTS "ChatMessage_threadId_createdAt_idx" ON "ChatMessage"("threadId", "createdAt")`,

  // ---------------------------------------------------------
  // Notifications (DB-backed, optional city link)
  // ---------------------------------------------------------
  `CREATE TABLE IF NOT EXISTS "Notification" (
    "id" TEXT NOT NULL,
    "title" TEXT NOT NULL DEFAULT '',
    "description" TEXT NOT NULL DEFAULT '',
    "imageUrl" TEXT NOT NULL DEFAULT '',
    "type" TEXT NOT NULL DEFAULT '',
    "userId" TEXT,
    "isBroadcast" BOOLEAN NOT NULL DEFAULT FALSE,
    "referenceId" TEXT NOT NULL DEFAULT '',
    "threadId" TEXT NOT NULL DEFAULT '',
    "quoteNumber" TEXT NOT NULL DEFAULT '',
    "grandTotal" DOUBLE PRECISION NOT NULL DEFAULT 0,
    "requestId" TEXT NOT NULL DEFAULT '',
    "requestNumber" TEXT NOT NULL DEFAULT '',
    "bookingNumber" TEXT NOT NULL DEFAULT '',
    "projectName" TEXT NOT NULL DEFAULT '',
    "location" TEXT NOT NULL DEFAULT '',
    "city" TEXT,
    "cityId" TEXT,
    "unread" BOOLEAN NOT NULL DEFAULT TRUE,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "Notification_pkey" PRIMARY KEY ("id"),
    CONSTRAINT "Notification_cityId_fkey" FOREIGN KEY ("cityId") REFERENCES "City"("id") ON DELETE SET NULL ON UPDATE CASCADE
  )`,
  `CREATE INDEX IF NOT EXISTS "Notification_userId_idx" ON "Notification"("userId")`,
  `CREATE INDEX IF NOT EXISTS "Notification_isBroadcast_idx" ON "Notification"("isBroadcast")`,
  `CREATE INDEX IF NOT EXISTS "Notification_type_idx" ON "Notification"("type")`,
  `CREATE INDEX IF NOT EXISTS "Notification_city_idx" ON "Notification"("city")`,
  `CREATE INDEX IF NOT EXISTS "Notification_createdAt_idx" ON "Notification"("createdAt")`,

  // ---------------------------------------------------------
  // FCM Tokens
  // ---------------------------------------------------------
  `CREATE TABLE IF NOT EXISTS "FcmToken" (
    "token" TEXT NOT NULL,
    "userId" TEXT,
    "platform" TEXT NOT NULL DEFAULT 'android',
    "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "FcmToken_pkey" PRIMARY KEY ("token")
  )`,
  `CREATE INDEX IF NOT EXISTS "FcmToken_userId_idx" ON "FcmToken"("userId")`,
];

function readJsonFile(filePath, fallback) {
  try {
    if (!fs.existsSync(filePath)) return fallback;
    const raw = fs.readFileSync(filePath, 'utf8').replace(/^\uFEFF/, '');
    return JSON.parse(raw);
  } catch (err) {
    console.warn(`Could not parse ${filePath}:`, err.message);
    return fallback;
  }
}

function parseDate(value, fallback = new Date()) {
  if (!value) return fallback;
  const d = new Date(value);
  return isNaN(d.getTime()) ? fallback : d;
}

function toStringArray(value) {
  return Array.isArray(value) ? value.map((v) => String(v)) : [];
}

async function resolveCityFields(rawCity) {
  const raw = cleanCityName(rawCity);
  if (!raw) return { name: null, id: null };
  const resolved = await resolveCity(raw);
  return {
    name: resolved.name || raw,
    id: resolved.id || null,
  };
}

async function seedEntData() {
  const entDir = path.join(DATA_DIR, 'ent');
  const categories = readJsonFile(path.join(entDir, 'ent_categories.json'), []);
  const experiences = readJsonFile(path.join(entDir, 'ent_experiences.json'), []);
  const bookings = readJsonFile(path.join(entDir, 'ent_bookings.json'), []);
  const reviews = readJsonFile(path.join(entDir, 'ent_reviews.json'), []);

  // Categories
  for (const cat of categories || []) {
    if (!cat || !cat.id || !cat.name) continue;
    const slug = cat.slug || String(cat.name).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
    const data = {
      name: String(cat.name),
      slug,
      tagline: cat.tagline || '',
      icon: cat.icon || '',
      color: cat.color || '',
      imageUrl: cat.imageUrl || '',
      displayOrder: Number(cat.displayOrder) || 0,
      isActive: cat.isActive !== false,
    };
    try {
      await prisma.entCategory.upsert({
        where: { id: String(cat.id) },
        update: data,
        create: {
          id: String(cat.id),
          ...data,
          createdAt: parseDate(cat.createdAt),
        },
      });
    } catch (err) {
      console.warn(`Skipping ENT category ${cat.id}:`, err.message);
    }
  }

  const categoryRows = await prisma.entCategory.findMany({ select: { id: true, name: true } });
  const categoryIds = new Set(categoryRows.map((c) => c.id));

  // Experiences
  const entCityMap = new Map();
  for (const exp of experiences || []) {
    if (!exp || !exp.id) continue;
    const cityFields = await resolveCityFields(exp.city);
    const cityName = cityFields.name || cleanCityName(exp.city) || 'Bhilwara';
    const cityFieldsResolved = cityFields.name
      ? cityFields
      : await resolveCityFields(cityName);

    let categoryId = exp.categoryId || null;
    if (categoryId && !categoryIds.has(categoryId)) {
      const match = categoryRows.find((c) => c.name.toLowerCase() === String(exp.category || '').toLowerCase());
      categoryId = match ? match.id : null;
    }

    const data = {
      title: String(exp.title || 'Untitled'),
      tagline: exp.tagline || '',
      city: cityName,
      cityId: cityFieldsResolved.id || null,
      locationDetails: exp.locationDetails || '',
      categoryId,
      category: exp.category || '',
      rating: Number(exp.rating) || 0,
      reviewsCount: Number(exp.reviewsCount) || 0,
      startingPrice: Number(exp.startingPrice) || 0,
      originalPrice: exp.originalPrice !== undefined && exp.originalPrice !== null ? Number(exp.originalPrice) : null,
      discountBadge: exp.discountBadge || '',
      duration: exp.duration || '',
      groupSize: exp.groupSize || '',
      minAge: exp.minAge !== undefined && exp.minAge !== null && exp.minAge !== '' ? Number(exp.minAge) : null,
      difficulty: exp.difficulty || '',
      imageUrl: exp.imageUrl || '',
      gallery: toStringArray(exp.gallery),
      inclusions: toStringArray(exp.inclusions),
      safetyGuidelines: toStringArray(exp.safetyGuidelines),
      slots: toStringArray(exp.slots),
      reportingPoint: exp.reportingPoint || '',
      vendorId: exp.vendorId || null,
      vendorName: exp.vendorName || '',
      vendorBusiness: exp.vendorBusiness || '',
      vendorPhone: exp.vendorPhone || '',
      isFeatured: !!exp.isFeatured,
      isActive: exp.isActive !== false,
    };

    try {
      await prisma.entExperience.upsert({
        where: { id: String(exp.id) },
        update: data,
        create: {
          id: String(exp.id),
          ...data,
          createdAt: parseDate(exp.createdAt),
        },
      });
      entCityMap.set(String(exp.id), { city: cityName, cityId: data.cityId });
    } catch (err) {
      console.warn(`Skipping ENT experience ${exp.id}:`, err.message);
    }
  }

  // Bookings
  const entIds = new Set(entCityMap.keys());
  for (const b of bookings || []) {
    if (!b || !b.id || !b.bookingCode) continue;
    const entInfo = b.entId ? entCityMap.get(String(b.entId)) : null;
    const cityFields = await resolveCityFields(b.city || entInfo?.city || '');
    const entId = b.entId && entIds.has(String(b.entId)) ? String(b.entId) : null;
    const data = {
      bookingCode: String(b.bookingCode),
      entId,
      experienceTitle: b.experienceTitle || b.title || '',
      title: b.title || b.experienceTitle || '',
      city: cityFields.name || cleanCityName(b.city) || '',
      cityId: cityFields.id || entInfo?.cityId || null,
      category: b.category || '',
      imageUrl: b.imageUrl || '',
      reportingPoint: b.reportingPoint || '',
      vendorId: b.vendorId || '',
      vendorName: b.vendorName || '',
      vendorBusiness: b.vendorBusiness || '',
      vendorPhone: b.vendorPhone || '',
      userId: String(b.userId || ''),
      travelerName: String(b.travelerName || ''),
      travelerPhone: String(b.travelerPhone || ''),
      travelDate: String(b.travelDate || b.date || ''),
      timeSlot: String(b.timeSlot || ''),
      guestsCount: Math.max(1, parseInt(b.guestsCount, 10) || 1),
      unitPrice: Number(b.unitPrice) || 0,
      baseAmount: Number(b.baseAmount) || 0,
      taxGST: Number(b.taxGST) || 0,
      totalAmount: Number(b.totalAmount) || 0,
      currency: b.currency || 'INR',
      notes: b.notes || '',
      razorpayPaymentId: b.razorpayPaymentId || null,
      razorpayOrderId: b.razorpayOrderId || null,
      status: b.status || 'CONFIRMED',
      paymentStatus: b.paymentStatus || 'PAID',
      cancelReason: b.cancelReason || null,
      refundStatus: b.refundStatus || null,
      cancelledAt: b.cancelledAt ? parseDate(b.cancelledAt) : null,
    };

    try {
      await prisma.entBooking.upsert({
        where: { id: String(b.id) },
        update: data,
        create: {
          id: String(b.id),
          ...data,
          createdAt: parseDate(b.createdAt),
        },
      });
    } catch (err) {
      console.warn(`Skipping ENT booking ${b.id}:`, err.message);
    }
  }

  // Reviews
  for (const r of reviews || []) {
    if (!r || !r.id) continue;
    const entId = String(r.entId || r.experienceId || '');
    if (!entId || !entIds.has(entId)) {
      console.warn(`Skipping ENT review ${r.id}: linked experience not found`);
      continue;
    }
    const data = {
      entId,
      userName: String(r.userName || 'Customer'),
      rating: Math.max(1, Math.min(5, Number(r.rating) || 5)),
      comment: r.comment || '',
    };
    try {
      await prisma.entReview.upsert({
        where: { id: String(r.id) },
        update: data,
        create: {
          id: String(r.id),
          ...data,
          createdAt: parseDate(r.createdAt),
        },
      });
    } catch (err) {
      console.warn(`Skipping ENT review ${r.id}:`, err.message);
    }
  }

  // Recalculate ratings/counts for experiences that have migrated reviews
  try {
    const ratings = await prisma.entReview.groupBy({
      by: ['entId'],
      _avg: { rating: true },
      _count: { _all: true },
    });
    for (const row of ratings) {
      await prisma.entExperience.update({
        where: { id: row.entId },
        data: {
          rating: Number((row._avg.rating || 0).toFixed(1)),
          reviewsCount: row._count._all,
        },
      }).catch(() => {});
    }
  } catch (_) {}

  return {
    categories: categories?.length || 0,
    experiences: experiences?.length || 0,
    bookings: bookings?.length || 0,
    reviews: reviews?.length || 0,
  };
}

async function inferCityForThread(thread) {
  if (thread.city) {
    const fields = await resolveCityFields(thread.city);
    if (fields.name) return fields;
  }
  try {
    if (thread.requestNumber) {
      const request = await prisma.serviceRequest.findFirst({
        where: { requestNumber: String(thread.requestNumber) },
        select: { city: true },
      });
      if (request?.city) return resolveCityFields(request.city);
    }
    if (thread.quoteNumber) {
      const quote = await prisma.quotation.findFirst({
        where: { quoteNumber: String(thread.quoteNumber) },
        include: { request: { select: { city: true } } },
      });
      if (quote?.request?.city) return resolveCityFields(quote.request.city);
    }
    if (thread.bookingNumber) {
      const booking = await prisma.directBooking.findFirst({
        where: { bookingNumber: String(thread.bookingNumber) },
        select: { city: true },
      });
      if (booking?.city) return resolveCityFields(booking.city);
    }
  } catch (_) {}
  return { name: null, id: null };
}

async function seedChatData() {
  const chatData = readJsonFile(path.join(DATA_DIR, 'chats.json'), { threads: [], messages: [] });
  const threads = Array.isArray(chatData.threads) ? chatData.threads : [];
  const messages = Array.isArray(chatData.messages) ? chatData.messages : [];

  for (const t of threads) {
    if (!t || !t.id) continue;
    const cityFields = await inferCityForThread(t);
    const data = {
      customerId: t.customerId || null,
      customerName: t.customerName || 'Client',
      customerPhone: t.customerPhone || '',
      contextType: t.contextType || 'GENERAL',
      contextTag: t.contextTag || '',
      quoteNumber: t.quoteNumber || '',
      requestNumber: t.requestNumber || '',
      bookingNumber: t.bookingNumber || '',
      vendorId: t.vendorId || null,
      city: cityFields.name || null,
      cityId: cityFields.id || null,
      lastMessage: t.lastMessage || '',
      lastMessageTime: parseDate(t.lastMessageTime, parseDate(t.createdAt)),
      unreadCountAdmin: Number(t.unreadCountAdmin) || 0,
      unreadCountCustomer: Number(t.unreadCountCustomer) || 0,
    };
    try {
      await prisma.chatThread.upsert({
        where: { id: String(t.id) },
        update: data,
        create: {
          id: String(t.id),
          ...data,
          createdAt: parseDate(t.createdAt),
        },
      });
    } catch (err) {
      console.warn(`Skipping chat thread ${t.id}:`, err.message);
    }
  }

  const threadIds = new Set(
    (await prisma.chatThread.findMany({ select: { id: true } })).map((t) => t.id)
  );

  for (const m of messages) {
    if (!m || !m.id || !m.threadId) continue;
    if (!threadIds.has(String(m.threadId))) {
      console.warn(`Skipping chat message ${m.id}: thread not found`);
      continue;
    }
    const data = {
      threadId: String(m.threadId),
      sender: m.sender || 'customer',
      senderName: m.senderName || '',
      text: m.text || '',
      isRead: !!m.isRead,
    };
    try {
      await prisma.chatMessage.upsert({
        where: { id: String(m.id) },
        update: data,
        create: {
          id: String(m.id),
          ...data,
          createdAt: parseDate(m.createdAt),
        },
      });
    } catch (err) {
      console.warn(`Skipping chat message ${m.id}:`, err.message);
    }
  }

  return { threads: threads.length, messages: messages.length };
}

async function seedNotificationsAndTokens() {
  const uploadsDir = path.join(__dirname, '../../uploads');
  const notifications = readJsonFile(path.join(uploadsDir, 'notifications.json'), []);
  const tokens = readJsonFile(path.join(uploadsDir, 'fcm_tokens.json'), []);

  let notificationsCount = 0;
  for (const n of Array.isArray(notifications) ? notifications : []) {
    if (!n || !n.id) continue;
    const cityFields = n.city ? await resolveCityFields(n.city) : { name: null, id: null };
    const createdAt = parseDate(n.timestamp || n.createdAt);
    const data = {
      title: n.title || '',
      description: n.description || '',
      imageUrl: n.imageUrl || '',
      type: n.type || '',
      userId: n.userId || null,
      isBroadcast: !!n.isBroadcast,
      referenceId: n.referenceId || '',
      threadId: n.threadId || '',
      quoteNumber: n.quoteNumber || '',
      grandTotal: Number(n.grandTotal) || 0,
      requestId: n.requestId || '',
      requestNumber: n.requestNumber || '',
      bookingNumber: n.bookingNumber || '',
      projectName: n.projectName || '',
      location: n.location || '',
      city: cityFields.name,
      cityId: cityFields.id,
      unread: n.unread !== false,
    };
    try {
      await prisma.notification.upsert({
        where: { id: String(n.id) },
        update: data,
        create: {
          id: String(n.id),
          ...data,
          createdAt,
        },
      });
      notificationsCount++;
    } catch (err) {
      console.warn(`Skipping notification ${n.id}:`, err.message);
    }
  }

  let tokensCount = 0;
  for (const t of Array.isArray(tokens) ? tokens : []) {
    if (!t || !t.token) continue;
    const updatedAt = parseDate(t.updatedAt);
    const data = {
      userId: t.userId || null,
      platform: t.platform || 'android',
      updatedAt,
    };
    try {
      await prisma.fcmToken.upsert({
        where: { token: String(t.token) },
        update: data,
        create: {
          token: String(t.token),
          ...data,
        },
      });
      tokensCount++;
    } catch (err) {
      console.warn(`Skipping FCM token:`, err.message);
    }
  }

  return { notifications: notificationsCount, tokens: tokensCount };
}

(async () => {
  console.log('Running additive DB migration for ENT, Chat, Notifications & FCM...');
  for (const sql of statements) {
    await prisma.$executeRawUnsafe(sql);
  }
  console.log(`Schema ready. Executed ${statements.length} additive statements.`);

  console.log('Backfilling legacy JSON data into database (idempotent upserts)...');
  const entCounts = await seedEntData();
  const chatCounts = await seedChatData();
  const notifCounts = await seedNotificationsAndTokens();

  console.log('Backfill processed:', { ...entCounts, ...chatCounts, ...notifCounts });

  const dbCounts = {
    EntCategory: await prisma.entCategory.count(),
    EntExperience: await prisma.entExperience.count(),
    EntBooking: await prisma.entBooking.count(),
    EntReview: await prisma.entReview.count(),
    ChatThread: await prisma.chatThread.count(),
    ChatMessage: await prisma.chatMessage.count(),
    Notification: await prisma.notification.count(),
    FcmToken: await prisma.fcmToken.count(),
  };
  console.log('Database row counts:', dbCounts);

  await prisma.$disconnect();
})().catch(async (e) => {
  console.error('Migration failed:', e);
  if (prisma) await prisma.$disconnect();
  process.exit(1);
});
