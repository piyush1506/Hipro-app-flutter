import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_client.dart';
import '../../core/session/user_session.dart';
import '../../features/district/data/ent_api_service.dart';
import '../../features/district/models/experience_model.dart';
import '../../features/district/screens/adventure_categories_screen.dart';
import '../../features/district/screens/experience_details_screen.dart';
import '../../features/home/data/service_api_service.dart';
import '../../features/home/models/slide_model.dart';
import '../../features/navigation/main_nav_screen.dart';
import '../../features/offers/screens/offers_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/quotations/screens/quotation_screen.dart';
import '../../features/services/models/service_model.dart';
import '../../features/services/screens/create_inspection_screen.dart';
import '../../features/services/screens/service_screen.dart';
import '../../features/services/screens/sub_service_detail_screen.dart';
import '../../features/services/widgets/service_subservices_sheet.dart';

/// A reusable auto-scrolling promotional banner slider.
///
/// Used in both Services (HomeScreen) and Adventures (DistrictHubScreen).
class PromoSlider extends StatefulWidget {
  /// Shared dynamic router used by both PromoSlider banners and Offer cards.
  /// Resolves static tabs, prefixes (`service:`, `subservice:`, `inspection:`,
  /// `adventure:exp:`, `adventure:cat:`, `offer:`, `freshinbasket:`), external URLs,
  /// and unprefixed dynamic service/subservice names by querying live APIs if needed.
  static Future<void> navigateRoute(
    BuildContext context,
    String rawRoute, {
    String section = '',
    String imageUrl = '',
    String fallbackNote = '',
    ValueChanged<int>? onSwitchTab,
  }) async {
    final route = rawRoute.trim();
    final lower = route.toLowerCase();

    void openServicesTab() {
      if (onSwitchTab != null) {
        onSwitchTab(1);
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const ServicesScreen()),
      );
    }

    if (lower.isEmpty) {
      openServicesTab();
      return;
    }

    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('tel:') ||
        lower.startsWith('mailto:') ||
        lower.startsWith('wa.me/')) {
      final urlStr = lower.startsWith('wa.me/') ? 'https://$route' : route;
      final uri = Uri.tryParse(urlStr);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    if (lower == 'home' || lower == '/home') {
      if (onSwitchTab != null) {
        onSwitchTab(0);
      } else {
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
      return;
    }

    if (section.toLowerCase() == 'freshinbasket' ||
        lower == 'freshinbasket' ||
        lower == '/freshinbasket' ||
        lower.startsWith('freshinbasket:') ||
        lower == 'store' ||
        lower == '/store') {
      if (section.toLowerCase() == 'freshinbasket' && onSwitchTab != null) {
        onSwitchTab(1);
      } else {
        MainNavScreen.switchPlatformMode(context, 'freshinbasket');
      }
      return;
    }

    if (lower == 'services' || lower == '/services') {
      openServicesTab();
      return;
    }

    if (lower == 'create_inspection' ||
        lower == '/create_inspection' ||
        lower == 'inspection' ||
        lower == '/inspection') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const CreateInspectionScreen()),
      );
      return;
    }

    if (lower == 'bookings' ||
        lower == '/bookings' ||
        lower == 'direct_bookings' ||
        lower == '/direct-bookings' ||
        lower == 'requests' ||
        lower == '/requests' ||
        lower == 'site_visits' ||
        lower == '/site-visits' ||
        lower == 'quotations' ||
        lower == '/quotations' ||
        lower == 'quotes' ||
        lower == '/quotes') {
      final tabSection = (lower.contains('quotation') || lower.contains('quote'))
          ? 2
          : (lower.contains('request') || lower.contains('visit'))
              ? 1
              : 0;
      if (onSwitchTab != null) {
        MainNavScreen.switchTab(context, 2, section: tabSection);
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => QuotationScreen(initialSection: tabSection),
          ),
        );
      }
      return;
    }

    if (lower == 'adventure' ||
        lower == '/adventure' ||
        lower == 'ent' ||
        lower == '/ent' ||
        lower == 'activities') {
      MainNavScreen.switchToAdventure(context);
      return;
    }

    if (lower.startsWith('adventure:cat:') || lower.startsWith('adventure:category:')) {
      final prefixLen = lower.startsWith('adventure:cat:')
          ? 'adventure:cat:'.length
          : 'adventure:category:'.length;
      final catQuery = route.substring(prefixLen).trim();
      var catName = catQuery;
      try {
        final cats = await EntApiService().fetchDynamicCategories();
        for (final c in cats) {
          if (c.id.toLowerCase() == catQuery.toLowerCase() ||
              c.name.trim().toLowerCase() == catQuery.toLowerCase()) {
            catName = c.name;
            break;
          }
        }
      } catch (_) {}
      if (!context.mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => AdventureCategoriesScreen(
            initialCategory: catName.isEmpty ? 'All' : catName,
          ),
        ),
      );
      return;
    }

    if (lower.startsWith('adventure:exp:') || lower.startsWith('adventure:')) {
      final prefixLen = lower.startsWith('adventure:exp:')
          ? 'adventure:exp:'.length
          : 'adventure:'.length;
      final expQuery = route.substring(prefixLen).trim();
      ExperienceItem? matchedExp;
      for (final e in EntApiService.cachedExperiences) {
        if (e.id.toLowerCase() == expQuery.toLowerCase() ||
            e.title.trim().toLowerCase() == expQuery.toLowerCase()) {
          matchedExp = e;
          break;
        }
      }
      matchedExp ??= await EntApiService().fetchExperienceDetails(expQuery);
      if (matchedExp == null && expQuery.isNotEmpty) {
        final allExp = await EntApiService().fetchExperiences();
        for (final e in allExp) {
          if (e.id.toLowerCase() == expQuery.toLowerCase() ||
              e.title.trim().toLowerCase() == expQuery.toLowerCase()) {
            matchedExp = e;
            break;
          }
        }
      }
      if (!context.mounted) return;
      if (matchedExp != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => ExperienceDetailsScreen(experience: matchedExp!),
          ),
        );
      } else {
        MainNavScreen.switchToAdventure(context);
      }
      return;
    }

    if (lower == 'profile' || lower == '/profile') {
      if (onSwitchTab != null) {
        onSwitchTab(3);
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => const ProfileScreen()),
        );
      }
      return;
    }

    if (lower == 'offers' || lower == '/offers' || lower.startsWith('offer:')) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const OffersScreen()),
      );
      return;
    }

    Future<List<ServiceItem>> loadServicesDynamic() async {
      final city = UserSession().selectedCity;
      final cached = ServiceApiService.getCachedServices(city);
      if (cached.isNotEmpty) return cached;
      return ServiceApiService(ApiClient()).fetchServices(city: city);
    }

    ServiceItem? matchService(List<ServiceItem> list, String query) {
      final q = query.trim().toLowerCase();
      if (q.isEmpty) return null;
      for (final s in list) {
        if (s.id.toLowerCase() == q ||
            s.name.trim().toLowerCase() == q ||
            (s.code?.trim().toLowerCase() ?? '') == q) {
          return s;
        }
      }
      for (final s in list) {
        if (s.name.trim().toLowerCase().contains(q)) {
          return s;
        }
      }
      return null;
    }

    if (lower.startsWith('subservice:')) {
      final rawSub = route.substring('subservice:'.length).trim();
      final parts = rawSub.split('::');
      final svcHint = parts.length > 1 ? parts.first.trim() : '';
      final subQuery = (parts.length > 1 ? parts.sublist(1).join('::') : rawSub).trim();

      var services = await loadServicesDynamic();
      if (!context.mounted) return;

      ServiceItem? matchedSvc = svcHint.isNotEmpty ? matchService(services, svcHint) : null;
      SubService? matchedSub;

      void findSub(ServiceItem s) {
        final q = subQuery.toLowerCase();
        for (final sub in s.subServices) {
          if (sub.id.toLowerCase() == q || sub.name.trim().toLowerCase() == q) {
            matchedSub = sub;
            return;
          }
        }
        for (final sub in s.subServices) {
          if (sub.name.trim().toLowerCase().contains(q)) {
            matchedSub = sub;
            return;
          }
        }
      }

      if (matchedSvc != null) {
        findSub(matchedSvc);
      } else {
        for (final s in services) {
          findSub(s);
          if (matchedSub != null) {
            matchedSvc = s;
            break;
          }
        }
      }

      if (!context.mounted) return;
      if (matchedSvc != null && matchedSub != null) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => SubServiceDetailScreen(
              service: matchedSvc!,
              subService: matchedSub!,
            ),
          ),
        );
        return;
      }
      if (matchedSvc != null) {
        await ServiceSubservicesSheet.show(context, service: matchedSvc);
        return;
      }
      openServicesTab();
      return;
    }

    if (lower.startsWith('service:') || lower.startsWith('inspection:')) {
      final isInspectionOnly = lower.startsWith('inspection:');
      final prefixLen = isInspectionOnly ? 'inspection:'.length : 'service:'.length;
      final sName = route.substring(prefixLen).trim();
      var services = await loadServicesDynamic();
      var matched = matchService(services, sName);
      if (matched == null && ServiceApiService.getCachedServices(UserSession().selectedCity).isNotEmpty) {
        services = await ServiceApiService(ApiClient()).fetchServices(city: UserSession().selectedCity);
        matched = matchService(services, sName);
      }
      if (!context.mounted) return;
      if (!isInspectionOnly && matched != null) {
        await ServiceSubservicesSheet.show(context, service: matched);
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => CreateInspectionScreen(
            preselectedService: matched ??
                ServiceItem(
                  id: '',
                  name: sName,
                  shortDescription: fallbackNote,
                  startingPrice: 0,
                  imageUrl: imageUrl,
                ),
          ),
        ),
      );
      return;
    }

    // Dynamic fallback for unprefixed custom routes (e.g. "Waterproofing", "/waterproofing")
    final cleanedCustom = route.replaceFirst(RegExp(r'^/+'), '').trim();
    if (cleanedCustom.isNotEmpty) {
      final services = await loadServicesDynamic();
      final matchedSvc = matchService(services, cleanedCustom);
      if (!context.mounted) return;
      if (matchedSvc != null) {
        await ServiceSubservicesSheet.show(context, service: matchedSvc);
        return;
      }
      final q = cleanedCustom.toLowerCase();
      for (final s in services) {
        for (final sub in s.subServices) {
          if (sub.id.toLowerCase() == q || sub.name.trim().toLowerCase() == q) {
            if (!context.mounted) return;
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => SubServiceDetailScreen(
                  service: s,
                  subService: sub,
                ),
              ),
            );
            return;
          }
        }
      }
    }

    if (!context.mounted) return;
    // Default fallback: Book Inspection
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const CreateInspectionScreen()),
    );
  }

  final List<SlideItem> slides;
  final ValueChanged<int>? onSwitchTab;
  final void Function(SlideItem)? onSlideTap;
  final double height;
  final Color? activeDotColor;

  /// When true, the admin-configured title, subtitle and badge are rendered
  /// over the slide image with a readable gradient overlay.
  final bool showContent;

  /// When true, pagination dots are drawn inside the slide instead of below it.
  final bool overlayDots;

  const PromoSlider({
    super.key,
    required this.slides,
    this.onSwitchTab,
    this.onSlideTap,
    this.height = 180,
    this.activeDotColor,
    this.showContent = false,
    this.overlayDots = false,
  });

  @override
  State<PromoSlider> createState() => _PromoSliderState();
}

class _PromoSliderState extends State<PromoSlider> {
  late final PageController _pageController;
  int _currentPage = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    final activeCount = widget.slides
        .where((s) => s.isActive && (s.resolvedImageUrl.isNotEmpty || s.title.isNotEmpty))
        .length;
    if (activeCount > 1) {
      _timer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (!mounted || !_pageController.hasClients) return;
        final next = (_currentPage + 1) % activeCount;
        _pageController.animateToPage(
          next,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOutCubic,
        );
      });
    }
  }

  @override
  void didUpdateWidget(covariant PromoSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = oldWidget.slides.length != widget.slides.length ||
        List.generate(widget.slides.length, (i) {
          final a = oldWidget.slides[i];
          final b = widget.slides[i];
          return a.id != b.id ||
              a.resolvedImageUrl != b.resolvedImageUrl ||
              a.title != b.title ||
              a.isActive != b.isActive;
        }).any((diff) => diff);

    if (changed) {
      final activeCount = widget.slides
          .where((s) => s.isActive && (s.resolvedImageUrl.isNotEmpty || s.title.isNotEmpty))
          .length;
      if (_currentPage >= activeCount) {
        _currentPage = 0;
        if (_pageController.hasClients) {
          _pageController.jumpToPage(0);
        }
      }
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _handleSlideTap(SlideItem slide) {
    if (widget.onSlideTap != null) {
      widget.onSlideTap!(slide);
      return;
    }
    PromoSlider.navigateRoute(
      context,
      slide.targetRoute,
      section: slide.section,
      imageUrl: slide.resolvedImageUrl,
      onSwitchTab: widget.onSwitchTab,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeSlides = widget.slides
        .where((s) => s.isActive && (s.resolvedImageUrl.isNotEmpty || s.title.isNotEmpty))
        .toList();
    if (activeSlides.isEmpty) return const SizedBox.shrink();

    final pageView = PageView.builder(
      controller: _pageController,
      itemCount: activeSlides.length,
      onPageChanged: (idx) {
        setState(() {
          _currentPage = idx;
        });
      },
      itemBuilder: (context, index) {
        final slide = activeSlides[index];
        return _buildSlideCard(slide);
      },
    );

    if (widget.overlayDots) {
      return SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            Positioned.fill(child: pageView),
            if (activeSlides.length > 1)
              Positioned(
                bottom: 10,
                left: 0,
                right: 0,
                child: _buildDots(activeSlides, overlay: true),
              ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: widget.height, child: pageView),
        if (activeSlides.length > 1) ...[
          const SizedBox(height: 10),
          _buildDots(activeSlides, overlay: false),
          const SizedBox(height: 16),
        ] else ...[
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  Widget _buildDots(List<SlideItem> slides, {required bool overlay}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(slides.length, (idx) {
        final isSelected = idx == _currentPage;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isSelected ? 22 : 6,
          height: 5,
          decoration: BoxDecoration(
            color: overlay
                ? (isSelected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.45))
                : (isSelected
                    ? (widget.activeDotColor ?? const Color(0xFF1864E8))
                    : const Color(0xFFCBD5E1)),
            borderRadius: BorderRadius.circular(3),
            boxShadow: overlay
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 3,
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }

  String _ctaLabel(SlideItem slide) {
    final route = slide.targetRoute.trim().toLowerCase();
    if (route.isEmpty) return 'Explore Services';
    if (route.startsWith('service:') || route.startsWith('subservice:')) {
      return 'Book Now';
    }
    if (route == 'create_inspection' ||
        route == 'inspection' ||
        route.startsWith('inspection:')) {
      return 'Get a Quote';
    }
    if (route == 'services' || route == '/services') return 'Explore Services';
    if (route == 'bookings' || route == '/bookings' || route == 'direct_bookings') {
      return 'My Bookings';
    }
    if (route == 'requests' || route == '/requests' || route == 'site_visits') {
      return 'View Requests';
    }
    if (route == 'quotations' || route == '/quotations' || route == 'quotes') {
      return 'View Quotes';
    }
    if (route == 'freshinbasket' || route == '/freshinbasket' || route.startsWith('freshinbasket:')) {
      return 'Shop Now';
    }
    if (route == 'profile' || route == '/profile') return 'View Profile';
    if (route == 'offers' || route == '/offers' || route.startsWith('offer:')) {
      return 'View Offers';
    }
    if (route == 'adventure' ||
        route == '/adventure' ||
        route == 'ent' ||
        route == '/ent' ||
        route == 'activities' ||
        route.startsWith('adventure:')) {
      return 'Explore Adventures';
    }
    if (route.startsWith('http://') || route.startsWith('https://')) {
      return 'Open Link';
    }
    return 'Explore';
  }

  Widget _buildSlideCard(SlideItem slide) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1864E8).withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (slide.resolvedImageUrl.isNotEmpty)
              CachedNetworkImage(
                key: ValueKey('${slide.id}_${slide.resolvedImageUrl}'),
                imageUrl: slide.resolvedImageUrl,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: const Color(0xFFF1F5F9),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: widget.activeDotColor ?? const Color(0xFF1864E8),
                      ),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: const Color(0xFF1864E8),
                  child: const Icon(
                    Icons.home_repair_service_rounded,
                    color: Colors.white70,
                    size: 64,
                  ),
                ),
              )
            else
              Container(
                color: const Color(0xFF1864E8),
              ),

            if (widget.showContent &&
                (slide.badgeText.trim().isNotEmpty ||
                    slide.title.trim().isNotEmpty ||
                    slide.subtitle.trim().isNotEmpty)) ...[
              // Readability gradient
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        Colors.black.withValues(alpha: 0.72),
                        Colors.black.withValues(alpha: 0.30),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.58, 1.0],
                    ),
                  ),
                ),
              ),
              // Admin-managed slide copy
              Positioned(
                left: 18,
                top: 16,
                right: 66,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (slide.badgeText.trim().isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Text(
                          slide.badgeText.trim().toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (slide.title.trim().isNotEmpty)
                      Text(
                        slide.title.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                          letterSpacing: -0.3,
                          shadows: [
                            Shadow(
                              color: Colors.black26,
                              blurRadius: 4,
                              offset: Offset(0, 1),
                            ),
                          ],
                        ),
                      ),
                    if (slide.subtitle.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        slide.subtitle.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.16),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _ctaLabel(slide),
                            style: const TextStyle(
                              color: Color(0xFF10337A),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: Color(0xFF10337A),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Clickable surface
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _handleSlideTap(slide),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

