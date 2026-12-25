import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/i18n/app_translations.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../core/widgets/chat_sheet.dart';
import '../../../core/services/activity_tracker.dart';
import '../../../core/session/user_session.dart';
import '../data/cart_service.dart';
import '../models/service_model.dart';
import '../widgets/cart_sheet.dart';
import '../widgets/direct_booking_sheet.dart';
import 'create_inspection_screen.dart';

class SubServiceDetailScreen extends StatefulWidget {
  final ServiceItem service;
  final SubService subService;

  const SubServiceDetailScreen({
    super.key,
    required this.service,
    required this.subService,
  });

  @override
  State<SubServiceDetailScreen> createState() => _SubServiceDetailScreenState();
}

class _SubServiceDetailScreenState extends State<SubServiceDetailScreen> {
  @override
  void initState() {
    super.initState();
    ActivityTracker.instance.trackServiceExploration(
      serviceId: widget.service.id,
      serviceName: widget.service.name,
      subServiceId: widget.subService.id,
      subServiceName: widget.subService.name,
      metadata: {'screen': 'SubServiceDetailScreen'},
    );
  }

  String get _heroImageUrl {
    if (widget.subService.image != null &&
        widget.subService.image!.isNotEmpty &&
        !widget.subService.image!.contains('cdn-icons-png')) {
      return widget.subService.image!;
    }
    return widget.service.effectiveImageUrl;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (context, _, _) => _buildLocalizedScaffold(context),
    );
  }

  Widget _buildLocalizedScaffold(BuildContext context) {
    final service = widget.service;
    final subService = widget.subService;
    final cart = CartService.instance;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Scrollable Content
          SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hero Image with Gradient
                Stack(
                  children: [
                    _heroImageUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: _heroImageUrl,
                            width: double.infinity,
                            height: 280,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                            fadeInDuration: const Duration(milliseconds: 100),
                            fadeOutDuration: const Duration(milliseconds: 100),
                            placeholder: (_, _) => Shimmer.fromColors(
                              baseColor: const Color(0xFF1E293B),
                              highlightColor: const Color(0xFF334155),
                              child: Container(
                                width: double.infinity,
                                height: 280,
                                color: const Color(0xFF1E293B),
                              ),
                            ),
                            errorWidget: (_, _, _) => Container(
                              height: 280,
                              color: const Color(0xFF1E3A8A),
                              child: const Center(
                                child: Icon(
                                  Icons.build_rounded,
                                  size: 64,
                                  color: Colors.white24,
                                ),
                              ),
                            ),
                          )
                        : Container(
                            height: 280,
                            color: const Color(0xFF1E3A8A),
                            child: const Center(
                              child: Icon(
                                Icons.build_rounded,
                                size: 64,
                                color: Colors.white24,
                              ),
                            ),
                          ),
                    Container(
                      height: 280,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.5),
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.6),
                          ],
                        ),
                      ),
                    ),

                    // Top Navigation Controls
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.9,
                              ),
                              child: IconButton(
                                icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 16,
                                  color: Color(0xFF0F172A),
                                ),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ),
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.9,
                                  ),
                                  child: IconButton(
                                    icon: const Icon(
                                      Icons.chat_outlined,
                                      size: 18,
                                      color: Color.fromARGB(255, 65, 63, 68),
                                    ),
                                    tooltip: 'Chat with Support',
                                    onPressed: () {
                                      ChatSheet.show(
                                        context,
                                        title:
                                            'Consultation: ${subService.name}',
                                        subtitle:
                                            '${service.name} Technical Consultation',
                                        contextType: 'SERVICE',
                                        contextTag: subService.name,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ListenableBuilder(
                                  listenable: cart,
                                  builder: (context, _) {
                                    return Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: Colors.white
                                              .withValues(alpha: 0.9),
                                          child: IconButton(
                                            icon: const Icon(
                                              Icons.shopping_bag_outlined,
                                              size: 18,
                                              color: Color(0xFF0F172A),
                                            ),
                                            tooltip: 'View Cart',
                                            onPressed: () =>
                                                CartSheet.show(context),
                                          ),
                                        ),
                                        if (cart.count > 0)
                                          Positioned(
                                            right: -2,
                                            top: -2,
                                            child: Container(
                                              padding: const EdgeInsets.all(4),
                                              decoration: const BoxDecoration(
                                                color: Color.fromARGB(
                                                  255,
                                                  83,
                                                  81,
                                                  87,
                                                ),
                                                shape: BoxShape.circle,
                                              ),
                                              constraints: const BoxConstraints(
                                                minWidth: 18,
                                                minHeight: 18,
                                              ),
                                              child: Text(
                                                '${cart.count}',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  height: 1,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Service Category Badge on Image Bottom
                    Positioned(
                      left: 20,
                      bottom: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color.fromARGB(255, 65, 63, 68),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          AppTranslations.serviceTitle(
                            service.name,
                            service.titleHi,
                          ).toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // SubService Details Body
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        AppTranslations.serviceTitle(
                          subService.name,
                          subService.titleHi,
                        ),
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      if (!AppTranslations.isHindi &&
                          subService.titleHi != null &&
                          subService.titleHi!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subService.titleHi!,
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),

                      // Rating
                      if (service.rating > 0) ...[
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: Color(0xFFD97706),
                                    size: 15,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    service.rating.toStringAsFixed(1),
                                    style: const TextStyle(
                                      color: Color(0xFF92400E),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                      ],

                      // Description
                      if (subService.desc.isNotEmpty) ...[
                        Text(
                          AppTranslations.serviceDescription(subService.desc),
                          style: const TextStyle(
                            color: Color(0xFF334155),
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 18),
                      ],

                      // Visiting Charge Box
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppTranslations.tr('Service Price'),
                                      style: const TextStyle(
                                        color: Color(0xFF1E3A8A),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      AppTranslations.fromPrice(
                                        '${subService.visitingCharge.toInt()}',
                                      ),
                                      style: const TextStyle(
                                        color: Color(0xFF0F172A),
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFDBEAFE),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.info_outline_rounded,
                                    color: Color(0xFF1D4ED8),
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              AppTranslations.tr(
                                'Visiting charge is non-refundable once confirmed.',
                              ),
                              style: const TextStyle(
                                color: Color(0xFF475569),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Additional Charges (if any from server)
                      if (subService.additionalCharges.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        Text(
                          AppTranslations.tr('Additional Charges'),
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...subService.additionalCharges.map(
                          (charge) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  AppTranslations.tr(charge.title),
                                  style: const TextStyle(
                                    color: Color(0xFF334155),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  charge.isFree
                                      ? AppTranslations.tr('FREE')
                                      : '₹${charge.amount.toInt()}',
                                  style: TextStyle(
                                    color: charge.isFree
                                        ? const Color(0xFF16A34A)
                                        : const Color(0xFF0F172A),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],

                      // What's Included / Checklist (if provided by server)
                      if (subService.checklist.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        Text(
                          AppTranslations.tr("What's Included"),
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...subService.checklist.map(
                          (item) => _buildChecklistItem(
                            AppTranslations.tr(item.trim()),
                          ),
                        ),
                      ],

                      // Required Booking Details / Questions (if configured on server)
                      if (subService.requiredFields.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            const Icon(
                              Icons.help_outline_rounded,
                              color: Color(0xFF1864E8),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              AppTranslations.tr('Required Booking Details'),
                              style: const TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFDBEAFE),
                                ),
                              ),
                              child: Text(
                                AppTranslations.qsCount(
                                  subService.requiredFields.length,
                                ),
                                style: const TextStyle(
                                  color: Color(0xFF1D4ED8),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (
                                int i = 0;
                                i < subService.requiredFields.length;
                                i++
                              ) ...[
                                if (i > 0)
                                  const Divider(
                                    height: 16,
                                    color: Color(0xFFE2E8F0),
                                  ),
                                _buildRequiredFieldPreview(
                                  subService.requiredFields[i],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],

                      // Default Notes (if provided by server)
                      if (subService.defaultNotes.trim().isNotEmpty) ...[
                        const SizedBox(height: 22),
                        Text(
                          AppTranslations.tr('Important Notes'),
                          style: const TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          subService.defaultNotes,
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            fontSize: 13,
                            height: 1.45,
                          ),
                        ),
                      ],

                      // ==========================================
                      // SELECT SERVICE TYPE (Instant Booking vs Inspection Request)
                      // ==========================================
                      const SizedBox(height: 24),
                      Text(
                        AppTranslations.tr('Select Service Type'),
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Option 1: Instant Booking Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.flash_on_rounded,
                                    color: Color(0xFF1864E8),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppTranslations.tr('Book Now'),
                                        style: const TextStyle(
                                          color: Color(0xFF0F172A),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        AppTranslations.tr(
                                          'Choose one or more services • Pay the full price upfront',
                                        ),
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                ListenableBuilder(
                                  listenable: cart,
                                  builder: (context, _) {
                                    final inCart = cart.isInCart(subService.id);
                                    return Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: subService.bookNowEnabled
                                            ? () {
                                                final added = cart.toggleItem(
                                                  subService,
                                                  service,
                                                  city: UserSession()
                                                      .selectedCity,
                                                );
                                                AppToast.show(
                                                  context,
                                                  message: added
                                                      ? AppTranslations.addedToCart(
                                                          AppTranslations.serviceTitle(
                                                            subService.name,
                                                            subService.titleHi,
                                                          ),
                                                        )
                                                      : AppTranslations.tr(
                                                          'Removed from Cart.',
                                                        ),
                                                  actionLabel: added
                                                      ? AppTranslations.tr(
                                                          'View Cart',
                                                        )
                                                      : null,
                                                  onAction: added
                                                      ? () => CartSheet.show(
                                                          context,
                                                        )
                                                      : null,
                                                );
                                              }
                                            : null,
                                        icon: Icon(
                                          inCart
                                              ? Icons.check_rounded
                                              : Icons.add_shopping_cart_rounded,
                                          size: 15,
                                        ),
                                        label: Text(
                                          inCart
                                              ? AppTranslations.inCartCount(
                                                  cart.count,
                                                )
                                              : AppTranslations.tr(
                                                  'Add to Cart',
                                                ),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: inCart
                                              ? Colors.white
                                              : const Color(0xFF1864E8),
                                          backgroundColor: inCart
                                              ? const Color(0xFF1864E8)
                                              : Colors.white,
                                          side: const BorderSide(
                                            color: Color(0xFF1864E8),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: subService.bookNowEnabled
                                        ? () {
                                            DirectBookingSheet.show(
                                              context,
                                              service: service,
                                              subService: subService,
                                            );
                                          }
                                        : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1864E8),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    child: Text(
                                      AppTranslations.bookPrice(
                                        subService.totalAmount.toInt(),
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (!subService.bookNowEnabled) ...[
                        const SizedBox(height: 12),

                        // Option 2: Inspection Request Card (shown only for quote-only services)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFBBF7D0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDCFCE7),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.engineering_rounded,
                                      color: Color(0xFF16A34A),
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppTranslations.tr('Get a Quote'),
                                          style: const TextStyle(
                                            color: Color(0xFF14532D),
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          AppTranslations.tr(
                                            '1 engineer visit • Checks the site and measures the work • Pay the work price after the quote',
                                          ),
                                          style: const TextStyle(
                                            color: Color(0xFF15803D),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            CreateInspectionScreen(
                                              preselectedService: service,
                                              preselectedSubService: subService,
                                            ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.calendar_month_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    AppTranslations.requestQuoteFee(
                                      subService.totalAmount.toInt(),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF16A34A),
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: Color(0xFF16A34A),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Sticky Bottom Bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                bottom: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(
                    children: [
                      // Visiting Fee Display
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppTranslations.tr('Price'),
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '₹${subService.totalAmount.toInt()}',
                            style: const TextStyle(
                              color: Color(0xFF1864E8),
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),

                      // Add to Cart Button
                      ListenableBuilder(
                        listenable: cart,
                        builder: (context, _) {
                          final inCart = cart.isInCart(subService.id);
                          if (!subService.bookNowEnabled) {
                            return const SizedBox.shrink();
                          }
                          return OutlinedButton.icon(
                            onPressed: () {
                              final added = cart.toggleItem(
                                subService,
                                service,
                                city: UserSession().selectedCity,
                              );
                              AppToast.show(
                                context,
                                message: added
                                    ? AppTranslations.addedToCart(
                                        AppTranslations.serviceTitle(
                                          subService.name,
                                          subService.titleHi,
                                        ),
                                      )
                                    : AppTranslations.tr('Removed from Cart.'),
                                actionLabel:
                                    added ? AppTranslations.tr('View Cart') : null,
                                onAction: added
                                    ? () => CartSheet.show(context)
                                    : null,
                              );
                            },
                            icon: Icon(
                              inCart ? Icons.check_rounded : Icons.add_rounded,
                              size: 15,
                              color: inCart
                                  ? Colors.white
                                  : const Color(0xFF1864E8),
                            ),
                            label: Text(
                              AppTranslations.tr(
                                inCart ? 'In Cart' : 'Add to Cart',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: inCart
                                    ? Colors.white
                                    : const Color(0xFF1864E8),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: inCart
                                  ? Colors.white
                                  : const Color(0xFF1864E8),
                              side: const BorderSide(
                                color: Color(0xFF1864E8),
                                width: 1.2,
                              ),
                              backgroundColor: inCart
                                  ? const Color(0xFF1864E8)
                                  : Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          );
                        },
                      ),

                      if (subService.bookNowEnabled &&
                          subService.getQuoteEnabled) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 5,
                          child: ElevatedButton(
                            onPressed: () {
                              DirectBookingSheet.show(
                                context,
                                service: service,
                                subService: subService,
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1864E8),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 1,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.flash_on_rounded, size: 15),
                                const SizedBox(width: 3),
                                Text(
                                  AppTranslations.tr('Book Now'),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ] else ...[
                        if (subService.bookNowEnabled) const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: subService.bookNowEnabled
                                ? () {
                                    DirectBookingSheet.show(
                                      context,
                                      service: service,
                                      subService: subService,
                                    );
                                  }
                                : subService.getQuoteEnabled
                                ? () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            CreateInspectionScreen(
                                              preselectedService: service,
                                              preselectedSubService: subService,
                                            ),
                                      ),
                                    );
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: subService.bookNowEnabled
                                  ? const Color(0xFF1864E8)
                                  : const Color(0xFF16A34A),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 1,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  AppTranslations.tr(
                                    subService.bookNowEnabled
                                        ? 'Book Service'
                                        : subService.getQuoteEnabled
                                        ? 'Get a Quote'
                                        : 'Unavailable',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                if (subService.bookNowEnabled ||
                                    subService.getQuoteEnabled) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 15,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: const BoxDecoration(
              color: Color(0xFFEFF6FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Color(0xFF1D4ED8),
              size: 13,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFF334155),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequiredFieldPreview(dynamic field) {
    if (field is! Map) return const SizedBox.shrink();
    final label =
        field['label']?.toString() ??
        field['title']?.toString() ??
        AppTranslations.tr('Required Detail');
    final fieldType = field['fieldType']?.toString().toLowerCase() ?? 'text';
    final isRequired = field['required'] == true;
    final options =
        (field['options'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    String typeLabel = AppTranslations.tr('Text Input');
    IconData typeIcon = Icons.edit_note_rounded;
    if (fieldType == 'number' || fieldType == 'numeric') {
      typeLabel = AppTranslations.tr('Numeric Value');
      typeIcon = Icons.numbers_rounded;
    } else if (fieldType == 'select') {
      typeLabel = AppTranslations.tr('Dropdown Choice');
      typeIcon = Icons.arrow_drop_down_circle_outlined;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(typeIcon, size: 16, color: const Color(0xFF64748B)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isRequired
                    ? const Color(0xFFFEF2F2)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                AppTranslations.tr(isRequired ? 'Required' : 'Optional'),
                style: TextStyle(
                  color: isRequired
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF64748B),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            const SizedBox(width: 24),
            Text(
              typeLabel,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 11.5),
            ),
            if (options.isNotEmpty) ...[
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '(${options.join(", ")})',
                  style: const TextStyle(
                    color: Color(0xFF475569),
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
