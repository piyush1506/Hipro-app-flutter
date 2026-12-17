import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../platform/data/platform_api_service.dart';
import '../platform/models/platform_category_model.dart';
import '../platform/screens/ecommerce_module_screen.dart';
import 'main_nav_screen.dart';

/// Floating capsule anchored above the bottom bar showing only the top-level
/// platform categories (Hipro, FreshInBasket, Adventure) without sub-details.
class MoreCategoriesCapsule extends StatefulWidget {
  const MoreCategoriesCapsule({
    super.key,
    required this.rootContext,
    required this.onSwitchTab,
  });

  final BuildContext rootContext;
  final ValueChanged<int> onSwitchTab;

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<int> onSwitchTab,
  }) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close categories',
      barrierColor: Colors.black.withValues(alpha: 0.22),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogCtx, _, _) {
        return SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 64, 12, bottomInset + 74),
              child: Material(
                color: Colors.transparent,
                child: MoreCategoriesCapsule(
                  rootContext: context,
                  onSwitchTab: onSwitchTab,
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.14),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  State<MoreCategoriesCapsule> createState() => _MoreCategoriesCapsuleState();
}

class _MoreCategoriesCapsuleState extends State<MoreCategoriesCapsule> {
  static List<PlatformCategory> _cachedCategories = [];

  late List<PlatformCategory> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final fetched = await PlatformApiService().fetchCategories();
      final filtered = fetched
          .where((c) => c.slug.toLowerCase() != 'fashion_basket')
          .toList();
      if (!mounted || filtered.isEmpty) return;
      _cachedCategories = filtered;
      setState(() => _categories = filtered);
    } catch (_) {
      // Categories remain empty on network failure; UI shows empty state.
    }
  }

  IconData _iconForCategory(PlatformCategory cat) {
    final slug = cat.slug.trim().toLowerCase();
    final mod = cat.moduleType.trim().toLowerCase();
    if (slug == 'hipro' || mod == 'service_booking') {
      return Icons.home_repair_service_outlined;
    }
    if (slug == 'freshinbasket' || slug == 'grocery' || mod == 'ecommerce') {
      return Icons.shopping_basket_outlined;
    }
    if (slug == 'adventure' || mod == 'experience_booking') {
      return Icons.paragliding_outlined;
    }
    return Icons.category_outlined;
  }

  void _openCategory(PlatformCategory cat) {
    Navigator.of(context).pop();
    final slug = cat.slug.trim().toLowerCase();
    final modType = cat.moduleType.trim().toLowerCase();

    if (slug == 'hipro' || modType == 'service_booking') {
      widget.onSwitchTab(1);
      return;
    }
    if (slug == 'adventure' || modType == 'experience_booking') {
      MainNavScreen.switchToAdventure(widget.rootContext);
      return;
    }

    Navigator.of(widget.rootContext).push(
      MaterialPageRoute(
        builder: (_) => EcommerceModuleScreen(
          categorySlug: cat.slug,
          categoryTitle: cat.name,
          themeColor: cat.parsedThemeColor(
            fallback: const Color(0xFF059669),
          ),
        ),
      ),
    );
  }

  Widget _buildLeading(PlatformCategory cat, Color accent) {
    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: cat.effectiveImageUrl,
        width: 20,
        height: 20,
        fit: BoxFit.cover,
        placeholder: (_, _) => Container(
          width: 20,
          height: 20,
          color: const Color(0xFFE2E8F0),
        ),
        errorWidget: (_, _, _) => Icon(
          _iconForCategory(cat),
          size: 16,
          color: accent,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: _categories.map((cat) {
          final accent = cat.parsedThemeColor();
          return Material(
            color: const Color(0xFFF8FAFC),
            shape: const StadiumBorder(
              side: BorderSide(color: Color(0xFFE2E8F0)),
            ),
            child: InkWell(
              onTap: () => _openCategory(cat),
              customBorder: const StadiumBorder(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLeading(cat, accent),
                    const SizedBox(width: 6),
                    Text(
                      cat.name,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
