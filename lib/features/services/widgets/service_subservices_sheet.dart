import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/i18n/app_translations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/user_session.dart';
import '../../../core/services/activity_tracker.dart';
import '../../../core/widgets/app_ui.dart';
import '../../home/data/service_api_service.dart';
import '../data/cart_service.dart';
import '../models/service_model.dart';
import '../screens/create_inspection_screen.dart';
import '../screens/sub_service_detail_screen.dart';
import 'cart_sheet.dart';

enum BookingMode { instant, quotable }

class ServiceSubservicesSheet extends StatefulWidget {
  final ServiceItem service;

  /// The flow the caller wants to open on. It is a hint: when the service
  /// does not support that flow the sheet falls back to one it does, so the
  /// list is never empty on open.
  final BookingMode? initialMode;

  const ServiceSubservicesSheet({
    super.key,
    required this.service,
    this.initialMode,
  });

  static Future<void> show(
    BuildContext context, {
    required ServiceItem service,
    BookingMode? initialMode,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ServiceSubservicesSheet(
        service: service,
        initialMode: initialMode,
      ),
    );
  }

  @override
  State<ServiceSubservicesSheet> createState() => _ServiceSubservicesSheetState();
}

class _ServiceSubservicesSheetState extends State<ServiceSubservicesSheet> {
  BookingMode? _modeOverride;
  late ServiceItem _currentService;
  bool _isLoadingSubs = false;

  /// The flow currently shown. A choice made in the chooser always wins, even
  /// when the service does not support it, so the user can see why the list
  /// is empty and switch back. Otherwise the flow is the one this service
  /// supports best.
  BookingMode get _mode {
    final subs = _currentService.subServices.where((s) => s.isActive).toList();
    final supportsInstant = subs.any((s) => s.bookNowEnabled);
    final supportsQuote = subs.any((s) => s.getQuoteEnabled);

    if (_modeOverride != null) return _modeOverride!;

    final hint = widget.initialMode;
    if (hint != null) {
      if (hint == BookingMode.instant && supportsInstant) return hint;
      if (hint == BookingMode.quotable && supportsQuote) return hint;
    }

    if (!supportsInstant && supportsQuote) return BookingMode.quotable;
    if (!supportsQuote && supportsInstant) return BookingMode.instant;

    final instantCount = subs.where((s) => s.bookNowEnabled).length;
    final quoteCount = subs.where((s) => s.getQuoteEnabled).length;
    return instantCount >= quoteCount ? BookingMode.instant : BookingMode.quotable;
  }

  @override
  void initState() {
    super.initState();
    _currentService = widget.service;
    ActivityTracker.instance.trackServiceExploration(
      serviceId: widget.service.id,
      serviceName: widget.service.name,
      metadata: {
        'sheet': 'ServiceSubservicesSheet',
        'mode': _mode.toString()
      },
    );

    if (_currentService.subServices.isEmpty) {
      _loadFullService();
    }
  }

  Future<void> _loadFullService() async {
    setState(() => _isLoadingSubs = true);
    try {
      final full = await ServiceApiService(ApiClient()).fetchServiceById(
        _currentService.id,
        city: UserSession().selectedCity,
      );
      if (full != null && mounted) {
        setState(() {
          _currentService = full;
          _isLoadingSubs = false;
        });
      } else {
        if (mounted) setState(() => _isLoadingSubs = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingSubs = false);
    }
  }

  String _getSubServiceImage(SubService sub) {
    if (sub.image != null &&
        sub.image!.isNotEmpty &&
        !sub.image!.contains('cdn-icons-png') &&
        !sub.image!.contains('quotation') &&
        !sub.image!.contains('proposal') &&
        !sub.image!.contains('invoice') &&
        !sub.image!.contains('document')) {
      return sub.image!;
    }
    return ServiceImageResolver.resolve(
      sub.name,
      _currentService.effectiveImageUrl,
    );
  }

  @override
  Widget build(BuildContext context) {
    final allSubs = _currentService.subServices;
    final subServices = allSubs.where((s) {
      if (!s.isActive) return false;
      if (_mode == BookingMode.instant) {
        return s.bookNowEnabled;
      } else {
        return s.getQuoteEnabled;
      }
    }).toList();
    final cart = CartService.instance;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      child: Column(
        children: [
          // Drag Handle
          const SizedBox(height: 12),
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    padding: EdgeInsets.zero,
                    child: CachedNetworkImage(
                      key: ValueKey('hdr_${_currentService.id}_${_currentService.effectiveImageUrl}'),
                      imageUrl: _currentService.effectiveImageUrl,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                      fadeInDuration: const Duration(milliseconds: 100),
                      fadeOutDuration: const Duration(milliseconds: 100),
                      placeholder: (_, _) => Shimmer.fromColors(
                        baseColor: const Color(0xFFE2E8F0),
                        highlightColor: const Color(0xFFF8FAFC),
                        child: Container(
                          width: 68,
                          height: 68,
                          color: Colors.white,
                        ),
                      ),
                      errorWidget: (_, _, _) => const Icon(
                        Icons.construction_rounded,
                        color: Color(0xFF94A3B8),
                        size: 32,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _currentService.name,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _currentService.shortDescription.isNotEmpty
                            ? _currentService.shortDescription
                            : _mode == BookingMode.instant
                                ? 'Pick a service to book now — a specialist does the work and you pay in full upfront'
                                : 'Pick a service to get a quote — an engineer visits first to check the work needed',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.location_on_rounded, size: 12, color: Color(0xFF64748B)),
                          const SizedBox(width: 3),
                          Text(
                            UserSession().selectedCity,
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListenableBuilder(
                      listenable: cart,
                      builder: (context, _) {
                        if (cart.isEmpty) return const SizedBox.shrink();
                        return IconButton(
                          tooltip: 'View Cart',
                          icon: Badge(
                            label: Text('${cart.count}'),
                            backgroundColor: const Color(0xFF0F172A),
                            child: const Icon(
                              Icons.shopping_bag_outlined,
                              color: Color(0xFF0F172A),
                              size: 22,
                            ),
                          ),
                          onPressed: () => CartSheet.show(context),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // The two ways a customer can get the work done. The choice is
          // always on screen, so the list below never changes behind their back.
          _buildBookingModeChooser(),

          const SizedBox(height: 12),

          // Subservices List with Images
          Expanded(
            child: _isLoadingSubs
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(strokeWidth: 2.5),
                        SizedBox(height: 12),
                        Text(
                          'Loading sub-services...',
                          style: TextStyle(color: Color.fromARGB(255, 66, 72, 82), fontSize: 13),
                        ),
                      ],
                    ),
                  )
                : allSubs.isEmpty
                    ? _buildFallbackEmptyState()
                    : subServices.isEmpty
                        ? _buildNoSubServicesForModeState()
                        : ListenableBuilder(
                        listenable: cart,
                        builder: (context, _) => ListView.separated(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            4,
                            20,
                            cart.isEmpty ? (20 + MediaQuery.of(context).padding.bottom) : 16,
                          ),
                          itemCount: subServices.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final sub = subServices[index];
                            return _buildSubServiceBox(sub, cart);
                          },
                        ),
                      ),
          ),

          // Bottom Floating Cart Bar
          ListenableBuilder(
            listenable: cart,
            builder: (context, _) {
              if (cart.isEmpty) {
                final bottomPadding = MediaQuery.of(context).padding.bottom;
                if (bottomPadding > 0) {
                  return SizedBox(height: bottomPadding);
                }
                return const SizedBox.shrink();
              }
              final bottomInset = MediaQuery.of(context).padding.bottom;
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: const Border(top: BorderSide(color: Color(0xFFF1F5F9))),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  bottom: true,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      bottomInset > 0 ? 8 : 16,
                    ),
                    child: Row(
                      children: [
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${cart.count} ${cart.count == 1 ? 'Service' : 'Services'} in Cart',
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '₹${cart.totalAmount.toInt()} Total Price',
                              style: const TextStyle(
                                color: Color(0xFF0F172A),
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        ElevatedButton.icon(
                          onPressed: () => CartSheet.show(context),
                          icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                          label: const Text(
                            'View Cart →',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // The two ways a customer can get a service done. Book Now sends the
  // tradesperson and is paid in full upfront. Get a Quote sends an engineer to
  // assess the work first, and only the visit fee is paid upfront.
  Widget _buildBookingModeChooser() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How do you want to get this done?',
            style: TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildModeTile(
                  mode: BookingMode.instant,
                  title: AppTranslations.tr('Book Now'),
                  subtitle: AppTranslations.isHindi
                      ? 'विशेषज्ञ आकर काम करते हैं। आप अभी पूरा भुगतान करते हैं।'
                      : 'A specialist comes and does the work. You pay the full price now.',
                  icon: Icons.bolt_rounded,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildModeTile(
                  mode: BookingMode.quotable,
                  title: AppTranslations.tr('Get a Quote'),
                  subtitle: AppTranslations.isHindi
                      ? 'इंजीनियर विज़िट कर काम देखते हैं और आपको कोट भेजते हैं।'
                      : 'An engineer visits, checks the work needed and sends you a quote.',
                  icon: Icons.engineering_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModeTile({
    required BookingMode mode,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _mode == mode;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (selected) return;
          setState(() => _modeOverride = mode);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: selected ? Colors.white : const Color(0xFF0F172A),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: selected ? Colors.white : const Color(0xFF0F172A),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (selected)
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: TextStyle(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.85)
                      : const Color(0xFF64748B),
                  fontSize: 11.5,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Minimalist SubService Box
  Widget _buildSubServiceBox(SubService sub, CartService cart) {
    return ListenableBuilder(
      listenable: cart,
      builder: (context, _) {
        final imageUrl = _getSubServiceImage(sub);
        final inCart = cart.isInCart(sub.id);

        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
        onTap: () {
          if (_mode == BookingMode.instant) {
            if (!sub.bookNowEnabled) {
              AppToast.show(
                context,
                message: '${sub.name} is only available for Get a Quote.',
              );
              return;
            }
            // Instant Booking Mode -> Open SubService Detail Page
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => SubServiceDetailScreen(
                  service: _currentService,
                  subService: sub,
                ),
              ),
            );
          } else {
            if (!sub.getQuoteEnabled) {
              AppToast.show(
                context,
                message: '${sub.name} is only available for Book Now.',
              );
              return;
            }
            // Inspection Request Mode -> Open CreateInspectionScreen
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => CreateInspectionScreen(
                  preselectedService: _currentService,
                  preselectedSubService: sub,
                ),
              ),
            );
          }
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: inCart ? const Color(0xFFCBD5E1) : const Color(0xFFE2E8F0),
              width: inCart ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              // Clean Prominent Subservice Image (Enlarged to 104x104 with zero inner padding)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: imageUrl.isNotEmpty
                      ? CachedNetworkImage(
                          key: ValueKey('sub_${sub.id}_$imageUrl'),
                          imageUrl: imageUrl,
                          fit: BoxFit.cover,
                          filterQuality: FilterQuality.high,
                          fadeInDuration: const Duration(milliseconds: 100),
                          fadeOutDuration: const Duration(milliseconds: 100),
                          placeholder: (_, _) => Shimmer.fromColors(
                            baseColor: const Color(0xFFE2E8F0),
                            highlightColor: const Color(0xFFF8FAFC),
                            child: Container(
                              width: 104,
                              height: 104,
                              color: Colors.white,
                            ),
                          ),
                          errorWidget: (_, _, _) => Container(
                            color: const Color(0xFFF1F5F9),
                            child: const Center(
                              child: Icon(
                                Icons.construction_rounded,
                                color: Color(0xFF94A3B8),
                                size: 36,
                              ),
                            ),
                          ),
                        )
                      : Container(
                          color: const Color(0xFFF1F5F9),
                          child: const Center(
                            child: Icon(
                              Icons.construction_rounded,
                              color: Color(0xFF94A3B8),
                              size: 36,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 14),

              // Title + Bottom Row (Visiting Charge + Action Button)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Subservice Title (Full width available, never hidden by button!)
                    Text(
                      AppTranslations.serviceTitle(sub.name, sub.titleHi),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Bottom Row: Visit Fee on Left, Add / Quote on Right
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Visit Fee Tag or Site Inspection Tag (Clean Neutral Pill)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Text(
                            _mode == BookingMode.instant
                                ? '₹${sub.visitingCharge.toInt()} Work Price'
                                : 'Engineer Visit',
                            style: const TextStyle(
                              color: Color(0xFF475569),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                        // Action Button (Add / Added / Inspect)
                        if (_mode == BookingMode.instant)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              if (!sub.bookNowEnabled) {
                                AppToast.show(
                                  context,
                                  message: '${sub.name} is not available to book now.',
                                );
                                return;
                              }
                              final added = cart.toggleItem(
                                sub,
                                _currentService,
                                city: UserSession().selectedCity,
                              );
                              setState(() {});
                              AppToast.show(
                                context,
                                message: added
                                    ? 'Added ${sub.name} to Cart!'
                                    : 'Removed from Cart.',
                                actionLabel: added ? 'View Cart' : null,
                                onAction: added
                                    ? () => CartSheet.show(context)
                                    : null,
                              );
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: inCart
                                    ? const Color(0xFF0F172A)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: inCart
                                      ? const Color(0xFF0F172A)
                                      : const Color(0xFFCBD5E1),
                                  width: 1.2,
                                ),
                                boxShadow: inCart
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.12),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : [],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    inCart
                                        ? Icons.check_rounded
                                        : Icons.add_rounded,
                                    size: 14,
                                    color: inCart
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    inCart ? 'Added' : 'Add',
                                    style: TextStyle(
                                      color: inCart
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 6.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB),
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1.5),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Get Quote',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
      },
    );
  }

  Widget _buildNoSubServicesForModeState() {
    final isInstant = _mode == BookingMode.instant;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isInstant ? Icons.bolt_outlined : Icons.engineering_outlined,
                size: 32,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isInstant
                  ? 'Book Now Not Available Here'
                  : 'Get a Quote Not Available Here',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isInstant
                  ? 'Services in this category need an engineer visit first, so a specialist can confirm the work and the price.'
                  : 'Services in this category can be booked directly — a specialist comes and does the work.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _modeOverride =
                      isInstant ? BookingMode.quotable : BookingMode.instant;
                });
              },
              icon: Icon(
                isInstant ? Icons.engineering_outlined : Icons.bolt_rounded,
                size: 16,
              ),
              label: Text(
                isInstant ? 'Switch to Get a Quote' : 'Switch to Book Now',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackEmptyState() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.build_circle_outlined, size: 44, color: Color(0xFF94A3B8)),
            const SizedBox(height: 12),
            const Text(
              'Standard Engineer Visit',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'A senior engineer will visit your property to check the work needed and prepare a quote.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => CreateInspectionScreen(
                      preselectedService: _currentService,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Request a Site Visit →'),
            ),
          ],
        ),
      ),
    );
  }
}
