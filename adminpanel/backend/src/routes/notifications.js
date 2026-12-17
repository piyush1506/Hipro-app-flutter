const express = require('express');
const router = express.Router();
const fs = require('fs');
const path = require('path');
const prisma = require('../prisma');
const { resolveCity } = require('../utils/city');
const { authenticate, requireAdmin } = require('../middleware/auth');

function toIso(value) {
  if (!value) return new Date().toISOString();
  return value instanceof Date ? value.toISOString() : String(value);
}

function serializeNotification(n) {
  return {
    id: n.id,
    title: n.title || '',
    description: n.description || '',
    imageUrl: n.imageUrl || '',
    type: n.type || '',
    userId: n.userId || null,
    isBroadcast: !!n.isBroadcast,
    referenceId: n.referenceId || '',
    threadId: n.threadId || '',
    quoteNumber: n.quoteNumber || '',
    grandTotal: n.grandTotal || 0,
    requestId: n.requestId || '',
    requestNumber: n.requestNumber || '',
    bookingNumber: n.bookingNumber || '',
    projectName: n.projectName || '',
    location: n.location || '',
    city: n.city || null,
    cityId: n.cityId || null,
    unread: n.unread !== false,
    timestamp: toIso(n.createdAt),
  };
}

function serializeFcmToken(t) {
  return {
    token: t.token,
    userId: t.userId || null,
    platform: t.platform || 'android',
    updatedAt: toIso(t.updatedAt),
  };
}

async function readNotifications(options = {}) {
  const hasOptions = options && typeof options === 'object' && !Array.isArray(options) &&
    ('where' in options || 'take' in options || 'orderBy' in options);
  const where = hasOptions ? (options.where || {}) : {};
  const rows = await prisma.notification.findMany({
    where,
    orderBy: { createdAt: 'desc' },
    take: 100,
  });
  return rows.map(serializeNotification);
}

async function readFcmTokens() {
  try {
    const rows = await prisma.fcmToken.findMany({
      orderBy: { updatedAt: 'desc' },
    });
    return rows.map(serializeFcmToken);
  } catch (err) {
    console.error('Error reading FCM tokens:', err.message);
    return [];
  }
}

let admin = null;
let getMessaging = null;
try {
  admin = require('firebase-admin');
  try {
    ({ getMessaging } = require('firebase-admin/messaging'));
  } catch (_) {}
} catch (e) {
  console.log('firebase-admin module not loaded yet:', e.message);
}

let isFirebaseInitialized = false;

function getAdminApps() {
  if (!admin) return [];
  if (typeof admin.getApps === 'function') {
    return admin.getApps();
  }
  return Array.isArray(admin.apps) ? admin.apps : [];
}

function initFirebaseAdmin() {
  if (!admin) return null;
  const existingApps = getAdminApps();
  if (isFirebaseInitialized || existingApps.length > 0) {
    isFirebaseInitialized = true;
    return existingApps[0] || admin;
  }

  try {
    let serviceAccount = null;

    if (process.env.FIREBASE_SERVICE_ACCOUNT) {
      try {
        serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
      } catch (e) {
        console.error('Failed to parse FIREBASE_SERVICE_ACCOUNT env:', e);
      }
    }

    if (!serviceAccount) {
      const candidates = [
        path.join(__dirname, '../../firebase-service-account.json'),
        path.join(__dirname, '../../../firebase-service-account.json'),
        path.join(__dirname, '../../config/firebase-service-account.json'),
        path.join(__dirname, '../../../android/app/google-services.json')
      ];
      for (const p of candidates) {
        if (fs.existsSync(p)) {
          try {
            serviceAccount = JSON.parse(fs.readFileSync(p, 'utf-8'));
            if (serviceAccount.project_id && serviceAccount.private_key) {
              break;
            }
          } catch (_) {}
        }
      }
    }

    if (serviceAccount && serviceAccount.private_key) {
      const app = admin.initializeApp({
        credential: admin.credential ? admin.credential.cert(serviceAccount) : (admin.cert ? admin.cert(serviceAccount) : undefined)
      });
      isFirebaseInitialized = true;
      console.log('✅ Firebase Admin SDK initialized with service account');
      return app;
    } else {
      try {
        const app = admin.initializeApp({
          projectId: process.env.FIREBASE_PROJECT_ID || 'hipro-e3170'
        });
        isFirebaseInitialized = true;
        console.log('✅ Firebase Admin SDK initialized for project hipro-e3170');
        return app;
      } catch (errDef) {
        console.log('ℹ️ Firebase Admin SDK waiting for service credentials:', errDef.message);
      }
    }
  } catch (err) {
    console.error('Firebase Admin init error:', err);
  }
  return null;
}

// Attempt initial setup
initFirebaseAdmin();

async function sendPushNotificationToTokens(notification) {
  try {
    const fcmApp = initFirebaseAdmin();
    const apps = getAdminApps();
    if (!fcmApp && apps.length === 0) return;

    const tokens = await readFcmTokens();
    if (!tokens || tokens.length === 0) return;

    let targetTokens = tokens;
    if (notification.userId) {
      targetTokens = tokens.filter(t => t.userId && String(t.userId).trim() === String(notification.userId).trim());
    } else if (!notification.isBroadcast) {
      return;
    }

    const tokenList = targetTokens.map(t => t.token).filter(t => t && typeof t === 'string' && t.trim().length > 10);
    if (tokenList.length === 0) return;

    const payload = {
      notification: {
        title: notification.title || '',
        body: notification.description || ''
      },
      data: {
        type: String(notification.type || ''),
        threadId: String(notification.threadId || notification.referenceId || ''),
        referenceId: String(notification.referenceId || notification.threadId || ''),
        quoteNumber: String(notification.quoteNumber || ''),
        requestNumber: String(notification.requestNumber || notification.requestId || ''),
        bookingNumber: String(notification.bookingNumber || ''),
        title: String(notification.title || ''),
        body: String(notification.description || '')
      },
      android: {
        priority: 'high',
        notification: {
          channelId: 'hipro_notifications_channel',
          sound: 'default',
          clickAction: 'FLUTTER_NOTIFICATION_CLICK'
        }
      }
    };

    let messaging = null;
    if (getMessaging) {
      messaging = getMessaging(fcmApp || apps[0]);
    } else if (typeof admin.messaging === 'function') {
      messaging = admin.messaging();
    }

    if (!messaging || typeof messaging.sendEachForMulticast !== 'function') {
      console.warn('[FCM Multicast] Messaging client not available');
      return;
    }

    const response = await messaging.sendEachForMulticast({
      tokens: tokenList,
      notification: payload.notification,
      data: payload.data,
      android: payload.android
    });

    console.log(`[FCM Multicast] Sent to ${tokenList.length} devices. Success: ${response.successCount}, Failure: ${response.failureCount}`);
  } catch (err) {
    console.error('[FCM Multicast] Error sending notification:', err.message);
  }
}

async function addNotification(notification, io = null) {
  const rawCity = notification.city || notification.locationCity || notification.cityName;
  let cityName = null;
  let cityId = null;
  if (rawCity && String(rawCity).trim() && String(rawCity).trim().toLowerCase() !== 'all') {
    const resolved = await resolveCity(rawCity);
    cityName = resolved.name || String(rawCity).trim();
    cityId = resolved.id || null;
  }

  const timestamp = notification.timestamp ? new Date(notification.timestamp) : new Date();
  const createdAt = isNaN(timestamp.getTime()) ? new Date() : timestamp;

  const created = await prisma.notification.create({
    data: {
      id: notification.id || `notif_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      title: notification.title || '',
      description: notification.description || '',
      imageUrl: notification.imageUrl || '',
      type: notification.type || '',
      userId: notification.userId || notification.targetUserId || null,
      isBroadcast: !!notification.isBroadcast,
      referenceId: notification.referenceId || notification.threadId || '',
      threadId: notification.threadId || notification.referenceId || '',
      quoteNumber: notification.quoteNumber || '',
      grandTotal: Number(notification.grandTotal) || 0,
      requestId: notification.requestId || notification.requestNumber || '',
      requestNumber: notification.requestNumber || notification.requestId || '',
      bookingNumber: notification.bookingNumber || '',
      projectName: notification.projectName || '',
      location: notification.location || '',
      city: cityName,
      cityId,
      unread: notification.unread !== false,
      createdAt,
    },
  });

  const item = serializeNotification(created);

  // Keep only the most recent 100 notifications (legacy behaviour)
  try {
    const overflow = await prisma.notification.findMany({
      orderBy: { createdAt: 'desc' },
      skip: 100,
      select: { id: true },
    });
    if (overflow.length > 0) {
      await prisma.notification.deleteMany({
        where: { id: { in: overflow.map((o) => o.id) } },
      });
    }
  } catch (_) {}

  if (io) {
    io.to('admin_room').emit('push_notification', item);
    if (item.type === 'QUOTATION') {
      io.to('admin_room').emit('new_quotation_alert', item);
    }
    if (item.userId) {
      io.to(`user_${item.userId}`).emit('push_notification', item);
    } else if (item.isBroadcast) {
      io.emit('push_notification', item);
    }
  }

  // Dispatch FCM push to mobile devices asynchronously
  sendPushNotificationToTokens(item).catch(e => console.error('FCM send error:', e));

  return item;
}

// GET /api/v1/notifications
router.get('/', authenticate, async (req, res) => {
  try {
    const isAdmin = req.user.role === 'ADMIN' || req.user.role === 'SUPER_ADMIN';
    const conditions = [];

    if (!isAdmin) {
      conditions.push({
        OR: [
          { userId: req.user.id },
          { userId: null },
          { isBroadcast: true },
        ],
      });
    }

    const city = req.query.city;
    if (city && String(city).trim() && String(city).trim().toLowerCase() !== 'all') {
      const resolved = await resolveCity(city);
      const cityName = resolved.name || String(city).trim();
      conditions.push({
        OR: [
          { city: { equals: cityName, mode: 'insensitive' } },
          { city: null },
        ],
      });
    }

    const where = conditions.length === 0 ? {} : (conditions.length === 1 ? conditions[0] : { AND: conditions });

    const rows = await prisma.notification.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: 100,
    });
    const filtered = rows.map(serializeNotification);
    const unreadCount = filtered.filter(n => n.unread).length;
    res.json({
      success: true,
      total: filtered.length,
      unreadCount,
      data: filtered
    });
  } catch (error) {
    console.error('Fetch notifications error:', error);
    res.status(500).json({ success: false, message: 'Failed to fetch notifications' });
  }
});

// POST /api/v1/notifications
router.post('/', authenticate, requireAdmin, async (req, res) => {
  try {
    const item = await addNotification({
      ...req.body,
      isBroadcast: req.body.isBroadcast !== false
    }, req.app.get('io'));
    res.status(201).json({
      success: true,
      message: 'Notification created successfully',
      data: item
    });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Failed to create notification' });
  }
});

// PATCH or POST /api/v1/notifications/:id/read - Mark as read
const markReadHandler = async (req, res) => {
  try {
    const { id } = req.params;
    const item = await prisma.notification.findUnique({ where: { id } });
    if (!item) {
      return res.status(404).json({ success: false, message: 'Notification not found' });
    }
    const isAdmin = req.user.role === 'ADMIN' || req.user.role === 'SUPER_ADMIN';
    if (item.userId && item.userId !== req.user.id && !isAdmin) {
      return res.status(403).json({ success: false, message: 'Forbidden: You cannot modify this notification' });
    }
    const updated = await prisma.notification.update({
      where: { id },
      data: { unread: false }
    });
    res.json({ success: true, message: 'Notification marked as read', data: serializeNotification(updated) });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Failed to update notification' });
  }
};
router.patch('/:id/read', authenticate, markReadHandler);
router.post('/:id/read', authenticate, markReadHandler);

// POST /api/v1/notifications/mark-all-read
router.post('/mark-all-read', authenticate, async (req, res) => {
  try {
    const isAdmin = req.user.role === 'ADMIN' || req.user.role === 'SUPER_ADMIN';
    const where = { unread: true };
    if (!isAdmin) {
      where.OR = [
        { userId: req.user.id },
        { userId: null },
        { isBroadcast: true },
      ];
    }
    await prisma.notification.updateMany({
      where,
      data: { unread: false }
    });
    res.json({ success: true, message: 'All notifications marked as read' });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Failed to mark all as read' });
  }
});

// DELETE /api/v1/notifications/:id
router.delete('/:id', authenticate, requireAdmin, async (req, res) => {
  try {
    const { id } = req.params;
    await prisma.notification.deleteMany({ where: { id } });
    res.json({ success: true, message: 'Notification deleted' });
  } catch (error) {
    res.status(500).json({ success: false, message: 'Failed to delete notification' });
  }
});

// POST /api/v1/notifications/fcm-token
router.post('/fcm-token', authenticate, async (req, res) => {
  try {
    const { token, platform } = req.body;
    if (!token || !String(token).trim()) {
      return res.status(400).json({ success: false, message: 'FCM token is required' });
    }
    const saved = await prisma.fcmToken.upsert({
      where: { token: String(token).trim() },
      update: {
        userId: req.user.id,
        platform: platform || 'android',
        updatedAt: new Date(),
      },
      create: {
        token: String(token).trim(),
        userId: req.user.id,
        platform: platform || 'android',
        updatedAt: new Date(),
      },
    });
    res.json({ success: true, message: 'FCM token registered successfully', data: serializeFcmToken(saved) });
  } catch (err) {
    res.status(500).json({ success: false, message: 'Failed to save FCM token' });
  }
});

// GET /api/v1/notifications/fcm-tokens
router.get('/fcm-tokens', authenticate, requireAdmin, async (req, res) => {
  try {
    const tokens = await readFcmTokens();
    res.json({ success: true, total: tokens.length, data: tokens });
  } catch (err) {
    res.status(500).json({ success: false, message: 'Failed to retrieve FCM tokens' });
  }
});

module.exports = router;
module.exports.addNotification = addNotification;
module.exports.readNotifications = readNotifications;
module.exports.readFcmTokens = readFcmTokens;
module.exports.sendPushNotificationToTokens = sendPushNotificationToTokens;
