const express = require('express');
const router = express.Router();
const rateLimit = require('express-rate-limit');
const prisma = require('../prisma');
const { resolveCity } = require('../utils/city');
const {
  createConversation,
  sendMessage,
  getConversationMessages,
  getCustomerConversations,
  customerHandoff,
  resetToAi
} = require('../controllers/chat.controller');
const { authenticate, optionalAuth } = require('../middleware/auth');

// Brute-force / spam protection for chat messages (60 messages per minute per IP)
const chatMessageLimiter = rateLimit({
  windowMs: 60 * 1000,
  max: 60,
  message: { success: false, message: 'Too many chat messages. Please wait a moment before sending more.' },
  standardHeaders: true,
  legacyHeaders: false
});

// Database-backed AI Chatbot & Customer Support Routes
router.post('/conversations', authenticate, createConversation);
router.get('/conversations', authenticate, getCustomerConversations);
router.get('/conversations/:id/messages', authenticate, getConversationMessages);
router.post('/message', authenticate, chatMessageLimiter, sendMessage);
router.post('/conversations/:id/handoff', authenticate, customerHandoff);
router.post('/conversations/:id/reset-ai', authenticate, resetToAi);

function toIso(value) {
  if (!value) return new Date(0).toISOString();
  return value instanceof Date ? value.toISOString() : String(value);
}

function serializeThread(thread) {
  return {
    id: thread.id,
    customerId: thread.customerId || null,
    customerName: thread.customerName || 'Client',
    customerPhone: thread.customerPhone || '',
    contextType: thread.contextType || 'GENERAL',
    contextTag: thread.contextTag || '',
    quoteNumber: thread.quoteNumber || '',
    requestNumber: thread.requestNumber || '',
    bookingNumber: thread.bookingNumber || '',
    vendorId: thread.vendorId || null,
    city: thread.city || null,
    cityId: thread.cityId || null,
    lastMessage: thread.lastMessage || '',
    lastMessageTime: toIso(thread.lastMessageTime),
    unreadCountAdmin: thread.unreadCountAdmin || 0,
    unreadCountCustomer: thread.unreadCountCustomer || 0,
    createdAt: toIso(thread.createdAt),
    updatedAt: toIso(thread.updatedAt),
  };
}

function serializeMessage(message) {
  return {
    id: message.id,
    threadId: message.threadId,
    sender: message.sender,
    senderName: message.senderName || '',
    text: message.text,
    createdAt: toIso(message.createdAt),
    isRead: !!message.isRead,
  };
}

// Validate and sanitize thread ID to prevent injection / path traversal
function sanitizeThreadId(rawId) {
  if (!rawId || typeof rawId !== 'string') return null;
  const clean = rawId.trim();
  if (clean.length > 64 || !/^[a-zA-Z0-9_\-:]+$/.test(clean)) {
    return null;
  }
  return clean;
}

// Generate or resolve thread ID based on context
function resolveThreadId(body) {
  if (body.threadId && body.threadId.trim().length > 0) {
    const sanitized = sanitizeThreadId(body.threadId);
    if (sanitized) return sanitized;
  }
  if (body.quoteNumber && body.quoteNumber.trim().length > 0) {
    return `thread_quote_${body.quoteNumber.trim().replace(/[^a-zA-Z0-9_-]/g, '_')}`;
  }
  if (body.requestNumber && body.requestNumber.trim().length > 0) {
    return `thread_req_${body.requestNumber.trim().replace(/[^a-zA-Z0-9_-]/g, '_')}`;
  }
  if (body.contextTag && body.contextTag.trim().length > 0) {
    return `thread_ctx_${body.contextTag.trim().toLowerCase().replace(/[^a-zA-Z0-9_-]/g, '_')}`;
  }
  return 'thread_general';
}

async function resolveOptionalCity(rawCity) {
  if (!rawCity || !String(rawCity).trim()) return null;
  const trimmed = String(rawCity).trim();
  if (trimmed.toLowerCase() === 'all') return null;
  const resolved = await resolveCity(trimmed);
  return {
    name: resolved.name || trimmed,
    id: resolved.id || null,
  };
}

// GET /api/v1/chat/threads - List chat conversations (Authenticated & Role-Scoped)
router.get('/threads', optionalAuth, async (req, res) => {
  try {
    const userRole = req.user?.role?.toUpperCase();
    const isAdmin = !req.user || userRole === 'ADMIN' || userRole === 'SUPER_ADMIN';
    const isVendor = userRole === 'VENDOR' || Boolean(req.query.vendorId);
    const userId = req.user?.id;
    const vendorId = req.query.vendorId || req.user?.vendorId || userId;

    const cityResolved = await resolveOptionalCity(req.query.city);
    const where = {};
    if (cityResolved) {
      where.OR = [
        { city: { equals: cityResolved.name, mode: 'insensitive' } },
        { city: null },
        { city: '' },
      ];
    }

    let dbThreads = [];
    try {
      const rows = await prisma.chatThread.findMany({
        where,
        orderBy: { lastMessageTime: 'desc' },
        take: 200,
      });
      dbThreads = rows.map(serializeThread);
    } catch (dbErr) {
      console.warn('Could not fetch chat threads:', dbErr.message);
    }

    // Bridge DB SupportConversations (scoped by ownership unless admin)
    let supportThreads = [];
    try {
      const whereCondition = isAdmin ? {} : (userId ? { customerId: userId } : { id: 'none' });
      const dbConversations = await prisma.supportConversation.findMany({
        where: whereCondition,
        include: {
          customer: {
            select: { id: true, name: true, phoneNumber: true, email: true }
          },
          messages: {
            orderBy: { createdAt: 'desc' },
            take: 1
          }
        },
        orderBy: { updatedAt: 'desc' },
        take: 50
      });

      supportThreads = dbConversations.map(conv => {
        const lastMsg = conv.messages[0];
        const isWaiting = conv.status === 'WAITING_FOR_AGENT';
        const isHuman = conv.status === 'HUMAN_ACTIVE';
        return {
          id: conv.id,
          customerName: conv.customer?.name || (conv.customerId ? `User (${conv.customerId.slice(0, 8)})` : 'Customer'),
          customerPhone: conv.customer?.phoneNumber || '',
          contextType: isWaiting ? 'SUPPORT_QUEUE' : (isHuman ? 'HUMAN_ACTIVE' : 'AI_ACTIVE'),
          contextTag: conv.subject || 'Live Support Chat',
          status: conv.status,
          quoteNumber: '',
          requestNumber: '',
          lastMessage: lastMsg ? lastMsg.content : (isWaiting ? '⚠️ Transferred to human support desk' : 'Chat started'),
          lastMessageTime: (lastMsg?.createdAt || conv.updatedAt || conv.createdAt).toISOString(),
          unreadCountAdmin: isWaiting ? 1 : 0,
          unreadCountCustomer: 0,
          createdAt: conv.createdAt.toISOString(),
          isDbConversation: true
        };
      });
    } catch (dbErr) {
      console.warn('Could not fetch DB support conversations for threads:', dbErr.message);
    }

    // Merge: DB support conversations first, then DB chat threads
    let threads = [...supportThreads, ...dbThreads];

    // Filter legacy/vendor chat threads if user is not admin
    if (!isAdmin) {
      if (isVendor) {
        threads = threads.filter(t =>
          t.vendorId === vendorId ||
          t.id === `thread_vendor_${vendorId}` ||
          (t.contextType === 'VENDOR' && t.vendorId === vendorId)
        );
      } else if (userId) {
        threads = threads.filter(
          t => t.isDbConversation ||
            t.customerId === userId ||
            (t.customerPhone && req.user?.phoneNumber && t.customerPhone === req.user.phoneNumber)
        );
      }
    }

    // Sort threads by last message time descending
    threads.sort((a, b) => {
      return new Date(b.lastMessageTime || b.createdAt) - new Date(a.lastMessageTime || a.createdAt);
    });

    res.json({ success: true, data: threads, total: threads.length });
  } catch (error) {
    console.error('Fetch chat threads error:', error);
    res.status(500).json({ success: false, message: 'Failed to fetch chat threads' });
  }
});

// GET /api/v1/chat/threads/:threadId/messages - Get messages for a thread
router.get('/threads/:threadId/messages', optionalAuth, async (req, res) => {
  try {
    const threadId = sanitizeThreadId(req.params.threadId);
    if (!threadId) {
      return res.status(400).json({ success: false, message: 'Invalid thread ID format' });
    }

    const userRole = req.user?.role?.toUpperCase();
    const isAdmin = !req.user || userRole === 'ADMIN' || userRole === 'SUPER_ADMIN';
    const userId = req.user?.id;
    let threadMessages = [];

    // Check if threadId matches a DB SupportConversation
    try {
      const dbConv = await prisma.supportConversation.findUnique({
        where: { id: threadId },
        include: {
          messages: {
            orderBy: { createdAt: 'asc' }
          }
        }
      });

      if (dbConv) {
        // Enforce ownership: non-admin can only access own conversation
        if (!isAdmin && dbConv.customerId && dbConv.customerId !== userId) {
          return res.status(403).json({ success: false, message: 'Access denied to this conversation' });
        }

        if (dbConv.messages && dbConv.messages.length > 0) {
          threadMessages = dbConv.messages.map(m => ({
            id: m.id,
            threadId: threadId,
            sender: m.senderType === 'CUSTOMER' ? 'customer' : (m.senderType === 'AGENT' ? 'admin' : (m.senderType === 'AI' ? 'ai' : 'system')),
            senderName: m.senderType === 'CUSTOMER' ? 'Customer' : (m.senderType === 'AGENT' ? 'Admin Desk' : (m.senderType === 'AI' ? 'Hipro AI' : 'System')),
            text: m.content,
            createdAt: m.createdAt.toISOString(),
            isRead: true
          }));
        }
      }
    } catch (dbErr) {
      // not a uuid or DB conversation
    }

    if (threadMessages.length === 0) {
      const thread = await prisma.chatThread.findUnique({ where: { id: threadId } });
      if (!thread) {
        return res.status(404).json({ success: false, message: 'Chat thread not found' });
      }
      if (!isAdmin && thread.customerId && thread.customerId !== userId) {
        return res.status(403).json({ success: false, message: 'Access denied to this thread' });
      }
      const messages = await prisma.chatMessage.findMany({
        where: { threadId },
        orderBy: { createdAt: 'asc' },
      });
      threadMessages = messages.map(serializeMessage);
    }

    res.json({
      success: true,
      threadId,
      data: threadMessages,
      total: threadMessages.length
    });
  } catch (error) {
    console.error('Fetch chat messages error:', error);
    res.status(500).json({ success: false, message: 'Failed to fetch messages' });
  }
});

// POST /api/v1/chat/messages - Send a message (Protected & Role-Aware)
router.post('/messages', optionalAuth, chatMessageLimiter, async (req, res) => {
  try {
    const {
      sender, // 'admin', 'vendor', or 'customer'
      senderName,
      text,
      contextType,
      contextTag,
      quoteNumber,
      requestNumber,
      bookingNumber,
      customerName,
      customerPhone,
      vendorId,
      threadId: rawThreadId
    } = req.body;

    if (!text || text.trim().length === 0) {
      return res.status(400).json({ success: false, message: 'Message text is required' });
    }

    const userRole = req.user?.role?.toUpperCase();
    const isAdmin = sender === 'admin' || userRole === 'ADMIN' || userRole === 'SUPER_ADMIN';
    const isVendor = sender === 'vendor' || userRole === 'VENDOR';

    const effectiveSender = isAdmin ? 'admin' : (isVendor ? 'vendor' : (sender || 'customer'));
    const effectiveSenderType = isAdmin ? 'AGENT' : (isVendor ? 'VENDOR' : 'CUSTOMER');

    const threadId = rawThreadId ? sanitizeThreadId(rawThreadId) : resolveThreadId(req.body);
    if (!threadId) {
      return res.status(400).json({ success: false, message: 'Invalid thread ID format' });
    }

    // 1. Check if threadId matches a database SupportConversation
    try {
      const dbConv = await prisma.supportConversation.findUnique({
        where: { id: threadId }
      });

      if (dbConv) {
        if (!isAdmin && req.user && dbConv.customerId !== req.user.id) {
          return res.status(403).json({
            success: false,
            message: 'Forbidden: You cannot access or write to another user\'s support conversation'
          });
        }

        const savedDbMessage = await prisma.supportMessage.create({
          data: {
            conversationId: threadId,
            senderType: effectiveSenderType,
            content: text.trim()
          }
        });

        if (isAdmin) {
          await prisma.supportConversation.update({
            where: { id: threadId },
            data: { status: 'HUMAN_ACTIVE' }
          });
        }

        const io = req.app.get('io');
        if (io) {
          io.to(`conversation:${threadId}`).emit('chat:new_message', savedDbMessage);
          io.to(`thread_${threadId}`).emit('new_message', {
            id: savedDbMessage.id,
            threadId,
            sender: effectiveSender,
            senderName: senderName || (isAdmin ? 'Admin Desk' : 'User'),
            text: text.trim(),
            createdAt: savedDbMessage.createdAt.toISOString(),
            isRead: true
          });
          io.emit('new_message', {
            id: savedDbMessage.id,
            threadId,
            sender: effectiveSender,
            senderName: senderName || (isAdmin ? 'Admin Desk' : 'User'),
            text: text.trim(),
            createdAt: savedDbMessage.createdAt.toISOString(),
            isRead: true
          });
          io.emit('thread_updated', {
            id: threadId,
            lastMessage: text.trim(),
            lastMessageTime: savedDbMessage.createdAt.toISOString()
          });
        }

        return res.json({
          success: true,
          data: {
            id: savedDbMessage.id,
            threadId,
            sender: effectiveSender,
            senderName: senderName || (isAdmin ? 'Admin Desk' : 'User'),
            text: text.trim(),
            createdAt: savedDbMessage.createdAt.toISOString(),
            isRead: true
          }
        });
      }
    } catch (dbErr) {
      // not a uuid, continue to ChatThread table
    }

    const now = new Date();
    const cleanText = text.trim();
    const rawCity = req.body.city || req.body.locationCity || req.body.cityName;
    const cityResolved = await resolveOptionalCity(rawCity);

    let thread = await prisma.chatThread.findUnique({ where: { id: threadId } });
    if (!thread) {
      let derivedTag = contextTag || 'Technical Consultation';
      if (quoteNumber) derivedTag = `Quotation #${quoteNumber}`;
      else if (requestNumber) derivedTag = `Request #${requestNumber}`;
      else if (effectiveSender === 'vendor' || contextType === 'VENDOR') {
        derivedTag = `${customerName || 'Vendor'} (Partner Desk)`;
      }

      thread = await prisma.chatThread.create({
        data: {
          id: threadId,
          customerId: req.user?.id || null,
          customerName: customerName || (effectiveSender === 'vendor' ? (senderName || 'Vendor Partner') : 'Client'),
          customerPhone: customerPhone || '',
          contextType: contextType || (effectiveSender === 'vendor' ? 'VENDOR' : (quoteNumber ? 'QUOTATION' : (requestNumber ? 'REQUEST' : 'GENERAL'))),
          contextTag: derivedTag,
          quoteNumber: quoteNumber || '',
          requestNumber: requestNumber || '',
          bookingNumber: bookingNumber || '',
          vendorId: vendorId || (threadId.startsWith('thread_vendor_') ? threadId.replace('thread_vendor_', '') : null),
          city: cityResolved?.name || null,
          cityId: cityResolved?.id || null,
          lastMessage: cleanText,
          lastMessageTime: now,
          unreadCountAdmin: effectiveSender !== 'admin' ? 1 : 0,
          unreadCountCustomer: effectiveSender === 'admin' ? 1 : 0,
        },
      });
    } else {
      const updateData = {
        lastMessage: cleanText,
        lastMessageTime: now,
      };
      if (effectiveSender === 'admin') {
        updateData.unreadCountCustomer = (thread.unreadCountCustomer || 0) + 1;
        updateData.unreadCountAdmin = 0;
      } else {
        updateData.unreadCountAdmin = (thread.unreadCountAdmin || 0) + 1;
      }
      if (customerName && (!thread.customerName || thread.customerName === 'Client')) {
        updateData.customerName = customerName;
      }
      if (vendorId) updateData.vendorId = vendorId;
      if (contextType) updateData.contextType = contextType;
      if (cityResolved) {
        updateData.city = cityResolved.name;
        updateData.cityId = cityResolved.id;
      }
      if (req.user?.id && !thread.customerId) {
        updateData.customerId = req.user.id;
      }

      thread = await prisma.chatThread.update({
        where: { id: threadId },
        data: updateData,
      });
    }

    const newRow = await prisma.chatMessage.create({
      data: {
        id: `msg_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
        threadId,
        sender: effectiveSender,
        senderName: senderName || (effectiveSender === 'admin' ? 'Admin Desk' : (effectiveSender === 'vendor' ? 'Vendor Desk' : 'Client')),
        text: cleanText,
        createdAt: now,
        isRead: false,
      },
    });

    const newMessage = serializeMessage(newRow);
    const serializedThread = serializeThread(thread);

    // Real-Time Socket.io Broadcast
    const io = req.app.get('io');
    if (io) {
      // Broadcast to thread room
      io.to(`thread_${threadId}`).emit('new_message', newMessage);
      // Also broadcast to admin room and global
      io.to('admin').emit('new_message', newMessage);
      io.emit('new_message', newMessage);
      io.emit('thread_updated', { thread: serializedThread, message: newMessage });
    }

    // If Admin replied, generate notification for customer app
    if (effectiveSender === 'admin') {
      try {
        const { addNotification } = require('./notifications');
        const snippet = cleanText.length > 100 ? cleanText.substring(0, 97) + '...' : cleanText;
        await addNotification({
          title: `💬 New Message from ${senderName || 'Support Team'}`,
          description: snippet,
          type: 'CHAT',
          referenceId: threadId,
          meta: { threadId },
          city: serializedThread.city || undefined,
        });
      } catch (errNotif) {
        console.error('Failed to dispatch notification for chat message:', errNotif);
      }
    }

    res.json({
      success: true,
      data: newMessage
    });
  } catch (error) {
    console.error('Send chat message error:', error);
    res.status(500).json({ success: false, message: 'Failed to send message' });
  }
});

// PATCH /api/v1/chat/threads/:threadId/read - Mark messages as read
router.patch('/threads/:threadId/read', async (req, res) => {
  try {
    const threadId = sanitizeThreadId(req.params.threadId);
    if (!threadId) {
      return res.status(400).json({ success: false, message: 'Invalid thread ID format' });
    }
    const { reader } = req.body; // 'admin' or 'customer'
    const isAdminReader = reader === 'admin';

    const thread = await prisma.chatThread.findUnique({ where: { id: threadId } });
    const ops = [];
    if (thread) {
      ops.push(
        prisma.chatThread.update({
          where: { id: threadId },
          data: isAdminReader ? { unreadCountAdmin: 0 } : { unreadCountCustomer: 0 },
        })
      );
    }
    ops.push(
      prisma.chatMessage.updateMany({
        where: {
          threadId,
          ...(isAdminReader
            ? { sender: { in: ['customer', 'vendor'] } }
            : { sender: 'admin' }),
        },
        data: { isRead: true },
      })
    );
    await prisma.$transaction(ops);

    const io = req.app.get('io');
    if (io) {
      io.to(`thread_${threadId}`).emit('messages_read', { threadId, reader });
      io.to('admin').emit('messages_read', { threadId, reader });
    }

    res.json({ success: true, message: 'Messages marked as read' });
  } catch (error) {
    console.error('Mark chat read error:', error);
    res.status(500).json({ success: false, message: 'Failed to mark messages as read' });
  }
});

module.exports = router;
