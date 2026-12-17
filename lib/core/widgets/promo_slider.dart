import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../features/home/models/slide_model.dart';
import '../../features/navigation/main_nav_screen.dart';
import '../../features/offers/screens/offers_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/quotations/screens/quotation_screen.dart';
import '../../features/services/models/service_model.dart';
import '../../features/services/screens/create_inspection_screen.dart';
import '../../features/services/screens/service_screen.dart';

/// A reusable auto-scrolling promotional banner slider.
///
/// Used in both Services (HomeScreen) and Adventures (DistrictHubScreen).
class PromoSlider extends StatefulWidget {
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

    final route = slide.targetRoute.trim();
    final lower = route.toLowerCase();
    if (lower.isEmpty) {
      _openServices();
      return;
    }

    if (lower == 'services' || lower == '/services') {
      _openServices();
      return;
    }

    if (lower == 'requests' ||
        lower == '/requests' ||
        lower == 'quotations' ||
        lower == '/quotations') {
      final isQuote = lower.contains('quotation');
      if (widget.onSwitchTab != null) {
        MainNavScreen.switchTab(context, 2, section: isQuote ? 2 : 1);
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => QuotationScreen(initialSection: isQuote ? 2 : 1),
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

    if (lower == 'profile' || lower == '/profile') {
      if (widget.onSwitchTab != null) {
        widget.onSwitchTab!(3);
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (context) => const ProfileScreen()),
        );
      }
      return;
    }

    if (lower == 'offers' || lower == '/offers') {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => const OffersScreen()),
      );
      return;
    }

    if (lower.startsWith('service:')) {
      final sName = route.substring('service:'.length).trim();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => CreateInspectionScreen(
            preselectedService: ServiceItem(
              id: '',
              name: sName,
              shortDescription: '',
              startingPrice: 0,
              imageUrl: slide.resolvedImageUrl,
            ),
          ),
        ),
      );
      return;
    }

    // Default: Book Inspection
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const CreateInspectionScreen()),
    );
  }

  void _openServices() {
    if (widget.onSwitchTab != null) {
      widget.onSwitchTab!(1);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const ServicesScreen()),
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
    if (route.startsWith('service:')) return 'Book Now';
    if (route == 'create_inspection' || route == 'inspection') {
      return 'Book Inspection';
    }
    if (route == 'services' || route == '/services') return 'Explore Services';
    if (route == 'requests' || route == '/requests') return 'View Requests';
    if (route == 'quotations' || route == '/quotations') return 'View Quotes';
    if (route == 'profile' || route == '/profile') return 'View Profile';
    if (route == 'offers' || route == '/offers') return 'View Offers';
    if (route == 'adventure' ||
        route == '/adventure' ||
        route == 'ent' ||
        route == '/ent' ||
        route == 'activities') {
      return 'Explore Adventures';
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

