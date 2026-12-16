/**
 * Status synchronization helper between DirectBookings and linked ServiceRequests.
 *
 * Direct bookings are a separate lifecycle from inspection requests. When a
 * booking reaches a terminal state (COMPLETED / CANCELLED), any ServiceRequest
 * explicitly linked to it (via matching request id or request number) should
 * mirror that terminal status. This module is intentionally defensive: if no
 * linked request exists, it is a no-op so booking updates never fail because of
 * sync issues.
 */

const BOOKING_TO_REQUEST_STATUS = {
  COMPLETED: 'COMPLETED',
  CANCELLED: 'CANCELLED',
};

/**
 * Mirrors a terminal DirectBooking status onto a linked ServiceRequest, if any.
 *
 * @param {object} prisma Prisma client instance
 * @param {object} booking Updated DirectBooking record
 * @param {{ actor?: string }} [options]
 * @returns {Promise<{ request: object | null }>}
 */
async function syncRequestStatusFromBooking(prisma, booking, options = {}) {
  if (!booking || !booking.id) return { request: null };

  const targetStatus = BOOKING_TO_REQUEST_STATUS[String(booking.status || '').toUpperCase()];
  if (!targetStatus) return { request: null };

  try {
    // A direct booking may have a ServiceRequest created for the same booking
    // id / booking number. Only sync when an exact linked request is found.
    const linkedRequest = await prisma.serviceRequest.findFirst({
      where: {
        OR: [
          { id: booking.id },
          { requestNumber: booking.bookingNumber },
        ],
      },
    });

    if (!linkedRequest) return { request: null };
    if (linkedRequest.status === targetStatus) return { request: linkedRequest };

    const updatedRequest = await prisma.serviceRequest.update({
      where: { id: linkedRequest.id },
      data: { status: targetStatus },
    });

    return { request: updatedRequest };
  } catch (err) {
    console.error('syncRequestStatusFromBooking warning:', err.message);
    return { request: null };
  }
}

/**
 * Broadcasts a status-sync event to admin and customer socket rooms.
 */
function emitStatusSync(io, payload = {}) {
  if (!io) return;
  try {
    const { request, booking, action } = payload;
    const eventPayload = {
      action: action || 'BOOKING_STATUS_SYNCED',
      request,
      booking,
      timestamp: new Date().toISOString(),
    };
    io.to('admin_room').emit('status_synced', eventPayload);
    const userId = request?.userId || booking?.userId;
    if (userId) {
      io.to(`user_${userId}`).emit('status_synced', eventPayload);
    }
  } catch (err) {
    console.error('emitStatusSync warning:', err.message);
  }
}

module.exports = {
  syncRequestStatusFromBooking,
  emitStatusSync,
};
