import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/app_translations.dart';
import '../../core/widgets/app_drawer.dart';
import '../district/screens/district_hub_screen.dart';
import '../district/screens/ent_my_bookings_screen.dart';
import '../home/screens/home_screen.dart';
import '../platform/screens/ecommerce_module_screen.dart';
import '../platform/screens/freshinbasket_orders_screen.dart';
import '../platform/screens/freshinbasket_profile_screen.dart';
import '../profile/screens/profile_screen.dart';
import '../quotations/screens/quotation_screen.dart';
import '../services/screens/service_screen.dart';

/// Single, simple app shell.
///
/// All top-level destinations live in one bottom bar:
/// Home, Services, Bookings and Profile. Adventures and FreshInBasket are
/// opened as normal pages, so users never have to discover a hidden mode.
class MainNavScreen extends StatefulWidget {
  const MainNavScreen({
    super.key,
    this.initialTab = 0,
    this.initialSection = 0,
  });

  final int initialTab;
  final int initialSection;

  static void switchTab(BuildContext context, int tabIndex, {int? section}) {
    final state = context.findAncestorStateOfType<_MainNavScreenState>();
    state?.setTab(tabIndex, section: section);
  }

  /// Switches the active top-level platform category ('hipro', 'freshinbasket', 'adventure')
  /// in place on the Home tab without hiding the bottom navigation bar.
  static void switchPlatformMode(BuildContext context, String mode) {
    final state = context.findAncestorStateOfType<_MainNavScreenState>();
    if (state != null) {
      state.setPlatformMode(mode);
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// Opens Adventures smoothly in-place on Home when inside MainNavScreen,
  /// or pushes the full Adventure Hub / Bookings screen when requested.
  static void switchToAdventure(BuildContext context, {int tabIndex = 0}) {
    if (tabIndex == 2) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const EntMyBookingsScreen()),
      );
      return;
    }
    final state = context.findAncestorStateOfType<_MainNavScreenState>();
    if (state != null) {
      state.setPlatformMode('adventure');
      return;
    }
    if (ModalRoute.of(context)?.settings.name == 'adventure_hub') {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'adventure_hub'),
        builder: (_) => const DistrictHubScreen(),
      ),
    );
  }

  @override
  State<MainNavScreen> createState() => _MainNavScreenState();
}

class _MainNavScreenState extends State<MainNavScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _currentIndex = 0;

  late final ValueNotifier<int> _bookingsSectionNotifier;
  late final ValueNotifier<String> _platformModeNotifier;
  late final Widget _homeScreen;
  late final List<Widget> _hiproSecondaryScreens;
  late final List<Widget> _freshSecondaryScreens;
  late final List<Widget> _adventureSecondaryScreens;

  String _activePlatformMode = 'hipro';

  /// Tabs that have been opened at least once. IndexedStack builds every
  /// child eagerly, so without this the Services/Bookings/Profile screens
  /// (and their API calls) all load at app open instead of on first tap.
  final Set<int> _visitedTabs = <int>{};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab.clamp(0, 3);
    _visitedTabs.add(_currentIndex);
    _bookingsSectionNotifier = ValueNotifier<int>(
      widget.initialSection.clamp(0, 2),
    );
    _platformModeNotifier = ValueNotifier<String>('hipro');
    _platformModeNotifier.addListener(_onPlatformModeUpdated);

    void openDrawer() => _scaffoldKey.currentState?.openDrawer();

    _homeScreen = HomeScreen(
      onOpenDrawer: openDrawer,
      onSwitchTab: setTab,
      platformModeNotifier: _platformModeNotifier,
    );

    _hiproSecondaryScreens = [
      ServicesScreen(onOpenDrawer: openDrawer),
      QuotationScreen(
        initialSection: widget.initialSection.clamp(0, 2),
        sectionNotifier: _bookingsSectionNotifier,
        onOpenDrawer: openDrawer,
      ),
      ProfileScreen(onSwitchTab: setTab, onOpenDrawer: openDrawer),
    ];

    _freshSecondaryScreens = [
      EcommerceModuleScreen(
        categorySlug: 'freshinbasket',
        categoryTitle: 'FreshInBasket',
        themeColor: const Color(0xFF15803D),
        isRootTab: true,
        onOpenDrawer: openDrawer,
      ),
      FreshInBasketOrdersScreen(
        themeColor: const Color(0xFF15803D),
        isRootTab: true,
        onOpenDrawer: openDrawer,
      ),
      FreshInBasketProfileScreen(
        themeColor: const Color(0xFF15803D),
        isRootTab: true,
        onOpenDrawer: openDrawer,
      ),
    ];

    _adventureSecondaryScreens = [
      DistrictHubScreen(isRootTab: true, onOpenDrawer: openDrawer),
      EntMyBookingsScreen(isRootTab: true, onOpenDrawer: openDrawer),
      ProfileScreen(onSwitchTab: setTab, onOpenDrawer: openDrawer),
    ];
  }

  void _onPlatformModeUpdated() {
    final next = _platformModeNotifier.value;
    if (mounted && next != _activePlatformMode) {
      setState(() {
        _activePlatformMode = next;
        // Secondary screens belong to the previous mode: rebuild lazily again.
        _visitedTabs
          ..clear()
          ..add(_currentIndex.clamp(0, 3));
      });
    }
  }

  @override
  void dispose() {
    _platformModeNotifier.removeListener(_onPlatformModeUpdated);
    _bookingsSectionNotifier.dispose();
    _platformModeNotifier.dispose();
    super.dispose();
  }

  void setPlatformMode(String mode) {
    _platformModeNotifier.value = mode;
    setState(() {
      _activePlatformMode = mode;
      _currentIndex = 0;
      _visitedTabs
        ..clear()
        ..add(0);
    });
  }

  List<Widget> get _currentScreens {
    switch (_activePlatformMode) {
      case 'freshinbasket':
        return [_homeScreen, ..._freshSecondaryScreens];
      case 'adventure':
        return [_homeScreen, ..._adventureSecondaryScreens];
      case 'hipro':
      default:
        return [_homeScreen, ..._hiproSecondaryScreens];
    }
  }

  List<_NavigationItem> get _currentItems {
    switch (_activePlatformMode) {
      case 'freshinbasket':
        return _freshItems;
      case 'adventure':
        return _adventureItems;
      case 'hipro':
      default:
        return _hiproItems;
    }
  }

  Color get _activeThemeColor {
    switch (_activePlatformMode) {
      case 'freshinbasket':
        return const Color(0xFF15803D);
      case 'adventure':
        return const Color(0xFFEA580C);
      case 'hipro':
      default:
        return const Color(0xFF3B82F6);
    }
  }

  @override
  void didUpdateWidget(MainNavScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTab != oldWidget.initialTab ||
        widget.initialSection != oldWidget.initialSection) {
      setTab(widget.initialTab, section: widget.initialSection);
    }
  }

  void setTab(int index, {int? section}) {
    final targetIndex = index.clamp(0, 3);
    if (targetIndex == 2 && section != null) {
      _bookingsSectionNotifier.value = section.clamp(0, 2);
    }
    if (_currentIndex == targetIndex) return;
    setState(() {
      _currentIndex = targetIndex;
      _visitedTabs.add(targetIndex);
    });
  }

  static const List<_NavigationItem> _hiproItems = [
    _NavigationItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavigationItem(
      label: 'Services',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
    ),
    _NavigationItem(
      label: 'Bookings',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
    ),
    _NavigationItem(
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  static const List<_NavigationItem> _freshItems = [
    _NavigationItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavigationItem(
      label: 'Store',
      icon: Icons.storefront_outlined,
      selectedIcon: Icons.storefront_rounded,
    ),
    _NavigationItem(
      label: 'Orders',
      icon: Icons.local_shipping_outlined,
      selectedIcon: Icons.local_shipping_rounded,
    ),
    _NavigationItem(
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  static const List<_NavigationItem> _adventureItems = [
    _NavigationItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavigationItem(
      label: 'Explore',
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore_rounded,
    ),
    _NavigationItem(
      label: 'Passes',
      icon: Icons.confirmation_number_outlined,
      selectedIcon: Icons.confirmation_number_rounded,
    ),
    _NavigationItem(
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (context, _, _) {
        final themeColor = _activeThemeColor;
        final items = _currentItems;
        final screens = _currentScreens;

        return PopScope(
          canPop: _currentIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_currentIndex != 0) {
              setTab(0);
            }
          },
          child: Scaffold(
            key: _scaffoldKey,
            drawer: AppDrawer(onSelectTab: setTab),
            body: IndexedStack(
              index: _currentIndex.clamp(0, screens.length - 1),
              // Only tabs the user has actually opened are built; once visited a
              // tab stays alive in the stack, so its state is preserved.
              children: List<Widget>.generate(
                screens.length,
                (i) => _visitedTabs.contains(i)
                    ? screens[i]
                    : const SizedBox.shrink(),
              ),
            ),
            backgroundColor: const Color(0xFFF8FAFC),
            bottomNavigationBar: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
                ),
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 62,
                  child: Row(
                    children: List.generate(items.length, (index) {
                      final item = items[index];
                      return Expanded(
                        child: _ModernNavigationItem(
                          key: ValueKey(
                            'nav_tab_${_activePlatformMode}_${item.label.toLowerCase()}',
                          ),
                          item: item,
                          selected: index == _currentIndex,
                          activeColor: themeColor,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setTab(index);
                          },
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ModernNavigationItem extends StatefulWidget {
  const _ModernNavigationItem({
    super.key,
    required this.item,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final _NavigationItem item;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  State<_ModernNavigationItem> createState() => _ModernNavigationItemState();
}

class _ModernNavigationItemState extends State<_ModernNavigationItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _scaleAnim = Tween<double>(
      begin: 1.0,
      end: 0.85,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const inactiveColor = Color(0xFF64748B);

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _controller.forward(),
        onTapUp: (_) {
          _controller.reverse();
          widget.onTap();
        },
        onTapCancel: () => _controller.reverse(),
        child: ScaleTransition(
          scale: _scaleAnim,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: widget.selected
                    ? widget.activeColor.withValues(alpha: 0.10)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      widget.selected
                          ? widget.item.selectedIcon
                          : widget.item.icon,
                      key: ValueKey(widget.selected),
                      size: 21,
                      color: widget.selected
                          ? widget.activeColor
                          : inactiveColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    AppTranslations.tr(widget.item.label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: widget.selected
                          ? widget.activeColor
                          : inactiveColor,
                      fontSize: 10.5,
                      fontWeight: widget.selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      letterSpacing: -0.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavigationItem {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
