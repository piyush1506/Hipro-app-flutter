import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Displays one or multiple swipeable images on Adventure experience cards.
class AdventureCardImageCarousel extends StatefulWidget {
  const AdventureCardImageCarousel({
    super.key,
    required this.images,
    required this.height,
    this.showDarkOverlay = false,
    this.fallbackColor = const Color(0xFF0F172A),
    this.fallbackIcon = Icons.landscape_rounded,
    this.dotsBottom = 12,
    this.counterTop,
    this.counterBottom,
    this.counterLeft,
    this.counterRight,
  });

  final List<String> images;
  final double height;
  final bool showDarkOverlay;
  final Color fallbackColor;
  final IconData fallbackIcon;
  final double dotsBottom;
  final double? counterTop;
  final double? counterBottom;
  final double? counterLeft;
  final double? counterRight;

  @override
  State<AdventureCardImageCarousel> createState() =>
      _AdventureCardImageCarouselState();
}

class _AdventureCardImageCarouselState
    extends State<AdventureCardImageCarousel> {
  late final PageController _pageController;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void didUpdateWidget(covariant AdventureCardImageCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.images.isNotEmpty && _activeIndex >= widget.images.length) {
      _activeIndex = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int target) {
    if (!_pageController.hasClients) return;
    final clamped = target.clamp(0, widget.images.length - 1);
    _pageController.animateToPage(
      clamped,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Widget _buildImage(String url) {
    return CachedNetworkImage(
      imageUrl: url,
      height: widget.height,
      width: double.infinity,
      fit: BoxFit.cover,
      placeholder: (_, _) => Container(
        height: widget.height,
        color: const Color(0xFFE2E8F0),
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFFE11D48),
            ),
          ),
        ),
      ),
      errorWidget: (_, _, _) => Container(
        height: widget.height,
        color: widget.fallbackColor,
        child: Center(
          child: Icon(
            widget.fallbackIcon,
            color: const Color(0xFF94A3B8),
            size: 36,
          ),
        ),
      ),
    );
  }

  Widget _buildArrowButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.images;
    if (photos.isEmpty) {
      return Container(
        height: widget.height,
        width: double.infinity,
        color: widget.fallbackColor,
        child: Center(
          child: Icon(
            widget.fallbackIcon,
            color: const Color(0xFF94A3B8),
            size: 40,
          ),
        ),
      );
    }

    final hasMultiple = photos.length > 1;
    final safeIndex = _activeIndex.clamp(0, photos.length - 1);

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasMultiple)
            PageView.builder(
              controller: _pageController,
              itemCount: photos.length,
              onPageChanged: (i) {
                if (mounted) setState(() => _activeIndex = i);
              },
              itemBuilder: (_, i) => _buildImage(photos[i]),
            )
          else
            _buildImage(photos.first),

          if (widget.showDarkOverlay)
            IgnorePointer(
              child: Container(
                color: Colors.black.withValues(alpha: 0.42),
              ),
            ),

          if (hasMultiple) ...[
            if (safeIndex > 0)
              Positioned(
                left: 8,
                top: (widget.height - 26) / 2,
                child: _buildArrowButton(
                  icon: Icons.chevron_left_rounded,
                  onTap: () => _goToPage(safeIndex - 1),
                ),
              ),
            if (safeIndex < photos.length - 1)
              Positioned(
                right: 8,
                top: (widget.height - 26) / 2,
                child: _buildArrowButton(
                  icon: Icons.chevron_right_rounded,
                  onTap: () => _goToPage(safeIndex + 1),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: widget.dotsBottom,
              child: IgnorePointer(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(photos.length, (i) {
                    final isCurrent = i == safeIndex;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      width: isCurrent ? 14 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? Colors.white
                            : Colors.white.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
              ),
            ),
            if (widget.counterTop != null ||
                widget.counterBottom != null ||
                widget.counterLeft != null ||
                widget.counterRight != null)
              Positioned(
                top: widget.counterTop,
                bottom: widget.counterBottom,
                left: widget.counterLeft,
                right: widget.counterRight,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.collections_outlined,
                          color: Colors.white,
                          size: 11,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${safeIndex + 1}/${photos.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
