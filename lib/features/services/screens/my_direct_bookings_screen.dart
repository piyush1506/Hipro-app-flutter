import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/user_session.dart';
import '../../../core/widgets/chat_sheet.dart';
import '../../../core/widgets/review_modal_sheet.dart';
import '../../../main.dart';
import '../../home/data/service_api_service.dart';
import '../models/direct_booking_model.dart';
import '../models/service_model.dart';
import '../widgets/service_subservices_sheet.dart';
import 'direct_booking_details_screen.dart';

class MyDirectBookingsScreen extends StatefulWidget {
  final bool isEmbedded;
  const MyDirectBookingsScreen({super.key, this.isEmbedded = false});

  @override
  State<MyDirectBookingsScreen> createState() => _MyDirectBookingsScreenState();
}

class _MyDirectBookingsScreenState extends State<MyDirectBookingsScreen> {
  String _selectedFilter = 'ALL';

  final List<String> _filters = [
    'ALL',
    'EMERGENCY',
    'CONFIRMED',
    'ASSIGNED',
    'IN_PROGRESS',
    'COMPLETED',
    'CANCELLED'
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      appState.fetchDirectBookings();
    });
  }

  void _openRatingSheet(DirectBookingModel booking) {
    ReviewModalSheet.show(
      context,
      itemName: booking.subServiceName.isNotEmpty
          ? booking.subServiceName
          : booking.serviceName,
      hintText:
          'Share your experience regarding service quality, behavior and timeliness...',
      onSubmit: ({
        required String reviewerName,
        required int rating,
        required String comment,
      }) async {
        final success = await appState.rateDirectBooking(
          bookingId: booking.id,
          rating: rating.toDouble(),
          review: comment,
        );
        return success;
      },
      onSuccess: () {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Thank you! Your rating and feedback have been stored for the contractor.'),
            backgroundColor: Color(0xFF047857),
          ),
        );
      },
    );
  }

  String _formatDate(String dateStr) {
    if (dateStr.isEmpty) return 'Pending Date';
    try {
      final dt = DateTime.parse(dateStr);
      return DateFormat('EEE, dd MMM yyyy').format(dt);
    } catch (_) {
      return dateStr;
    }
  }

  Color _getStatusBg(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
        return const Color(0xFFEFF6FF);
      case 'ASSIGNED':
        return const Color(0xFFF0FDF4);
      case 'IN_PROGRESS':
        return const Color(0xFFFAF5FF);
      case 'COMPLETED':
        return const Color(0xFFECFDF5);
      case 'CANCELLED':
        return const Color(0xFFFEF2F2);
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  Color _getStatusFg(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
        return const Color(0xFF2563EB);
      case 'ASSIGNED':
        return const Color(0xFF16A34A);
      case 'IN_PROGRESS':
        return const Color(0xFF9333EA);
      case 'COMPLETED':
        return const Color(0xFF059669);
      case 'CANCELLED':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF475569);
    }
  }

  String _getStatusLabel(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
        return 'Confirmed';
      case 'ASSIGNED':
        return 'Technician Assigned';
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

  Future<void> _makeCall(String phone) async {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _promptCancel(DirectBookingModel booking) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 24),
                  SizedBox(width: 8),
                  Text(
                    'Cancel Booking',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Are you sure you want to cancel booking #${booking.bookingNumber}? If online payment of ₹${booking.onlinePaidAmount.toStringAsFixed(0)} was made, a refund will be initiated to your source payment method.',
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF64748B),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: controller,
                maxLines: 2,
                validator: (val) =>
                    (val == null || val.trim().isEmpty) ? 'Please enter a cancellation reason' : null,
                decoration: InputDecoration(
                  labelText: 'Reason for Cancellation',
                  hintText: 'e.g. Plans changed, issue resolved, etc.',
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Keep Booking'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        if (formKey.currentState?.validate() == true) {
                          Navigator.pop(ctx, true);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Confirm Cancel'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final success = await appState.cancelDirectBooking(
          bookingId: booking.id,
          reason: controller.text.trim(),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(success ? 'Booking cancelled successfully.' : 'Could not cancel booking.'),
              backgroundColor: success ? const Color(0xFF10B981) : const Color(0xFFEF4444),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cancellation error: $e'),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        }
      }
    }
  }

  Future<void> _promptReschedule(DirectBookingModel booking) async {
    DateTime pickedDate = DateTime.now().add(const Duration(days: 1));
    String pickedSlot = '09:00 AM - 12:00 PM (Morning)';

    final slots = [
      '09:00 AM - 12:00 PM (Morning)',
      '12:00 PM - 03:00 PM (Afternoon)',
      '03:00 PM - 06:00 PM (Evening)',
      '06:00 PM - 08:00 PM (Late Evening)',
    ];

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: const EdgeInsets.all(22),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Reschedule #${booking.bookingNumber}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Select a new convenient date and time slot for technician visit.',
                style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                leading: const Icon(Icons.calendar_today_rounded, color: Color(0xFF1864E8)),
                title: Text(
                  DateFormat('EEE, dd MMMM yyyy').format(pickedDate),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: const Text('Tap to change visit date', style: TextStyle(fontSize: 11.5)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  final newDate = await showDatePicker(
                    context: context,
                    initialDate: pickedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 30)),
                  );
                  if (newDate != null) {
                    setModalState(() => pickedDate = newDate);
                  }
                },
              ),
              const SizedBox(height: 14),
              const Text(
                'Available Slots',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF334155)),
              ),
              ...slots.map((slot) {
                final isSelected = pickedSlot == slot;
                return InkWell(
                  onTap: () => setModalState(() => pickedSlot = slot),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    child: Row(
                      children: [
                        Icon(
                          isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                          color: isSelected ? const Color(0xFF1864E8) : const Color(0xFF94A3B8),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            slot,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              color: isSelected ? const Color(0xFF0F172A) : const Color(0xFF334155),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1864E8),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Save New Schedule', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final dateStr = DateFormat('yyyy-MM-dd').format(pickedDate);
        final success = await appState.rescheduleDirectBooking(
          bookingId: booking.id,
          scheduledDate: dateStr,
          scheduledSlot: pickedSlot,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(success ? 'Rescheduled to $dateStr ($pickedSlot)' : 'Could not reschedule.'),
              backgroundColor: success ? const Color(0xFF10B981) : const Color(0xFFEF4444),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Reschedule error: $e'),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        }
      }
    }
  }

  
  Widget _buildAssignedPersonCard(DirectBookingModel booking) {
    final role = (booking.technicianRole != null && booking.technicianRole!.isNotEmpty)
        ? booking.technicianRole!
        : 'Assigned Service Specialist';
    final phone = booking.technicianPhone ?? '';

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.verified_rounded, size: 14, color: Color(0xFF1864E8)),
                  SizedBox(width: 5),
                  Text(
                    'ASSIGNED FIELD SPECIALIST',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E293B),
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFF1864E8),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Ready for Visit',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Specialist Details Row
          Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: const Color(0xFF1864E8),
                    backgroundImage: (booking.technicianPhoto != null &&
                            booking.technicianPhoto!.isNotEmpty)
                        ? NetworkImage(booking.technicianPhoto!)
                        : null,
                    child: (booking.technicianPhoto == null ||
                            booking.technicianPhoto!.isEmpty)
                        ? const Icon(Icons.engineering_rounded,
                            size: 20, color: Colors.white)
                        : null,
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.technicianName!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      role,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            size: 13, color: Color(0xFFEAB308)),
                        const SizedBox(width: 3),
                        Text(
                          '${booking.technicianRating.toStringAsFixed(1)} (Certified Specialist)',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Two Compact Quick Action Buttons: Call & Chat (Reduced Size)
          Row(
            children: [
              if (phone.isNotEmpty)
                Expanded(
                  child: SizedBox(
                    height: 32,
                    child: ElevatedButton.icon(
                      onPressed: () => _makeCall(phone),
                      icon: const Icon(Icons.phone_in_talk_rounded, size: 13),
                      label: const Text('Call Specialist'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1864E8),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              if (phone.isNotEmpty) const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      ChatSheet.show(
                        context,
                        title: 'Specialist: ${booking.technicianName}',
                        subtitle: '$role • #${booking.bookingNumber}',
                        contextType: 'BOOKING',
                      );
                    },
                    icon: const Icon(Icons.chat_bubble_outline_rounded,
                        size: 13, color: Color(0xFF1864E8)),
                    label: const Text('Direct Chat'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1864E8),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFFBFDBFE)),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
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

  Widget _buildUnassignedPersonBanner(DirectBookingModel booking) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.engineering_outlined,
              size: 18,
              color: Color(0xFF2563EB),
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'We will assign a specialist in some time',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(7),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.hourglass_top_rounded,
                    size: 11, color: Color(0xFFB45309)),
                SizedBox(width: 3),
                Text(
                  'Assigning',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF92400E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showBookingDetailsSheet(DirectBookingModel booking) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DirectBookingDetailsScreen(
          booking: booking,
          onReschedule: () => _promptReschedule(booking),
          onCancel: () => _promptCancel(booking),
          onRate: () => _openRatingSheet(booking),
        ),
      ),
    );
  }

  void _unusedLegacyBookingSheet(DirectBookingModel booking) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DirectBookingDetailsScreen(
          booking: booking,
          onReschedule: () => _promptReschedule(booking),
          onCancel: () => _promptCancel(booking),
          onRate: () => _openRatingSheet(booking),
        ),
      ),
    );
  }


  Future<void> _showEmergencyServicePicker() async {
    final city = UserSession().selectedCity;
    final api = ServiceApiService(ApiClient());
    final cached = ServiceApiService.getCachedServices(city)
        .where((s) {
          final lower = s.name.toLowerCase();
          return !lower.contains('adventure') &&
              !lower.contains('entertainment') &&
              !lower.contains('district');
        })
        .toList();

    List<ServiceItem> services = cached;
    if (services.isEmpty) {
      final fetched = await api.fetchServices(city: city);
      services = fetched.where((s) {
        final lower = s.name.toLowerCase();
        return !lower.contains('adventure') &&
            !lower.contains('entertainment') &&
            !lower.contains('district');
      }).toList();
    }

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.72,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.bolt_rounded,
                    color: Color(0xFFE11D48),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Book Now',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        'Select a service for priority on-demand visit',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (services.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    'No services available right now.',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: services.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final service = services[idx];
                    return InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        ServiceSubservicesSheet.show(
                          context,
                          service: service,
                          initialMode: BookingMode.instant,
                        );
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: service.effectiveImageUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: service.effectiveImageUrl,
                                        width: 44,
                                        height: 44,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, _, _) => const Icon(
                                          Icons.home_repair_service_rounded,
                                          color: Color(0xFFE11D48),
                                          size: 20,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.home_repair_service_rounded,
                                        color: Color(0xFFE11D48),
                                        size: 20,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    service.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  if (service.shortDescription.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      service.shortDescription,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE11D48),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Book',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyBookingBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF1F2), Color(0xFFFFE4E6)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _showEmergencyServicePicker,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE11D48),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.bolt_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Need Urgent Help?',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF881337),
                        ),
                      ),
                      SizedBox(height: 1),
                      Text(
                        'Book an emergency instant service visit now',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF9F1239),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE11D48),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Book Now',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final allBookings = appState.directBookings;
        final filtered = _selectedFilter == 'ALL'
            ? allBookings
            : _selectedFilter == 'EMERGENCY'
                ? allBookings.where((b) => b.isEmergency).toList()
                : allBookings.where((b) => b.status.toUpperCase() == _selectedFilter).toList();

        final content = Column(
          children: [
              // Emergency Instant Booking Banner
              _buildEmergencyBookingBanner(),

              // Filters row
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _filters.map((f) {
                      final isSelected = _selectedFilter == f;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            f == 'ALL' ? 'All (${allBookings.length})' : f.replaceAll('_', ' '),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                              color: isSelected ? Colors.white : const Color(0xFF475569),
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: const Color(0xFF1864E8),
                          backgroundColor: const Color(0xFFF1F5F9),
                          onSelected: (_) => setState(() => _selectedFilter = f),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: isSelected ? const Color(0xFF1864E8) : Colors.transparent,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              // Bookings list
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => appState.fetchDirectBookings(),
                  child: appState.isLoadingDirectBookings
                      ? const Center(child: CircularProgressIndicator())
                      : filtered.isEmpty
                          ? ListView(
                              padding: const EdgeInsets.all(32),
                              children: [
                                const SizedBox(height: 60),
                                Center(
                                  child: Container(
                                    width: 72,
                                    height: 72,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1864E8).withValues(alpha: 0.08),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.home_repair_service_outlined,
                                        size: 36, color: Color(0xFF1864E8)),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                const Text(
                                  'No Bookings Yet',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Visits you book through services will appear here.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF64748B),
                                    height: 1.45,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Center(
                                  child: ElevatedButton.icon(
                                    onPressed: _showEmergencyServicePicker,
                                    icon: const Icon(Icons.bolt_rounded, size: 18),
                                    label: const Text('Book Emergency Service'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFE11D48),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: filtered.length,
                              separatorBuilder: (context, index) => const SizedBox(height: 14),
                              itemBuilder: (context, index) {
                                final booking = filtered[index];
                                final isCancelled = booking.status.toUpperCase() == 'CANCELLED';
                                final isCompleted = booking.status.toUpperCase() == 'COMPLETED';

                                return InkWell(
                                  onTap: () => _showBookingDetailsSheet(booking),
                                  borderRadius: BorderRadius.circular(18),
                                  child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Top Header
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(6),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF1864E8).withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: const Icon(Icons.build_circle_rounded,
                                                    size: 16, color: Color(0xFF1864E8)),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                '#${booking.bookingNumber}',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFF0F172A),
                                                ),
                                              ),
                                              if (booking.isEmergency) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFFFF1F2),
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(
                                                      color: const Color(0xFFFECDD3),
                                                    ),
                                                  ),
                                                  child: const Text(
                                                    'BOOKED',
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.w800,
                                                      color: Color(0xFFE11D48),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                              if (booking.isInstantBooking &&
                                                  !booking.isEmergency) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFF1F5F9),
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(
                                                      color: const Color(0xFFE2E8F0),
                                                    ),
                                                  ),
                                                  child: const Text(
                                                    'BOOKED',
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight: FontWeight.w800,
                                                      color: Color(0xFF1864E8),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: _getStatusBg(booking.status),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Text(
                                              _getStatusLabel(booking.status),
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: _getStatusFg(booking.status),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),

                                      const SizedBox(height: 12),

                                      // Service Details
                                      Text(
                                        booking.subServiceName,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        booking.serviceName,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),

                                      const Divider(height: 24, color: Color(0xFFF1F5F9)),

                                      // Schedule & Address info
                                      Row(
                                        children: [
                                          const Icon(Icons.calendar_today_rounded,
                                              size: 14, color: Color(0xFF1864E8)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${_formatDate(booking.scheduledDate)} • ${booking.scheduledSlot}',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF1E293B),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Icon(Icons.location_on_outlined,
                                              size: 15, color: Color(0xFF64748B)),
                                          const SizedBox(width: 7),
                                          Expanded(
                                            child: Text(
                                              '${booking.customerAddress}, ${booking.city}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF475569),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),

                                      // Assigned Field Specialist / Technician Section
                                      if (booking.isAssigned)
                                        _buildAssignedPersonCard(booking)
                                      else if (!isCancelled && !isCompleted)
                                        _buildUnassignedPersonBanner(booking),

                                      // Refund Alert (if cancelled & refunded)
                                      if (isCancelled && booking.refundStatus != 'NONE') ...[
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF2F2),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: const Color(0xFFFECACA)),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.currency_rupee_rounded,
                                                  size: 15, color: Color(0xFFDC2626)),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  'Refund Status: ${booking.refundStatus} (₹${booking.refundAmount.toStringAsFixed(0)})',
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: Color(0xFFB91C1C),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],

                                      const SizedBox(height: 14),

                                      // Payment Tag and Action Buttons
                                      Wrap(
                                        alignment: WrapAlignment.spaceBetween,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFF1F5F9),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              'Paid: \u20b9${booking.onlinePaidAmount.toStringAsFixed(0)} Online',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF334155),
                                              ),
                                            ),
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (!isCancelled && !isCompleted) ...[
                                                TextButton(
                                                  onPressed: () => _promptReschedule(booking),
                                                  style: TextButton.styleFrom(
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                    visualDensity: VisualDensity.compact,
                                                  ),
                                                  child: const Text('Reschedule',
                                                      style: TextStyle(
                                                          fontSize: 12, fontWeight: FontWeight.w700)),
                                                ),
                                                const SizedBox(width: 2),
                                                TextButton(
                                                  onPressed: () => _promptCancel(booking),
                                                  style: TextButton.styleFrom(
                                                    foregroundColor: const Color(0xFFDC2626),
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                    visualDensity: VisualDensity.compact,
                                                  ),
                                                  child: const Text('Cancel',
                                                      style: TextStyle(
                                                          fontSize: 12, fontWeight: FontWeight.w700)),
                                                ),
                                                const SizedBox(width: 2),
                                              ] else if (isCompleted) ...[
                                                if (booking.customerRating != null) ...[
                                                  InkWell(
                                                    onTap: () => _openRatingSheet(booking),
                                                    borderRadius: BorderRadius.circular(8),
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFFFEF3C7),
                                                        borderRadius: BorderRadius.circular(8),
                                                        border: Border.all(color: const Color(0xFFFDE68A)),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          const Icon(Icons.star_rounded, size: 14, color: Color(0xFFD97706)),
                                                          const SizedBox(width: 3),
                                                          Text(
                                                            ' ★',
                                                            style: const TextStyle(
                                                              fontSize: 11,
                                                              fontWeight: FontWeight.w800,
                                                              color: Color(0xFF92400E),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ] else ...[
                                                  ElevatedButton.icon(
                                                    onPressed: () => _openRatingSheet(booking),
                                                    icon: const Icon(Icons.star_rounded, size: 13),
                                                    label: const Text('Rate'),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: const Color(0xFFF59E0B),
                                                      foregroundColor: Colors.white,
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                      minimumSize: Size.zero,
                                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                      visualDensity: VisualDensity.compact,
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                      textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                                    ),
                                                  ),
                                                ],
                                                const SizedBox(width: 4),
                                              ],
                                              IconButton(
                                                constraints: const BoxConstraints(),
                                                padding: const EdgeInsets.all(5),
                                                visualDensity: VisualDensity.compact,
                                                icon: const Icon(Icons.chat_bubble_outline_rounded,
                                                    size: 18, color: Color(0xFF1864E8)),
                                                tooltip: 'Chat Support',
                                                onPressed: () {
                                                  ChatSheet.show(
                                                    context,
                                                    title: 'Booking #${booking.bookingNumber}',
                                                    subtitle: booking.subServiceName,
                                                    contextType: 'BOOKING',
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                );
                              },
                            ),
                ),
              ),
            ],
        );

        if (widget.isEmbedded) {
          return content;
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            title: const Text(
              'My Bookings',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(color: const Color(0xFFF1F5F9), height: 1),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded, color: Color(0xFF64748B)),
                onPressed: () => appState.fetchDirectBookings(),
              ),
            ],
          ),
          body: content,
        );
      },
    );
  }
}
