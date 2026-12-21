import 'package:flutter/material.dart';

/// Matches the HTML prototype hero header:
/// "Hi, Welcome to Hipro" + "Your Home, Our Expertise" with right-aligned faded hero.png.
class HiproHomeHeroHeader extends StatelessWidget {
  const HiproHomeHeroHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(4, 2, 0, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hi, Welcome to Hipro',
            style: TextStyle(
              color: Color(0xFF0B1740),
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Your trusted home service partner',
            style: TextStyle(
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
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            letterSpacing: -0.4,
                            color: Color(0xFF0B1740),
                          ),
                          children: [
                            TextSpan(text: 'Your Home,\n'),
                            TextSpan(
                              text: 'Our Expertise',
                              style: TextStyle(color: Color(0xFF0866F5)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Professional construction &\nmaintenance services',
                        style: TextStyle(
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
  }
}

/// Matches the HTML prototype's two side-by-side `.big` action cards:
/// - Left (`.big.on`): Blue #0866f5 card with worker.png
/// - Right (`.big.lg`): Soft green #e6f6ea card with inspector.png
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
    return Row(
      children: [
        // Left: Book a Service (.big.on)
        Expanded(
          child: GestureDetector(
            onTap: onExploreServices,
            child: Container(
              height: 196,
              decoration: BoxDecoration(
                color: const Color(0xFF0866F5),
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x260866F5),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned(
                    bottom: -14,
                    right: -14,
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFFEF08A), Color(0xFFFACC15)],
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.construction_rounded,
                            color: Color(0xFF854D0E),
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('⚡', style: TextStyle(fontSize: 13)),
                        const SizedBox(height: 6),
                        const Text(
                          'Book a Service →',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Know what you need?\nBook directly.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.92),
                            fontSize: 11.2,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        // Right: Inspection & Quote (.big.lg)
        Expanded(
          child: GestureDetector(
            onTap: onRequestInspection,
            child: Container(
              height: 196,
              decoration: BoxDecoration(
                color: const Color(0xFFE6F6EA),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD0EBD7)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Positioned(
                    bottom: -14,
                    right: -14,
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFBBF7D0), Color(0xFF22C55E)],
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2.5),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x2616A34A),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.engineering_rounded,
                            color: Color(0xFF14532D),
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('🛡️', style: TextStyle(fontSize: 13)),
                        const SizedBox(height: 6),
                        const Text(
                          'Inspection & Quote →',
                          style: TextStyle(
                            color: Color(0xFF0B1740),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Not sure? Let our expert inspect and guide you.',
                          style: TextStyle(
                            color: Color(0xFF334155),
                            fontSize: 11.2,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Trust banner matching the bottom strip of the approved Hipro Home mockup.
class HiproTrustBanner extends StatelessWidget {
  final String city;

  const HiproTrustBanner({super.key, required this.city});

  @override
  Widget build(BuildContext context) {
    final displayCity = city.trim().isEmpty ? 'your city' : city.trim();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCFCE7)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: Color(0xFFDCFCE7),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: Color(0xFF16A34A),
              size: 16,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Trusted by Hundreds of Happy Customers in $displayCity • Quality Work • Transparent Process',
              style: const TextStyle(
                color: Color(0xFF14532D),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
