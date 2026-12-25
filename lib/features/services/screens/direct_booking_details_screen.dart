import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/chat_sheet.dart';
import '../models/direct_booking_model.dart';

class DirectBookingDetailsScreen extends StatelessWidget {
  final DirectBookingModel booking;
  final VoidCallback? onReschedule;
  final VoidCallback? onCancel;
  final VoidCallback? onRate;

  const DirectBookingDetailsScreen({
    super.key,
    required this.booking,
    this.onReschedule,
    this.onCancel,
    this.onRate,
  });

  String _formatDate(String dateStr) {
    if (dateStr.isEmpty) return 'Pending Date';
    try {
      final dt = DateTime.parse(dateStr);
      return DateFormat('EEE, dd MMM yyyy').format(dt);
    } catch (_) {
      return dateStr;
    }
  }

  List<Color> _heroGradient(String status, bool isEmergency) {
    switch (status.toUpperCase()) {
      case 'COMPLETED':
        return const [Color(0xFF15803D), Color(0xFF166534)];
      case 'CANCELLED':
        return const [Color(0xFF475569), Color(0xFF334155)];
      default:
        if (isEmergency) {
          return const [Color(0xFFE11D48), Color(0xFFBE123C)];
        }
        return const [Color(0xFF3B82F6), Color(0xFF007AFF)];
    }
  }

  String _statusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
        return 'Booking Confirmed';
      case 'ASSIGNED':
        return 'Specialist Assigned';
      case 'IN_PROGRESS':
        return 'Work In Progress';
      case 'COMPLETED':
        return 'Completed';
      case 'CANCELLED':
        return 'Cancelled & Refunded';
      default:
        return status;
    }
  }

  int _stepIndex(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
        return 0;
      case 'ASSIGNED':
        return 1;
      case 'IN_PROGRESS':
        return 2;
      case 'COMPLETED':
        return 3;
      default:
        return 0;
    }
  }

  Future<void> _makeCall(String phone) async {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) return;
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = booking.status.toUpperCase();
    final isCancelled = status == 'CANCELLED';
    final isCompleted = status == 'COMPLETED';
    final gradient = _heroGradient(status, booking.isEmergency);
    final activeStep = _stepIndex(status);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: CustomScrollView(
        slivers: [
          // Branded Hero App Bar
          SliverToBoxAdapter(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: gradient,
                ),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: Colors.white,
                              size: 19,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          Expanded(
                            child: Text(
                              'Booking #${booking.bookingNumber}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (booking.isEmergency)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.bolt_rounded,
                                    size: 12,
                                    color: Color(0xFFE11D48),
                                  ),
                                  SizedBox(width: 2),
                                  Text(
                                    'EMERGENCY',
                                    style: TextStyle(
                                      color: Color(0xFFE11D48),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.20),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.30),
                                ),
                              ),
                              child: Text(
                                _statusLabel(booking.status),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              booking.subServiceName.isNotEmpty
                                  ? booking.subServiceName
                                  : booking.serviceName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            if (booking.serviceName.isNotEmpty &&
                                booking.subServiceName.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                booking.serviceName,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // 1. Live Progress Stepper (for active/completed bookings)
                if (!isCancelled) ...[
                  _buildProgressCard(activeStep),
                  const SizedBox(height: 14),
                ],

                // 1b. Completion OTP Card (shown only while work is IN_PROGRESS)
                if (booking.status == 'IN_PROGRESS' &&
                    (booking.completionOtp ?? '').trim().isNotEmpty) ...[
                  _buildCompletionOtpCard(booking.completionOtp!.trim()),
                  const SizedBox(height: 14),
                ],

                // 2. Assigned Specialist or Assigning Banner
                if (booking.isAssigned)
                  _buildSpecialistCard(context)
                else if (!isCancelled && !isCompleted)
                  _buildAssigningCard(),
                if (booking.isAssigned || (!isCancelled && !isCompleted))
                  const SizedBox(height: 14),

                // 3. Schedule & Service Location
                _buildSectionCard(
                  title: 'Visit Schedule & Address',
                  icon: Icons.event_available_rounded,
                  child: Column(
                    children: [
                      _infoRow(
                        Icons.calendar_today_rounded,
                        'Visit Date',
                        _formatDate(booking.scheduledDate),
                      ),
                      const Divider(height: 18, color: Color(0xFFF1F5F9)),
                      _infoRow(
                        Icons.access_time_rounded,
                        'Time Slot',
                        booking.scheduledSlot,
                      ),
                      const Divider(height: 18, color: Color(0xFFF1F5F9)),
                      _infoRow(
                        Icons.person_outline_rounded,
                        'Customer',
                        '${booking.customerName} (${booking.customerPhone})',
                      ),
                      const Divider(height: 18, color: Color(0xFFF1F5F9)),
                      _infoRow(
                        Icons.location_on_outlined,
                        'Service Address',
                        [
                          booking.customerAddress,
                          if ((booking.landmark ?? '').isNotEmpty)
                            'Near ${booking.landmark}',
                          '${booking.city}${booking.pincode != null && booking.pincode!.isNotEmpty ? " - ${booking.pincode}" : ""}',
                        ].where((s) => s.trim().isNotEmpty).join(', '),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 4. Payment & Billing Breakdown
                _buildSectionCard(
                  title: 'Payment Summary',
                  icon: Icons.receipt_long_rounded,
                  child: Column(
                    children: [
                      _amountRow(
                        'Visiting Charge',
                        '₹${booking.visitingCharge.toStringAsFixed(0)}',
                      ),
                      if (booking.additionalWorkAmount > 0) ...[
                        const SizedBox(height: 8),
                        _amountRow(
                          'Additional Work',
                          '₹${booking.additionalWorkAmount.toStringAsFixed(0)}',
                        ),
                      ],
                      const Divider(height: 18, color: Color(0xFFF1F5F9)),
                      _amountRow(
                        'Online Paid (${booking.paymentMethod})',
                        '₹${booking.onlinePaidAmount.toStringAsFixed(0)}',
                        isBold: true,
                        valueColor: const Color(0xFF15803D),
                      ),
                      if (booking.totalAmount > 0) ...[
                        const SizedBox(height: 8),
                        _amountRow(
                          'Total Amount',
                          '₹${booking.totalAmount.toStringAsFixed(0)}',
                          isBold: true,
                        ),
                      ],
                      if (isCancelled) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFFFECACA),
                            ),
                          ),
                          child: Text(
                            'Refund Status: ${booking.refundStatus} (₹${booking.refundAmount.toStringAsFixed(0)})'
                            '${(booking.cancelReason ?? '').isNotEmpty ? "\nReason: ${booking.cancelReason}" : ""}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFB91C1C),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                if ((booking.notes ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _buildSectionCard(
                    title: 'Notes & Instructions',
                    icon: Icons.notes_rounded,
                    child: Text(
                      booking.notes!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF334155),
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      ChatSheet.show(
                        context,
                        title: 'Booking #${booking.bookingNumber}',
                        subtitle: booking.subServiceName,
                        contextType: 'BOOKING',
                      );
                    },
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 17,
                    ),
                    label: const Text('Support'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0F172A),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                if (!isCancelled && !isCompleted) ...[
                  if (onCancel != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          onCancel!();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFE11D48),
                          side: const BorderSide(color: Color(0xFFFECDD3)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                  if (onReschedule != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          onReschedule!();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF007AFF),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Reschedule',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ] else if (isCompleted && onRate != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onRate!();
                      },
                      icon: const Icon(Icons.star_rounded, size: 18),
                      label: Text(
                        booking.customerRating != null
                            ? 'Edit Rating (${booking.customerRating!.toStringAsFixed(1)} ★)'
                            : 'Rate Service',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressCard(int activeStep) {
    const steps = ['Confirmed', 'Assigned', 'In Progress', 'Completed'];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Live Booking Status',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(steps.length, (idx) {
              final done = idx <= activeStep;
              final isLast = idx == steps.length - 1;
              return Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 2.5,
                            color: idx == 0
                                ? Colors.transparent
                                : (done
                                    ? const Color(0xFF007AFF)
                                    : const Color(0xFFE2E8F0)),
                          ),
                        ),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: done
                                ? const Color(0xFF007AFF)
                                : const Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: done
                                  ? const Color(0xFF007AFF)
                                  : const Color(0xFFCBD5E1),
                            ),
                          ),
                          child: Icon(
                            done ? Icons.check_rounded : Icons.circle,
                            size: done ? 13 : 6,
                            color:
                                done ? Colors.white : const Color(0xFF94A3B8),
                          ),
                        ),
                        Expanded(
                          child: Container(
                            height: 2.5,
                            color: isLast
                                ? Colors.transparent
                                : (idx < activeStep
                                    ? const Color(0xFF007AFF)
                                    : const Color(0xFFE2E8F0)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      steps[idx],
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                        color: done
                            ? const Color(0xFF0F172A)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecialistCard(BuildContext context) {
    final role = (booking.technicianRole ?? '').isNotEmpty
        ? booking.technicianRole!
        : 'Assigned Service Specialist';
    final phone = booking.technicianPhone ?? '';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6E6FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFEBF4FF),
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x140F172A),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: (booking.technicianPhoto ?? '').trim().isNotEmpty
                    ? Image.network(
                        booking.technicianPhoto!.trim(),
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, _, _) => Image.asset(
                          'assets/images/worker_card.jpg',
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                        ),
                      )
                    : Image.asset(
                        'assets/images/worker_card.jpg',
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.technicianName!,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      role,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    if (booking.technicianRating > 0)
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: Color(0xFFEAB308),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${booking.technicianRating.toStringAsFixed(1)} Certified Specialist',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (phone.isNotEmpty)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _makeCall(phone),
                    icon: const Icon(Icons.phone_in_talk_rounded, size: 15),
                    label: const Text('Call Specialist'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF007AFF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              if (phone.isNotEmpty) const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    ChatSheet.show(
                      context,
                      title: 'Specialist: ${booking.technicianName}',
                      subtitle: '$role • #${booking.bookingNumber}',
                      contextType: 'BOOKING',
                    );
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
                  label: const Text('Direct Chat'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF007AFF),
                    side: const BorderSide(color: Color(0xFFBFDBFE)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompletionOtpCard(String otp) {
    final digits = otp.split('');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.verified_user_rounded,
                  color: Color(0xFF1D4ED8), size: 20),
              SizedBox(width: 8),
              Text(
                'Completion OTP',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E3A8A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Share this OTP with the specialist only after your work is completely done.',
            style: TextStyle(
              fontSize: 12.5,
              color: Color(0xFF1E40AF),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: digits
                .map(
                  (d) => Container(
                    width: 48,
                    height: 52,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF93C5FD),
                        width: 1.4,
                      ),
                    ),
                    child: Text(
                      d,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAssigningCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.engineering_outlined,
              color: Color(0xFF007AFF),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Assigning Nearest Specialist',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'A verified technician will be assigned shortly.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: const Color(0xFF007AFF)),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF64748B)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value.isNotEmpty ? value : 'Not provided',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _amountRow(
    String label,
    String value, {
    bool isBold = false,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            color: const Color(0xFF475569),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14.5 : 13,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? const Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}
