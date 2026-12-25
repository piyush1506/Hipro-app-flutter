import 'package:flutter/material.dart';
import '../../../core/i18n/app_translations.dart';

/// Matches the HTML prototype hero header:
/// "Hi, Welcome to Hipro" + "Your Home, Our Expertise" with right-aligned faded hero.png.
class HiproHomeHeroHeader extends StatelessWidget {
  const HiproHomeHeroHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (context, _, _) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(4, 2, 0, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTranslations.tr('Hi, Welcome to Hipro'),
                style: const TextStyle(
                  color: Color(0xFF0B1740),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                AppTranslations.tr('Your trusted home service partner'),
                style: const TextStyle(
                  color: Color(0xFF5B6480),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 112,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      right: -10,
                      bottom: 0,
                      child: ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [Colors.transparent, Colors.black],
                          stops: [0.0, 0.35],
                        ).createShader(bounds),
                        blendMode: BlendMode.dstIn,
                        child: Image.asset(
                          'assets/images/hero.png',
                          width: 160,
                          height: 126,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 12,
                      right: 115,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RichText(
                            text: TextSpan(
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                                letterSpacing: -0.4,
                                color: Color(0xFF0B1740),
                              ),
                              children: [
                                TextSpan(text: AppTranslations.tr('Your Home,\n')),
                                TextSpan(
                                  text: AppTranslations.tr('Our Expertise'),
                                  style: const TextStyle(color: Color(0xFF0866F5)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppTranslations.tr(
                              'Professional construction &\nmaintenance services',
                            ),
                            style: const TextStyle(
                              color: Color(0xFF5B6480),
                              fontSize: 11.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Matches the HTML prototype's two side-by-side `.big` action cards:
/// - Left (`.big.on`): Blue card with worker.png
/// - Right (`.big.lg`): Soft purple card with inspector_card.png
class HiproHomeActionCards extends StatelessWidget {
  final VoidCallback onExploreServices;
  final VoidCallback onRequestInspection;
  final String visitFeeText;

  const HiproHomeActionCards({
    super.key,
    required this.onExploreServices,
    required this.onRequestInspection,
    this.visitFeeText = '₹199',
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (context, _, _) {
        return Row(
          children: [
            // Left: Book a Service (free-standing visual, no circle frame)
            Expanded(
              child: _CleanLightActionCard(
                onTap: onExploreServices,
                imageAsset: 'assets/images/worker_card.png',
                softBlendEdges: false,
                imageAlignment: Alignment.bottomCenter,
                title: AppTranslations.tr('Book a Service'),
                subtitle: AppTranslations.tr(
                  'Fixed price, quick & verified home visit.',
                ),
                buttonLabel: AppTranslations.tr('Book now'),
              ),
            ),
            const SizedBox(width: 12),
            // Right: Ask a home expert (free-standing PNG person, no circle frame)
            Expanded(
              child: _CleanLightActionCard(
                onTap: onRequestInspection,
                imageAsset: 'assets/images/inspector_card.png',
                softBlendEdges: false,
                imageAlignment: Alignment.bottomCenter,
                title: AppTranslations.tr('Ask a home expert'),
                subtitle: AppTranslations.tr(
                  'Let an expert inspect & recommend repair.',
                ),
                buttonLabel: AppTranslations.tr('Schedule a visit'),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CleanLightActionCard extends StatelessWidget {
  final VoidCallback onTap;
  final String imageAsset;
  final bool softBlendEdges;
  final Alignment imageAlignment;
  final String title;
  final String subtitle;
  final String buttonLabel;

  const _CleanLightActionCard({
    required this.onTap,
    required this.imageAsset,
    required this.softBlendEdges,
    required this.imageAlignment,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
  });

  @override
  Widget build(BuildContext context) {
    final Widget imageWidget = Image.asset(
      imageAsset,
      height: 92,
      width: double.infinity,
      fit: softBlendEdges ? BoxFit.cover : BoxFit.contain,
      alignment: imageAlignment,
    );

    return Material(
      color: const Color(0xFFF0F7FF),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 222,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFCBE2FF), width: 1.1),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12007AFF),
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Free-standing person visual (zero circle border)
              SizedBox(
                height: 92,
                width: double.infinity,
                child: softBlendEdges
                    ? ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black,
                            Colors.black,
                            Colors.transparent,
                          ],
                          stops: [0.0, 0.14, 0.78, 1.0],
                        ).createShader(bounds),
                        blendMode: BlendMode.dstIn,
                        child: imageWidget,
                      )
                    : imageWidget,
              ),
              Column(
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF0F294A),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF476282),
                      fontSize: 10.2,
                      fontWeight: FontWeight.w500,
                      height: 1.28,
                    ),
                  ),
                ],
              ),
              // Vendor App blue pill CTA button (#007AFF)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7.5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF007AFF),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      buttonLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.north_east_rounded,
                      color: Colors.white,
                      size: 13,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Trust banner matching the bottom strip of the approved Hipro Home mockup.
class HiproTrustBanner extends StatelessWidget {
  final String city;

  const HiproTrustBanner({super.key, required this.city});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (context, _, _) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F3FF),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEDE9FE)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Color(0xFFEDE9FE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
                  color: Color(0xFF7C3AED),
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppTranslations.trustBanner(city),
                  style: const TextStyle(
                    color: Color(0xFF4C1D95),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
