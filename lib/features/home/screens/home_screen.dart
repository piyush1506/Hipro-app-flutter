import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shimmer/shimmer.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/i18n/app_translations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/user_session.dart';
import '../../../core/widgets/promo_slider.dart';
import '../../../main.dart';
import '../../inspections/models/request_model.dart';
import '../../navigation/main_nav_screen.dart';
import '../../offers/models/offer_model.dart';
import '../../quotations/models/quotation_model.dart';
import '../../quotations/screens/quotation_details_screen.dart';
import '../../quotations/screens/quotation_screen.dart';
import '../../district/data/ent_api_service.dart';
import '../../district/models/adventure_category_model.dart';
import '../../district/models/experience_model.dart';
import '../../district/screens/experience_details_screen.dart';
import '../../district/widgets/adventure_card_image_carousel.dart';
import '../../platform/data/freshinbasket_api_service.dart';
import '../../platform/data/platform_api_service.dart';
import '../../platform/models/ecommerce_product_model.dart';
import '../../platform/models/platform_category_model.dart';
import '../../services/models/service_model.dart';
import '../../services/screens/create_inspection_screen.dart';
import '../../services/widgets/service_subservices_sheet.dart';
import '../widgets/hipro_home_hero_cards.dart';
import '../../platform/screens/ecommerce_module_screen.dart';
import '../../platform/screens/freshinbasket_checkout_screen.dart';
import '../../platform/screens/freshinbasket_product_detail_screen.dart';
import '../data/service_api_service.dart';
import '../models/slide_model.dart';
import '../../../core/widgets/city_selection_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onOpenDrawer,
    this.onSwitchTab,
    this.platformModeNotifier,
  });

  final VoidCallback? onOpenDrawer;
  final ValueChanged<int>? onSwitchTab;
  final ValueNotifier<String>? platformModeNotifier;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  String _searchQuery = '';
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  Timer? _searchDebounceTimer;
  DateTime _lastResumeSync = DateTime.fromMillisecondsSinceEpoch(0);
  late Future<List<ServiceItem>> _servicesFuture;
  late Future<List<SlideItem>> _slidesFuture;
  late Future<List<SlideItem>> _adventureSlidesFuture;
  late Future<List<SlideItem>> _fibSlidesFuture;
  late Future<List<OfferItem>> _offersFuture;
  // FreshInBasket/Adventure payloads load only when that mode is first shown,
  // not at cold start in the default Hipro mode.
  bool _fibDataLoadStarted = false;
  bool _adventureDataLoadStarted = false;
  List<PlatformCategory> _platformCategories = const [];
  List<EcommerceProduct> _fibProducts = FreshInBasketApiService.cachedProducts;
  // Dynamic FreshInBasket home sections (section -> categories -> products).
  List<FibHomeSection> _fibSections = const [];
  String _selectedFibCategory = 'All';
  List<String> _fibCategories = const ['All'];
  final Map<String, double> _fibCartQuantities = {};
  List<ExperienceItem> _adventureExperiences = EntApiService.cachedExperiences;
  List<AdventureCategory> _adventureCategories = const [];
  String _selectedAdvCategory = 'All';
  final ServiceApiService _apiService = ServiceApiService(ApiClient());
  bool _isServicesExpanded = true;
  String _activePlatformMode =
      'hipro'; // 'hipro' | 'freshinbasket' | 'adventure'
  String? _dismissedQuotationId;
  List<ServiceItem> _loadedServices = [];

  // Super-App Unified Search State
  String _selectedSearchFilter = 'All';
  int _searchPlaceholderIndex = 0;
  Timer? _searchPlaceholderTimer;

  List<String> get _searchPlaceholders {
    switch (_activePlatformMode) {
      case 'freshinbasket':
        final hints = _fibProducts
            .take(3)
            .map((p) => AppTranslations.searchHint(p.name))
            .toList();
        hints.add(
          AppTranslations.tr('Search fresh vegetables, fruits & dairy...'),
        );
        return hints;
      case 'adventure':
        final hints = _adventureExperiences
            .take(3)
            .map((e) => AppTranslations.searchHint(e.title))
            .toList();
        hints.add(
          AppTranslations.tr('Search safaris, camping & local adventures...'),
        );
        return hints;
      case 'hipro':
      default:
        final hints = _loadedServices
            .take(3)
            .map(
              (s) => AppTranslations.searchHint(
                AppTranslations.serviceTitle(s.name, s.titleHi),
              ),
            )
            .toList();
        hints.add(
          AppTranslations.tr('Search repairs, waterproofing & services...'),
        );
        return hints;
    }
  }

  Future<List<ServiceItem>> _fetchServices({bool forceRefresh = true}) {
    final currentCity = UserSession().selectedCity;
    return _apiService.fetchServices(
      city: currentCity,
      forceRefresh: forceRefresh,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode();
    final currentCity = UserSession().selectedCity;
    _servicesFuture = _fetchServices(forceRefresh: true);
    _slidesFuture = _apiService.fetchSlides(
      section: 'services',
      city: currentCity,
      forceRefresh: true,
    );
    _offersFuture = _apiService.fetchOffers(
      section: 'services',
      city: currentCity,
      forceRefresh: true,
    );
    _activePlatformMode = widget.platformModeNotifier?.value ?? 'hipro';
    _ensurePlatformModeDataLoaded(_activePlatformMode);
    _loadPlatformCategories();
    widget.platformModeNotifier?.addListener(_onPlatformModeChanged);
    UserSession().selectedCityNotifier.addListener(_onCityChanged);

    // Rotating search bar placeholder timer (Smooth 2.8s interval)
    _searchPlaceholderTimer = Timer.periodic(
      const Duration(milliseconds: 2800),
      (timer) {
        if (mounted && _searchQuery.isEmpty) {
          setState(() {
            _searchPlaceholderIndex =
                (_searchPlaceholderIndex + 1) % _searchPlaceholders.length;
          });
        }
      },
    );

    // Fetch user background records after first frame paints to ensure 0ms launch
    if (UserSession().isLoggedIn) {
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        appState.fetchRequests();
        appState.fetchQuotations();
        appState.fetchNotifications();
        appState.fetchDirectBookings();
      });
    }
  }

  /// Starts the one-time FreshInBasket/Adventure loads the first time that
  /// mode becomes active. Their `late` slide futures are assigned here,
  /// before the mode switch rebuilds the section that reads them.
  void _ensurePlatformModeDataLoaded(String mode) {
    if (mode == 'freshinbasket' && !_fibDataLoadStarted) {
      _fibDataLoadStarted = true;
      _fibSlidesFuture = _fetchFreshInBasketSlides(forceRefresh: true);
      _loadFreshInBasketProducts();
      _loadFreshInBasketSections();
    } else if (mode == 'adventure' && !_adventureDataLoadStarted) {
      _adventureDataLoadStarted = true;
      _adventureSlidesFuture = _apiService.fetchSlides(
        section: 'adventure',
        city: UserSession().selectedCity,
        forceRefresh: true,
      );
      _loadAdventureExperiences();
    }
  }

  void _onPlatformModeChanged() {
    final next = widget.platformModeNotifier?.value ?? 'hipro';
    if (!mounted) return;
    // Unconditional (idempotent): _selectPlatformMode has already assigned
    // _activePlatformMode by the time this listener fires, so guarding the
    // load behind `next != _activePlatformMode` would never trigger it for
    // the in-home switcher and the FIB/Adventure sections stayed blank.
    _ensurePlatformModeDataLoaded(next);
    if (next != _activePlatformMode) {
      setState(() {
        _activePlatformMode = next;
        _searchPlaceholderIndex = 0;
      });
    }
  }

  void _selectPlatformMode(String mode) {
    if (_activePlatformMode == mode) return;
    // Load FIB/Adventure data before the rebuild below reads their futures
    // (also covers the standalone case where no notifier listener fires).
    _ensurePlatformModeDataLoaded(mode);
    setState(() {
      _activePlatformMode = mode;
      _searchPlaceholderIndex = 0;
    });
    if (widget.platformModeNotifier != null &&
        widget.platformModeNotifier!.value != mode) {
      widget.platformModeNotifier!.value = mode;
    }
  }

  void _onCityChanged() {
    if (mounted) {
      _reloadServices(refreshSlides: true);
      if (UserSession().isLoggedIn) {
        appState.fetchRequests();
        appState.fetchDirectBookings();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final now = DateTime.now();
      if (now.difference(_lastResumeSync).inSeconds >= 2) {
        _lastResumeSync = now;
        _reloadServices(refreshSlides: true);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.platformModeNotifier?.removeListener(_onPlatformModeChanged);
    _searchDebounceTimer?.cancel();
    _searchPlaceholderTimer?.cancel();
    _searchFocusNode.dispose();
    UserSession().selectedCityNotifier.removeListener(_onCityChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _reloadServices({bool refreshSlides = false}) {
    final currentCity = UserSession().selectedCity;
    setState(() {
      _servicesFuture = _fetchServices(forceRefresh: true);
      if (refreshSlides) {
        _slidesFuture = _apiService.fetchSlides(
          section: 'services',
          city: currentCity,
          forceRefresh: true,
        );
        if (_adventureDataLoadStarted) {
          _adventureSlidesFuture = _apiService.fetchSlides(
            section: 'adventure',
            city: currentCity,
            forceRefresh: true,
          );
        }
        if (_fibDataLoadStarted) {
          _fibSlidesFuture = _fetchFreshInBasketSlides(forceRefresh: true);
        }
      }
      _offersFuture = _apiService.fetchOffers(
        section: 'services',
        city: currentCity,
        forceRefresh: true,
      );
    });
    _loadPlatformCategories();
    if (_fibDataLoadStarted) _loadFreshInBasketProducts();
    if (_fibDataLoadStarted) _loadFreshInBasketSections();
    if (_adventureDataLoadStarted) _loadAdventureExperiences();
  }

  Future<List<SlideItem>> _fetchFreshInBasketSlides({
    bool forceRefresh = false,
  }) async {
    final allSlides = <SlideItem>[];
    final seenUrls = <String>{};
    final currentCity = UserSession().selectedCity;

    // Prioritize slides directly from the FreshInBasket API.
    try {
      final homeSlides = await PlatformApiService()
          .fetchFreshInBasketHomeSlides();
      for (final slide in homeSlides) {
        final img = (slide['imageUrl'] ?? slide['image_url'] ?? '')
            .toString()
            .trim();
        if (img.isEmpty) continue;
        if (seenUrls.contains(img)) continue;
        seenUrls.add(img);
        allSlides.add(
          SlideItem(
            id: 'fib_home_${slide['id'] ?? slide['_id'] ?? allSlides.length}',
            title: (slide['title'] ?? '').toString(),
            subtitle: (slide['subtitle'] ?? '').toString(),
            imageUrl: img,
            targetRoute:
                (slide['targetRoute'] ?? slide['route'] ?? 'freshinbasket')
                    .toString(),
            section: 'freshinbasket',
          ),
        );
      }
    } catch (_) {}

    // Fallback to Hipro backend slides only if FreshInBasket API returned none.
    if (allSlides.isEmpty) {
      try {
        final slides = await _apiService.fetchSlides(
          section: 'freshinbasket',
          city: currentCity,
          forceRefresh: forceRefresh,
        );
        for (final s in slides) {
          final img = s.resolvedImageUrl.trim();
          if (img.isNotEmpty) seenUrls.add(img);
          allSlides.add(s);
        }
      } catch (_) {}
    }
    return allSlides;
  }

  Future<void> _loadPlatformCategories() async {
    try {
      final cats = await PlatformApiService().fetchCategories();
      final filtered = cats
          .where((c) => c.slug.toLowerCase() != 'fashion_basket')
          .toList();
      if (mounted) {
        setState(() {
          if (filtered.isNotEmpty) _platformCategories = filtered;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadFreshInBasketSections() async {
    try {
      final sections = await PlatformApiService()
          .fetchFreshInBasketHomeSections();
      if (mounted && sections.isNotEmpty) {
        setState(() => _fibSections = sections);
      }
    } catch (_) {}
  }

  Future<void> _loadFreshInBasketProducts() async {
    try {
      final fibApi = FreshInBasketApiService();
      var products = await fibApi.fetchProducts();
      var categories = <String>[];
      try {
        categories = await fibApi.fetchCategoryNames();
      } catch (_) {}

      if (products.isEmpty) {
        final feed = await PlatformApiService().fetchCategoryFeed(
          'freshinbasket',
        );
        if (feed != null && feed.products.isNotEmpty) {
          products = feed.products;
          if (categories.isEmpty && feed.tags.isNotEmpty) {
            categories = feed.tags
                .where((t) => t.toLowerCase() != 'all')
                .toList();
          }
        }
      }

      if (categories.isEmpty && products.isNotEmpty) {
        categories = products
            .map((p) => p.category.trim())
            .where((c) => c.isNotEmpty)
            .toSet()
            .toList();
      }

      final nextCats = <String>['All', ...categories.toSet()];
      if (mounted) {
        setState(() {
          if (products.isNotEmpty) _fibProducts = products;
          if (nextCats.length > 1) _fibCategories = nextCats;
          if (!_fibCategories.contains(_selectedFibCategory)) {
            _selectedFibCategory = 'All';
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _loadAdventureExperiences() async {
    try {
      final entApi = EntApiService();
      final currentCity = UserSession().selectedCity;
      final results = await Future.wait([
        entApi.fetchExperiences(city: currentCity),
        entApi.fetchDynamicCategories(city: currentCity),
      ]);
      var exps = results[0] as List<ExperienceItem>;
      final cats = results[1] as List<AdventureCategory>;
      // Adventures are destination-based: if the selected city has none,
      // fall back to all cities instead of leaving the section blank.
      if (exps.isEmpty && currentCity.toLowerCase() != 'all') {
        exps = await entApi.fetchExperiences();
      }
      if (mounted) {
        setState(() {
          // Never wipe previously shown adventures with an empty response.
          if (exps.isNotEmpty) _adventureExperiences = exps;
          if (cats.isNotEmpty) _adventureCategories = cats;
        });
      }
    } catch (_) {}
  }

  static bool _isVegetableProduct(String name) {
    final lower = name.toLowerCase();
    const vegKeywords = [
      'tomato',
      'potato',
      'onion',
      'spinach',
      'palak',
      'chilli',
      'chili',
      'mirch',
      'coriander',
      'dhaniya',
      'kheera',
      'cucumber',
      'cauliflower',
      'gobi',
      'gobhi',
      'cabbage',
      'patta',
      'bhindi',
      'lady finger',
      'okra',
      'pea',
      'peas',
      'matar',
      'capsicum',
      'shimla',
      'carrot',
      'gajar',
      'ginger',
      'adrak',
      'garlic',
      'lehsun',
      'methi',
      'fenugreek',
      'lauki',
      'gourd',
      'brinjal',
      'baingan',
      'eggplant',
      'radish',
      'mooli',
      'beetroot',
      'chukandar',
      'lemon',
      'nimbu',
      'mushroom',
      'broccoli',
      'beans',
      'vegetable',
      'veggie',
    ];
    return vegKeywords.any((k) => lower.contains(k));
  }

  static bool _isFruitProduct(String name) {
    final lower = name.toLowerCase();
    const fruitKeywords = [
      'apple',
      'banana',
      'orange',
      'mango',
      'grape',
      'grapes',
      'pomegranate',
      'anar',
      'papaya',
      'guava',
      'amrood',
      'watermelon',
      'tarbooj',
      'muskmelon',
      'kharbuja',
      'pineapple',
      'kiwi',
      'strawberry',
      'fruit',
      'chikoo',
      'sapota',
      'pear',
      'nashpati',
      'plum',
      'peach',
      'cherry',
    ];
    return fruitKeywords.any((k) => lower.contains(k));
  }

  Color get _activeBrandColor {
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

  List<Color> get _activeBrandGradient {
    switch (_activePlatformMode) {
      case 'freshinbasket':
        return const [Color(0xFF166534), Color(0xFF15803D)];
      case 'adventure':
        return const [Color(0xFFF97316), Color(0xFFEA580C)];
      case 'hipro':
      default:
        return const [Color(0xFF3B82F6), Color(0xFF60A5FA)];
    }
  }

  String get _activeBrandSubtitle {
    switch (_activePlatformMode) {
      case 'freshinbasket':
        return AppTranslations.tr('Farm-fresh fruits, veggies & groceries');
      case 'adventure':
        return AppTranslations.tr('Curated safaris, camping & local trips');
      case 'hipro':
      default:
        return AppTranslations.tr('Home repairs, waterproofing & construction');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (context, _, _) => _buildLocalizedHome(context),
    );
  }

  Widget _buildLocalizedHome(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () async {
              _reloadServices(refreshSlides: true);
              await Future.wait([
                _servicesFuture,
                _slidesFuture,
                _offersFuture,
                appState.fetchRequests(),
                appState.fetchQuotations(),
                appState.fetchNotifications(),
              ]);
            },
            color: _activeBrandColor,
            backgroundColor: Colors.white,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Branded Top Header Zone (Flipkart-inspired clarity & energy)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _activeBrandGradient,
                      ),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(24),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _activeBrandColor.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Top Header: User Profile Avatar & Name + Location Dropdown
                            _buildHindustanHeader(context),

                            const SizedBox(height: 12),

                            // 2. Search Bar: Crisp white search bar over branded header
                            _buildEnhancedSearchBar(),

                            const SizedBox(height: 12),

                            // 3. Clear 3-Category Switcher with plain-English subtitles
                            _buildPlatformModeSwitcher(),
                          ],
                        ),
                      ),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Quotation Received Alert Card on Home Page (if any)
                        ListenableBuilder(
                          listenable: appState,
                          builder: (context, _) {
                            final latestQuote = appState.latestPendingQuotation;
                            if (latestQuote == null ||
                                latestQuote.id == _dismissedQuotationId) {
                              return const SizedBox.shrink();
                            }
                            final hasMatchingRequest = appState.requests.any(
                              (r) =>
                                  r.id == latestQuote.requestId ||
                                  r.requestNumber == latestQuote.requestId ||
                                  r.requestNumber == latestQuote.quoteNumber,
                            );
                            if (!hasMatchingRequest) {
                              return const SizedBox.shrink();
                            }
                            return _buildQuotationReceivedAlertCard(
                              latestQuote,
                            );
                          },
                        ),

                        if (_activePlatformMode == 'hipro' &&
                            _searchQuery.trim().isEmpty) ...[
                          // 1. Dynamic Hero Banner (admin slides) at top
                          _buildHeroBanner(context),
                          HiproHomeActionCards(
                            onExploreServices: () {
                              widget.onSwitchTab?.call(1);
                            },
                            onRequestInspection: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const CreateInspectionScreen(),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          HiproTrustBanner(city: UserSession().selectedCity),
                          const SizedBox(height: 16),
                        ],

                        // 4. Services Search Results or Directory
                        FutureBuilder<List<ServiceItem>>(
                          future: _servicesFuture,
                          initialData: ServiceApiService.getCachedServices(
                            UserSession().selectedCity,
                          ),
                          builder: (context, snapshot) {
                            final rawAll = snapshot.data ?? [];
                            if (snapshot.connectionState ==
                                    ConnectionState.waiting &&
                                rawAll.isEmpty) {
                              return _buildServicesShimmer();
                            }

                            if (snapshot.hasError && rawAll.isEmpty) {
                              return Container(
                                padding: const EdgeInsets.all(16),
                                margin: const EdgeInsets.only(bottom: 20),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.info_outline,
                                      color: Colors.orange,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        AppTranslations.tr(
                                          'Could not load services from backend',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _reloadServices,
                                      child: Text(AppTranslations.tr('Retry')),
                                    ),
                                  ],
                                ),
                              );
                            }

                            _loadedServices = rawAll;
                            final allServices = rawAll.where((s) {
                              final lower = s.name.toLowerCase();
                              return !lower.contains('adventure') &&
                                  !lower.contains('entertainment') &&
                                  !lower.contains('district');
                            }).toList();

                            if (_searchQuery.isNotEmpty) {
                              return _buildUnifiedSearchResultsSection(
                                allServices,
                              );
                            }

                            return AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: _activePlatformMode == 'freshinbasket'
                                  ? KeyedSubtree(
                                      key: const ValueKey('mode_freshinbasket'),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _buildCategorySlidesBanner(
                                            _fibSlidesFuture,
                                          ),
                                          _buildHomeFreshInBasketSection(
                                            context,
                                          ),
                                        ],
                                      ),
                                    )
                                  : _activePlatformMode == 'adventure'
                                  ? KeyedSubtree(
                                      key: const ValueKey('mode_adventure'),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _buildCategorySlidesBanner(
                                            _adventureSlidesFuture,
                                          ),
                                          _buildHomeAdventuresSection(context),
                                        ],
                                      ),
                                    )
                                  : KeyedSubtree(
                                      key: const ValueKey('mode_hipro'),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          // 2. Our services, front and centre
                                          _buildCategoryDirectory(allServices),

                                          const SizedBox(height: 22),

                                          // 3. Plain-language explainer for first-time users
                                          _buildHowItWorksSection(),
                                        ],
                                      ),
                                    ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_activePlatformMode == 'freshinbasket' &&
              _fibCartQuantities.isNotEmpty)
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Builder(
                builder: (context) {
                  final itemCount = _fibCartQuantities.length;
                  double total = 0;
                  final cartProducts = <EcommerceProduct>[];
                  for (final p in _fibProducts) {
                    final q = _fibCartQuantities[p.id] ?? 0;
                    if (q > 0) {
                      cartProducts.add(p);
                      total += p.price * q;
                    }
                  }
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FreshInBasketCheckoutScreen(
                              categorySlug: 'freshinbasket',
                              categoryTitle: 'FreshInBasket',
                              cartProducts: cartProducts,
                              cartQuantities: Map<String, double>.from(
                                _fibCartQuantities,
                              ),
                              onOrderPlaced: () {
                                if (!mounted) return;
                                setState(() => _fibCartQuantities.clear());
                              },
                              onQuantitiesChanged: (updated) {
                                if (!mounted) return;
                                setState(() {
                                  _fibCartQuantities
                                    ..clear()
                                    ..addAll(updated);
                                });
                              },
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF15803D),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF15803D)
                                  .withValues(alpha: 0.35),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.shopping_cart_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$itemCount ${AppTranslations.tr(itemCount == 1 ? 'Item' : 'Items')}',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.9),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '₹${total.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    AppTranslations.tr('View Cart'),
                                    style: const TextStyle(
                                      color: Color(0xFF15803D),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 14,
                                    color: Color(0xFF15803D),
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
              ),
            ),
        ],
      ),
    );
  }

  void _showImagePreviewDialog(
    BuildContext context,
    String imageUrl,
    String title,
  ) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: Colors.white,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.65,
                ),
                child: InteractiveViewer(
                  maxScale: 4.0,
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    fadeInDuration: const Duration(milliseconds: 100),
                    placeholder: (_, _) => SizedBox(
                      height: 220,
                      child: Shimmer.fromColors(
                        baseColor: const Color(0xFFE2E8F0),
                        highlightColor: const Color(0xFFF8FAFC),
                        child: Container(
                          width: double.infinity,
                          height: 220,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    errorWidget: (_, _, _) => const SizedBox(
                      height: 220,
                      child: Center(
                        child: Icon(
                          Icons.broken_image_rounded,
                          size: 48,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlatformModeSwitcher() {
    const modes = [
      (
        id: 'hipro',
        label: 'Hipro',
        subtitle: 'Services',
        color: Color(0xFF3B82F6),
        icon: Icons.home_repair_service_outlined,
        activeIcon: Icons.home_repair_service_rounded,
      ),
      (
        id: 'freshinbasket',
        label: 'FreshBasket',
        subtitle: 'Groceries',
        color: Color(0xFF15803D),
        icon: Icons.shopping_basket_outlined,
        activeIcon: Icons.shopping_basket_rounded,
      ),
      (
        id: 'adventure',
        label: 'Adventure',
        subtitle: 'Trips & Fun',
        color: Color(0xFFEA580C),
        icon: Icons.explore_outlined,
        activeIcon: Icons.explore_rounded,
      ),
    ];

    return Row(
      children: List.generate(modes.length, (index) {
        final mode = modes[index];
        final isSelected = _activePlatformMode == mode.id;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index < modes.length - 1 ? 8 : 0),
            child: GestureDetector(
              onTap: () => _selectPlatformMode(mode.id),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.25),
                    width: 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.10),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? mode.color.withValues(alpha: 0.12)
                            : Colors.white.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isSelected ? mode.activeIcon : mode.icon,
                        size: 16,
                        color: isSelected ? mode.color : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppTranslations.tr(mode.label),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? const Color(0xFF0F172A)
                                  : Colors.white,
                              height: 1.15,
                            ),
                          ),
                          Text(
                            AppTranslations.tr(mode.subtitle),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? mode.color
                                  : Colors.white.withValues(alpha: 0.85),
                              height: 1.15,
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
        );
      }),
    );
  }

  // Quotation Received Alert Card on Home Page
  Widget _buildQuotationReceivedAlertCard(QuotationModel quote) {
    String? matchedImageUrl;
    ServiceRequestModel? matchedReq;

    // 1. Check matching inspection request photos
    try {
      matchedReq = appState.requests.firstWhere(
        (r) =>
            r.id == quote.requestId ||
            r.requestNumber == quote.requestNumber ||
            r.requestNumber == quote.requestId,
      );
      if (matchedReq.photos.isNotEmpty) {
        matchedImageUrl = matchedReq.photos.first;
      }
    } catch (_) {}

    // 2. Check notification imageUrl
    if (matchedImageUrl == null || matchedImageUrl.isEmpty) {
      try {
        final notif = appState.notifications.firstWhere(
          (n) =>
              n.referenceId == quote.id || n.quoteNumber == quote.quoteNumber,
        );
        if (notif.imageUrl != null && notif.imageUrl!.isNotEmpty) {
          matchedImageUrl = notif.imageUrl;
        }
      } catch (_) {}
    }

    final projectName = quote.title.isNotEmpty
        ? quote.title
        : (matchedReq != null ? matchedReq.subServiceName : '');
    final locationName = quote.location.isNotEmpty
        ? quote.location
        : (matchedReq != null ? matchedReq.address : '');
    final formattedAmount = quote.grandTotal.toStringAsFixed(0);

    final bool hasValidImage =
        matchedImageUrl != null &&
        matchedImageUrl.isNotEmpty &&
        (matchedImageUrl.startsWith('http://') ||
            matchedImageUrl.startsWith('https://'));

    // Check if the image is a service illustration/PNG vs a camera photo
    final bool isServiceIllustration =
        hasValidImage &&
        (matchedImageUrl.contains('icon') ||
            matchedImageUrl.contains('service') ||
            matchedImageUrl.endsWith('.png') ||
            _loadedServices.any((s) => s.imageUrl == matchedImageUrl));

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF1864E8).withValues(alpha: 0.2),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1864E8).withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Alert Header Strip
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(19)),
              border: Border(
                bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.0),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1864E8),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.bolt_rounded, color: Colors.white, size: 13),
                      const SizedBox(width: 3),
                      Text(
                        AppTranslations.tr('NEW QUOTATION'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppTranslations.tr('You have received a quotation'),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF1E293B),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () {
                    setState(() {
                      _dismissedQuotationId = quote.id;
                    });
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Main Card Body
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Prominent Service / Site Image (Enlarged to 94x94 with tap-to-enlarge)
                GestureDetector(
                  onTap: hasValidImage
                      ? () => _showImagePreviewDialog(
                          context,
                          matchedImageUrl!,
                          projectName,
                        )
                      : null,
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: 94,
                          height: 94,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          padding: isServiceIllustration
                              ? const EdgeInsets.all(8)
                              : EdgeInsets.zero,
                          child: hasValidImage
                              ? CachedNetworkImage(
                                  imageUrl: matchedImageUrl,
                                  width: 94,
                                  height: 94,
                                  fit: isServiceIllustration
                                      ? BoxFit.contain
                                      : BoxFit.cover,
                                  filterQuality: FilterQuality.high,
                                  fadeInDuration: const Duration(
                                    milliseconds: 100,
                                  ),
                                  fadeOutDuration: const Duration(
                                    milliseconds: 100,
                                  ),
                                  placeholder: (context, url) =>
                                      Shimmer.fromColors(
                                        baseColor: const Color(0xFFE2E8F0),
                                        highlightColor: const Color(0xFFF8FAFC),
                                        child: Container(
                                          width: 94,
                                          height: 94,
                                          color: Colors.white,
                                        ),
                                      ),
                                  errorWidget: (context, url, error) =>
                                      Container(
                                        color: const Color(0xFFEEF2FF),
                                        child: const Icon(
                                          Icons.receipt_long_rounded,
                                          color: Color(0xFF1864E8),
                                          size: 36,
                                        ),
                                      ),
                                )
                              : Container(
                                  color: const Color(0xFFEEF2FF),
                                  child: const Center(
                                    child: Icon(
                                      Icons.receipt_long_rounded,
                                      color: Color(0xFF1864E8),
                                      size: 38,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      if (hasValidImage)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A)
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              Icons.zoom_in_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),

                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        projectName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Estimate #${quote.quoteNumber}',
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            '₹ $formattedAmount',
                            style: const TextStyle(
                              color: Color(0xFF1864E8),
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'GST Included',
                              style: TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                              ),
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

          // Action Buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => QuotationDetailsScreen(
                            quotation: quote,
                            projectName: projectName,
                            location: locationName,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                    label: const Text(
                      'View Quotation & Scope',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1864E8),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            const QuotationScreen(initialSection: 2),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0F172A),
                    side: const BorderSide(
                      color: Color(0xFFCBD5E1),
                      width: 0.8,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'All Quotes',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 1. Top Header: User Profile Avatar & Name + Location Dropdown
  Widget _buildHindustanHeader(BuildContext context) {
    final user = UserSession();
    final photo = user.photoUrl;
    final String displayName =
        (user.name != null && user.name!.trim().isNotEmpty)
        ? user.name!.trim()
        : AppTranslations.tr('User');
    final initials = displayName
        .split(' ')
        .map((e) => e.isNotEmpty ? e[0] : '')
        .take(2)
        .join()
        .toUpperCase();

    return Row(
      children: [
        // User Profile Avatar & Name (replaces Hindustan Brand Logo & Title)
        Expanded(
          child: InkWell(
            onTap: widget.onOpenDrawer ?? () => widget.onSwitchTab?.call(3),
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 19,
                    backgroundColor: Colors.white.withValues(alpha: 0.20),
                    foregroundImage: (photo != null && photo.isNotEmpty)
                        ? NetworkImage(photo)
                        : null,
                    child: (photo == null || photo.isEmpty) && initials.isEmpty
                        ? const Icon(
                            Icons.person_rounded,
                            size: 20,
                            color: Colors.white,
                          )
                        : Text(
                            initials.isEmpty ? 'U' : initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${AppTranslations.tr('Hi,')} $displayName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _activeBrandSubtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Location Dropdown (Frosted glass pill over branded header)
        InkWell(
          onTap: () => CitySelectionSheet.show(context),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.28),
                width: 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  color: Colors.white,
                  size: 14,
                ),
                const SizedBox(width: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 105),
                  child: ValueListenableBuilder<String>(
                    valueListenable: UserSession().selectedCityNotifier,
                    builder: (context, city, _) {
                      final displayCity = city.isNotEmpty
                          ? (city.contains(',')
                                ? city.split(',').first.trim()
                                : city)
                          : 'Bhilwara';
                      return Text(
                        displayCity,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.white.withValues(alpha: 0.88),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategorySlidesBanner(Future<List<SlideItem>> slidesFuture) {
    return FutureBuilder<List<SlideItem>>(
      future: slidesFuture,
      builder: (context, snapshot) {
        final slides = (snapshot.data ?? [])
            .where(
              (s) =>
                  s.isActive &&
                  (s.resolvedImageUrl.isNotEmpty || s.title.trim().isNotEmpty),
            )
            .toList();

        if (snapshot.connectionState == ConnectionState.waiting &&
            slides.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: _buildHeroBannerSkeleton(),
          );
        }

        if (slides.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: PromoSlider(
            slides: slides,
            height: 170,
            showContent: false,
            overlayDots: true,
            activeDotColor: Colors.white,
            onSwitchTab: widget.onSwitchTab,
          ),
        );
      },
    );
  }

  // 3. Dynamic Hero Banner (admin-managed slides; renders nothing if empty)
  Widget _buildHeroBanner(BuildContext context) {
    return FutureBuilder<List<SlideItem>>(
      future: _slidesFuture,
      initialData: ServiceApiService.getCachedSlides(
        section: 'services',
        city: UserSession().selectedCity,
      ),
      builder: (context, snapshot) {
        final slides = (snapshot.data ?? [])
            .where(
              (s) =>
                  s.isActive &&
                  (s.resolvedImageUrl.isNotEmpty || s.title.trim().isNotEmpty),
            )
            .toList();

        if (snapshot.connectionState == ConnectionState.waiting &&
            slides.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: _buildHeroBannerSkeleton(),
          );
        }

        if (slides.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: PromoSlider(
            slides: slides,
            height: 170,
            showContent: false,
            overlayDots: true,
            activeDotColor: Colors.white,
            onSwitchTab: widget.onSwitchTab,
          ),
        );
      },
    );
  }

  Widget _buildHeroBannerSkeleton() {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFE2E8F0),
      highlightColor: const Color(0xFFF8FAFC),
      child: Container(
        width: double.infinity,
        height: 170,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  // Dynamic Gateways for FreshInBasket
  void _showFreshInBasketSheet(
    BuildContext context, {
    String initialTag = 'All',
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EcommerceModuleScreen(
          categorySlug: 'freshinbasket',
          categoryTitle: 'FreshInBasket',
          themeColor: const Color(0xFF15803D),
          initialTag: initialTag,
        ),
      ),
    );
  }

  // Recreated Modern Super-App Search Bar: Instant responsiveness, full hit area, no focused outline
  Widget _buildEnhancedSearchBar() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!_searchFocusNode.hasFocus) {
          _searchFocusNode.requestFocus();
        }
      },
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.0),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(width: 12),
            const Icon(
              Icons.search_rounded,
              color: Color(0xFF64748B),
              size: 21,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  if (_searchQuery.isEmpty && _searchController.text.isEmpty)
                    IgnorePointer(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 320),
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0.0, 0.4),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: Text(
                          _searchPlaceholders[_searchPlaceholderIndex %
                              _searchPlaceholders.length],
                          key: ValueKey<String>(
                            '${_activePlatformMode}_$_searchPlaceholderIndex',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  TextField(
                    focusNode: _searchFocusNode,
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    textAlignVertical: TextAlignVertical.center,
                    cursorColor: const Color(0xFF0F172A),
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    onChanged: (val) {
                      _searchDebounceTimer?.cancel();
                      _searchDebounceTimer = Timer(
                        const Duration(milliseconds: 100),
                        () {
                          if (mounted) {
                            setState(() => _searchQuery = val.trim());
                          }
                        },
                      );
                    },
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: const InputDecoration(
                      filled: false,
                      fillColor: Colors.transparent,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ),
            if (_searchController.text.isNotEmpty || _searchQuery.isNotEmpty)
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    _searchDebounceTimer?.cancel();
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                    FocusScope.of(context).unfocus();
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF64748B),
                      size: 20,
                    ),
                  ),
                ),
              )
            else ...[
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => _showVoiceSearchSheet(context),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.mic_rounded,
                      color: Color(0xFF0F172A),
                      size: 21,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ],
        ),
      ),
    );
  }

  List<String> get _voiceSuggestions {
    final suggestions = <String>[
      ..._loadedServices.take(3).map((s) => s.name),
      ..._fibProducts.take(2).map((p) => p.name),
      ..._adventureExperiences.take(2).map((e) => e.title),
    ].map((s) => s.trim()).where((s) => s.isNotEmpty).toSet().toList();
    return suggestions;
  }

  void _applySearchPhrase(String phrase) {
    final clean = phrase.trim();
    if (clean.isEmpty) return;
    _searchDebounceTimer?.cancel();
    _searchController.text = clean;
    _searchController.selection = TextSelection.fromPosition(
      TextPosition(offset: clean.length),
    );
    FocusScope.of(context).unfocus();
    setState(() => _searchQuery = clean);
  }

  void _showVoiceSearchSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return _VoiceSearchSheet(
          accentColor: _activeBrandColor,
          suggestions: _voiceSuggestions,
          onResult: (phrase) {
            Navigator.of(sheetCtx).pop();
            _applySearchPhrase(phrase);
          },
        );
      },
    );
  }

  String _categoryImageBySlug(String slug) {
    final lower = slug.trim().toLowerCase();
    for (final cat in _platformCategories) {
      if (cat.slug.trim().toLowerCase() == lower) {
        return cat.effectiveImageUrl;
      }
    }
    return PlatformCategory(
      slug: lower,
      name: '',
      subtitle: '',
      moduleType: '',
    ).effectiveImageUrl;
  }

  Widget _buildCategoryPhotoThumb(
    String imageUrl,
    Color accent, {
    double size = 40,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, _) => Container(
          width: size,
          height: size,
          color: const Color(0xFFF1F5F9),
        ),
        errorWidget: (_, _, _) => Container(
          width: size,
          height: size,
          color: const Color(0xFFF1F5F9),
          child: Icon(Icons.image_outlined, color: accent, size: size * 0.52),
        ),
      ),
    );
  }

  // Helpful Empty State when no results match query
  Widget _buildSearchEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off_rounded,
              color: Color(0xFF94A3B8),
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppTranslations.resultsFoundFor(_searchQuery),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppTranslations.tr(
              'Try searching for home services, fresh fruits, or adventures',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 12,
              height: 1.3,
            ),
          ),
          Builder(
            builder: (context) {
              final dynamicSuggestions = <String>{
                ..._loadedServices
                    .map((s) => s.name.trim())
                    .where((s) => s.isNotEmpty)
                    .take(3),
                ..._fibCategories
                    .where(
                      (c) => c.trim().isNotEmpty && c.toLowerCase() != 'all',
                    )
                    .take(3),
                ..._adventureCategories
                    .map((c) => c.name.trim())
                    .where((c) => c.isNotEmpty)
                    .take(2),
                ..._fibProducts
                    .map((p) => p.name.trim())
                    .where((p) => p.isNotEmpty)
                    .take(2),
                ..._adventureExperiences
                    .map((e) => e.title.trim())
                    .where((e) => e.isNotEmpty)
                    .take(2),
              }.take(8).toList();

              if (dynamicSuggestions.isEmpty) {
                return const SizedBox.shrink();
              }

              return Column(
                children: [
                  const SizedBox(height: 14),
                  Text(
                    AppTranslations.tr('Popular categories you can try:'),
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: dynamicSuggestions.map((tag) {
                      return ActionChip(
                        label: Text(
                          tag,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        backgroundColor: const Color(0xFFF1F5F9),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        onPressed: () {
                          _searchDebounceTimer?.cancel();
                          _searchController.text = tag;
                          _searchController.selection =
                              TextSelection.fromPosition(
                                TextPosition(offset: tag.length),
                              );
                          FocusScope.of(context).unfocus();
                          setState(() {
                            _searchQuery = tag;
                            _selectedSearchFilter = 'All';
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () {
              _searchDebounceTimer?.cancel();
              _searchController.clear();
              FocusScope.of(context).unfocus();
              setState(() {
                _searchQuery = '';
                _selectedSearchFilter = 'All';
              });
            },
            icon: const Icon(Icons.clear_all_rounded, size: 18),
            label: Text(
              AppTranslations.tr('View All Categories'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0F172A),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
          ),
        ],
      ),
    );
  }

  // Multi-Category Universal Unified Search Section
  Widget _buildUnifiedSearchResultsSection(List<ServiceItem> allServices) {
    final servicesResults = _getServicesSearchResults(
      allServices,
      _searchQuery,
    );
    final fibResults = _getFreshInBasketSearchResults(_searchQuery);
    final adventureResults = _getAdventureSearchResults(_searchQuery);

    final totalCount =
        servicesResults.length + fibResults.length + adventureResults.length;

    if (totalCount == 0) {
      return _buildSearchEmptyState();
    }

    List<_UnifiedSearchItem> displayedResults;
    if (_selectedSearchFilter == 'Services') {
      displayedResults = servicesResults;
    } else if (_selectedSearchFilter == 'FreshInBasket') {
      displayedResults = fibResults;
    } else if (_selectedSearchFilter == 'Adventure') {
      displayedResults = adventureResults;
    } else {
      // 'All' - Interleave seamlessly
      displayedResults = [
        ...servicesResults,
        ...fibResults,
        ...adventureResults,
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header with count & clear button
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: Color(0xFF0F172A),
                  size: 20,
                ),
                const SizedBox(width: 6),
                Text(
                  '${AppTranslations.tr('Search Results')} ($totalCount)',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            InkWell(
              onTap: () {
                _searchDebounceTimer?.cancel();
                _searchController.clear();
                FocusScope.of(context).unfocus();
                setState(() {
                  _searchQuery = '';
                  _selectedSearchFilter = 'All';
                });
              },
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  AppTranslations.tr('Clear Search'),
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Multi-Category Filter Tabs (All, Services, FreshInBasket, Adventure)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildSearchFilterChip('All', totalCount),
              const SizedBox(width: 6),
              _buildSearchFilterChip('Services', servicesResults.length),
              const SizedBox(width: 6),
              _buildSearchFilterChip('FreshInBasket', fibResults.length),
              const SizedBox(width: 6),
              _buildSearchFilterChip('Adventure', adventureResults.length),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Unified Search Cards
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: displayedResults.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = displayedResults[index];
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: item.onTap,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Thumbnail Image
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox(
                            width: 84,
                            height: 84,
                            child: CachedNetworkImage(
                              imageUrl: item.imageUrl,
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.high,
                              fadeInDuration: const Duration(milliseconds: 100),
                              fadeOutDuration: const Duration(
                                milliseconds: 100,
                              ),
                              placeholder: (_, _) => Shimmer.fromColors(
                                baseColor: const Color(0xFFE2E8F0),
                                highlightColor: const Color(0xFFF8FAFC),
                                child: Container(
                                  width: 84,
                                  height: 84,
                                  color: Colors.white,
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                width: 84,
                                height: 84,
                                color: const Color(0xFFF1F5F9),
                                child: const Icon(
                                  Icons.category_rounded,
                                  color: Color(0xFF64748B),
                                  size: 32,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),

                        // Details (Category Pill + Title + Subtitle)
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Text(
                                  item.category,
                                  style: TextStyle(
                                    color: item.categoryColor,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                item.title,
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (item.subtitle.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  item.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 12,
                                    height: 1.25,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Action Button
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 4,
                                offset: const Offset(0, 1.5),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                item.actionLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 3),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                size: 12,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildSearchFilterChip(String label, int count) {
    final isSelected = _selectedSearchFilter == label;
    return InkWell(
      onTap: () {
        setState(() => _selectedSearchFilter = label);
      },
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF0F172A)
                : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          '${AppTranslations.tr(label)} ($count)',
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFF475569),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  List<_UnifiedSearchItem> _getServicesSearchResults(
    List<ServiceItem> services,
    String q,
  ) {
    final query = q.toLowerCase().trim();
    final matchedServices = query.isEmpty
        ? services
        : services.where((s) {
            if (s.name.toLowerCase().contains(query) ||
                s.shortDescription.toLowerCase().contains(query)) {
              return true;
            }
            if (s.subServices.any(
              (sub) =>
                  sub.name.toLowerCase().contains(query) ||
                  sub.desc.toLowerCase().contains(query) ||
                  (sub.titleHi != null &&
                      sub.titleHi!.toLowerCase().contains(query)),
            )) {
              return true;
            }
            final tokens = query
                .split(RegExp(r'\s+'))
                .where((t) => t.isNotEmpty)
                .toList();
            if (tokens.length > 1) {
              final combined =
                  '${s.name} ${s.shortDescription} ${s.subServices.map((sub) => "${sub.name} ${sub.desc}").join(" ")}'
                      .toLowerCase();
              if (tokens.every((t) => combined.contains(t))) return true;
            }
            return false;
          }).toList();

    return matchedServices.map((s) {
      String subSummary = AppTranslations.serviceDescription(
        s.shortDescription,
        s.descriptionHi,
      );
      if (query.isNotEmpty) {
        final matchedSubs = s.subServices
            .where(
              (sub) =>
                  sub.name.toLowerCase().contains(query) ||
                  sub.desc.toLowerCase().contains(query) ||
                  (sub.titleHi != null &&
                      sub.titleHi!.toLowerCase().contains(query)),
            )
            .toList();
        if (matchedSubs.isNotEmpty) {
          subSummary = AppTranslations.includesLabel(
            matchedSubs
                .take(2)
                .map((x) => AppTranslations.serviceTitle(x.name, x.titleHi))
                .join(', '),
          );
        }
      }
      return _UnifiedSearchItem(
        id: 'srv_${s.id}',
        title: AppTranslations.serviceTitle(s.name, s.titleHi),
        subtitle: subSummary.isNotEmpty
            ? subSummary
            : AppTranslations.tr('Verified Hipro engineering service'),
        category: AppTranslations.tr('Hipro Services'),
        categorySlug: 'services',
        imageUrl: s.effectiveImageUrl,
        actionLabel: AppTranslations.tr('Book'),
        categoryColor: const Color(0xFF0F172A),
        onTap: () => ServiceSubservicesSheet.show(context, service: s),
      );
    }).toList();
  }

  List<_UnifiedSearchItem> _getFreshInBasketSearchResults(String q) {
    if (_fibProducts.isEmpty) return [];

    final raw = q.toLowerCase().trim();
    final tokens = raw
        .split(RegExp(r'\s+'))
        .where(
          (t) =>
              t.isNotEmpty &&
              t != 'the' &&
              t != 'for' &&
              t != 'in' &&
              t != 'and' &&
              t != 'of' &&
              t != 'from' &&
              t != 'a' &&
              t != 'an' &&
              t != 'search',
        )
        .toList();

    final matched = tokens.isEmpty
        ? _fibProducts
        : _fibProducts.where((p) {
            final name = p.name.toLowerCase();
            final desc = p.description.toLowerCase();
            final cat = p.category.toLowerCase();
            final tag = p.tag.toLowerCase();

            return tokens.any((t) {
              if (name.contains(t) ||
                  desc.contains(t) ||
                  cat.contains(t) ||
                  tag.contains(t)) {
                return true;
              }
              // Vegetable category & synonyms
              final isVeg =
                  t.startsWith('veg') ||
                  t == 'sabzi' ||
                  t == 'sabji' ||
                  t == 'tarkari' ||
                  t == 'greens';
              if (isVeg) {
                return cat.contains('veg') ||
                    tag.contains('veg') ||
                    _isVegetableProduct(name);
              }
              // Fruit category & synonyms
              final isFruit =
                  t.startsWith('fruit') || t == 'fal' || t == 'fruits';
              if (isFruit) {
                return cat.contains('fruit') ||
                    tag.contains('fruit') ||
                    _isFruitProduct(name);
              }
              // Dairy category & synonyms
              final isDairy =
                  t == 'dairy' || t == 'milk' || t == 'doodh' || t == 'paneer';
              if (isDairy) {
                return cat.contains('dairy') ||
                    cat.contains('milk') ||
                    name.contains('milk') ||
                    name.contains('paneer');
              }
              return false;
            });
          }).toList();

    return matched.map((p) {
      final unitStr = p.unit.isNotEmpty ? ' • ${p.unit}' : '';
      return _UnifiedSearchItem(
        id: 'fib_${p.id}',
        title: p.name,
        subtitle: p.description.isNotEmpty
            ? '${p.description}$unitStr'
            : (p.category.isNotEmpty
                  ? '${p.category}$unitStr'
                  : 'Fresh Farm Produce$unitStr'),
        category: 'FreshInBasket',
        categorySlug: 'freshinbasket',
        imageUrl: p.imageUrl,
        actionLabel: 'Shop',
        categoryColor: const Color(0xFF16A34A),
        onTap: () => _showFreshInBasketSheet(context),
      );
    }).toList();
  }

  List<_UnifiedSearchItem> _getAdventureSearchResults(String q) {
    if (_adventureExperiences.isEmpty) return [];

    final raw = q.toLowerCase().trim();
    final tokens = raw
        .split(RegExp(r'\s+'))
        .where(
          (t) =>
              t.isNotEmpty &&
              t != 'the' &&
              t != 'for' &&
              t != 'in' &&
              t != 'and' &&
              t != 'of' &&
              t != 'from' &&
              t != 'a' &&
              t != 'an' &&
              t != 'search' &&
              t != 'to' &&
              t != 'at',
        )
        .toList();

    final matched = tokens.isEmpty
        ? _adventureExperiences
        : _adventureExperiences.where((e) {
            final title = e.title.toLowerCase();
            final tag = e.tagline.toLowerCase();
            final cat = e.category.toLowerCase();
            final city = e.city.toLowerCase();
            final loc = e.locationDetails.toLowerCase();

            return tokens.any((t) {
              if (title.contains(t) ||
                  tag.contains(t) ||
                  cat.contains(t) ||
                  city.contains(t) ||
                  loc.contains(t)) {
                return true;
              }
              // Typo & root matching for adventure / advanture / outdoor / activities
              if (t.startsWith('adv') ||
                  t == 'advanture' ||
                  t == 'outdoor' ||
                  t == 'activities') {
                return true;
              }
              return false;
            });
          }).toList();

    return matched.map((e) {
      final locStr = e.city.isNotEmpty ? ' • ${e.city}' : '';
      return _UnifiedSearchItem(
        id: 'adv_${e.id}',
        title: e.title,
        subtitle: e.tagline.isNotEmpty ? '${e.tagline}$locStr' : e.category,
        category: 'Adventure',
        categorySlug: 'adventure',
        imageUrl: e.imageUrl,
        actionLabel: 'View',
        categoryColor: const Color(0xFFD97706),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => ExperienceDetailsScreen(experience: e),
            ),
          );
        },
      );
    }).toList();
  }

  Widget _buildFlipkartShowcaseCard({
    required String title,
    required List<Color> gradientColors,
    required VoidCallback onViewAll,
    required List<
      ({String title, String highlight, String imageUrl, VoidCallback onTap})
    >
    items,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    final showcaseItems = items.take(4).toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: gradientColors.last.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: onViewAll,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
                childAspectRatio: 0.86,
              ),
              itemCount: showcaseItems.length,
              itemBuilder: (context, idx) {
                final item = showcaseItems[idx];
                return InkWell(
                  onTap: item.onTap,
                  borderRadius: BorderRadius.circular(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: double.infinity,
                            color: const Color(0xFFF4F5F7),
                            child: item.imageUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: item.imageUrl,
                                    fit: BoxFit.cover,
                                    fadeInDuration: const Duration(
                                      milliseconds: 120,
                                    ),
                                    placeholder: (_, _) => Container(
                                      color: const Color(0xFFF1F5F9),
                                    ),
                                    errorWidget: (_, _, _) => const Icon(
                                      Icons.image_outlined,
                                      color: Color(0xFF94A3B8),
                                      size: 28,
                                    ),
                                  )
                                : const Icon(
                                    Icons.image_outlined,
                                    color: Color(0xFF94A3B8),
                                    size: 28,
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF475569),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        item.highlight,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // 4. All Categories Directory (MakeMyTrip style browser)
  Widget _buildCategoryDirectory(List<ServiceItem> services) {
    if (services.isEmpty) return const SizedBox.shrink();

    final topServices = services.take(3).toList();
    final gridServices = services.length > 3
        ? services.skip(3).toList()
        : services;
    final displayedGrid = _isServicesExpanded
        ? gridServices
        : gridServices.take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppTranslations.tr('Hipro Services'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppTranslations.tr(
                      'Repairs, maintenance & construction — all in one place',
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => widget.onSwitchTab?.call(1),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFFECDD3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppTranslations.tr('View All'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFE11D48),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 10.5,
                      color: Color(0xFFE11D48),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (services.length >= 2) ...[
          _buildFlipkartShowcaseCard(
            title: AppTranslations.tr('Popular Home Services'),
            gradientColors: const [Color(0xFF2874F0), Color(0xFF1D4ED8)],
            onViewAll: () => widget.onSwitchTab?.call(1),
            items: services.take(4).map((service) {
              return (
                title: AppTranslations.serviceTitle(
                  service.name,
                  service.titleHi,
                ),
                highlight: service.subServices.isNotEmpty
                    ? AppTranslations.servicesCountLabel(
                        service.subServices.length,
                      )
                    : AppTranslations.tr('Book Visit'),
                imageUrl: service.effectiveImageUrl,
                onTap: () =>
                    ServiceSubservicesSheet.show(context, service: service),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
        ],
        // Top 3 High-Priority Services
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFFFFF), Color(0xFFF3F8FF), Color(0xFFEAF2FF)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD6E6FF)),
          ),
          child: Row(
            children: topServices.map((service) {
              return Expanded(child: _buildTopServiceCard(service));
            }).toList(),
          ),
        ),

        const SizedBox(height: 14),

        // Full Services Expandable Card
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFF5F9FF),
                  Color(0xFFEDF4FF),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD6E6FF)),
            ),
            child: Column(
              children: [
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: displayedGrid.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.67,
                  ),
                  itemBuilder: (context, index) {
                    final s = displayedGrid[index];
                    return _buildGridServiceItem(s);
                  },
                ),

                if (gridServices.length > 6) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isServicesExpanded = !_isServicesExpanded;
                      });
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _isServicesExpanded
                                ? AppTranslations.tr('Show Less')
                                : AppTranslations.viewAllServicesCount(
                                    gridServices.length,
                                  ),
                            style: const TextStyle(
                              color: Color(0xFFE11D48),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            _isServicesExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: const Color(0xFFE11D48),
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// A short, plain-language explainer so first-time users know exactly what
  /// happens after they pick a service.
  Widget _buildHowItWorksSection() {
    const steps = [
      (title: 'Pick a service', subtitle: 'Browse the list above'),
      (title: 'Book a visit', subtitle: 'Expert inspects & quotes'),
      (title: 'Approve & relax', subtitle: 'Work starts after your OK'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppTranslations.tr('How Hipro Works'),
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            AppTranslations.tr(
              'Three simple steps — no technical know-how needed.',
            ),
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(steps.length, (index) {
              final step = steps[index];
              return Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppTranslations.tr(step.title),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppTranslations.tr(step.subtitle),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 10.5,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // Skeleton Shimmer for Dynamic Services Loading State
  Widget _buildServicesShimmer() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 140,
              height: 18,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            Container(
              width: 60,
              height: 14,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Shimmer.fromColors(
          baseColor: const Color(0xFFE2E8F0),
          highlightColor: const Color(0xFFF8FAFC),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 4,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.5,
            ),
            itemBuilder: (context, index) {
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 22),
      ],
    );
  }

  // 1. Top Prominent Service Card (Clean, borderless with tactile ripple)
  Widget _buildTopServiceCard(ServiceItem service) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          ServiceSubservicesSheet.show(context, service: service);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  padding: EdgeInsets.zero,
                  child: CachedNetworkImage(
                    key: ValueKey(
                      'top_${service.id}_${service.effectiveImageUrl}',
                    ),
                    imageUrl: service.effectiveImageUrl,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    fadeInDuration: const Duration(milliseconds: 100),
                    fadeOutDuration: const Duration(milliseconds: 100),
                    placeholder: (_, _) => Shimmer.fromColors(
                      baseColor: const Color(0xFFE2E8F0),
                      highlightColor: const Color(0xFFF8FAFC),
                      child: Container(
                        width: 88,
                        height: 88,
                        color: Colors.white,
                      ),
                    ),
                    errorWidget: (_, _, _) => const Icon(
                      Icons.construction_rounded,
                      color: Color(0xFF0753ED),
                      size: 38,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppTranslations.serviceTitle(service.name, service.titleHi),
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF10183F),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 2. MakeMyTrip Style 3-Column Grid Service Item (With touch ripple)
  Widget _buildGridServiceItem(ServiceItem service) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          ServiceSubservicesSheet.show(context, service: service);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  padding: EdgeInsets.zero,
                  child: CachedNetworkImage(
                    key: ValueKey(
                      'grid_${service.id}_${service.effectiveImageUrl}',
                    ),
                    imageUrl: service.effectiveImageUrl,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    fadeInDuration: const Duration(milliseconds: 100),
                    fadeOutDuration: const Duration(milliseconds: 100),
                    placeholder: (_, _) => Shimmer.fromColors(
                      baseColor: const Color(0xFFE2E8F0),
                      highlightColor: const Color(0xFFF8FAFC),
                      child: Container(
                        width: 88,
                        height: 88,
                        color: Colors.white,
                      ),
                    ),
                    errorWidget: (_, _, _) => const Icon(
                      Icons.build_circle_outlined,
                      color: Color(0xFF0753ED),
                      size: 38,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                AppTranslations.serviceTitle(service.name, service.titleHi),
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF10183F),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatQty(double quantity) {
    if ((quantity - quantity.roundToDouble()).abs() < 0.0001) {
      return quantity.round().toString();
    }
    return quantity
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _fibSectionTitle(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return clean;
    return clean[0].toUpperCase() + clean.substring(1);
  }

  /// Renders the dynamic FreshInBasket sections from /api/v1/home/:
  /// section heading, then each category heading with its own products.
  Widget _buildFreshInBasketDynamicSections() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final section in _fibSections)
          if (section.categories.any((c) => c.products.isNotEmpty)) ...[
            const SizedBox(height: 18),
            Text(
              _fibSectionTitle(section.name),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.3,
              ),
            ),
            for (final category in section.categories)
              if (category.products.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  _fibSectionTitle(category.name),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF15803D),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 230,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: category.products.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, idx) =>
                        _buildFibSectionProductCard(category.products[idx]),
                  ),
                ),
              ],
          ],
      ],
    );
  }

  /// Compact product card used inside the dynamic section rows. Shares the
  /// same cart state and quantity-step logic as the main FIB product row.
  Widget _buildFibSectionProductCard(EcommerceProduct p) {
    final qty = _fibCartQuantities[p.id] ?? 0;
    final unitLabel = p.unit.isNotEmpty ? ' / ${p.unit}' : '';
    final step = p.quantityStep > 0 ? p.quantityStep : 1.0;
    return SizedBox(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Stack(
              children: [
                p.imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: p.imageUrl,
                        height: 110,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => Container(
                          height: 110,
                          color: const Color(0xFFF1F5F9),
                        ),
                        errorWidget: (_, _, _) => Container(
                          height: 110,
                          color: const Color(0xFFF1F5F9),
                          child: const Icon(
                            Icons.image_outlined,
                            color: Color(0xFF94A3B8),
                            size: 28,
                          ),
                        ),
                      )
                    : Container(
                        height: 110,
                        color: const Color(0xFFF1F5F9),
                        child: const Icon(
                          Icons.image_outlined,
                          color: Color(0xFF94A3B8),
                          size: 28,
                        ),
                      ),
                if (p.discountPercent > 0)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${p.discountPercent.toInt()}% OFF',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '₹${p.price.toStringAsFixed(0)}$unitLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF15803D),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (qty <= 0)
            SizedBox(
              width: double.infinity,
              height: 34,
              child: OutlinedButton(
                onPressed: p.inStock
                    ? () {
                        setState(() => _fibCartQuantities[p.id] = step);
                      }
                    : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF15803D),
                  backgroundColor: const Color(0xFFF0FDF4),
                  side: const BorderSide(color: Color(0xFF15803D), width: 1.2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text(
                  'ADD',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                ),
              ),
            )
          else
            SizedBox(
              height: 32,
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.remove,
                        size: 18,
                        color: Color(0xFF15803D),
                      ),
                      onPressed: () {
                        setState(() {
                          final next = qty - step;
                          if (next <= 0) {
                            _fibCartQuantities.remove(p.id);
                          } else {
                            _fibCartQuantities[p.id] = next;
                          }
                        });
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${_formatQty(qty)}${p.unit.trim().isNotEmpty ? ' ${p.unit.trim()}' : ''}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: const Color(0xFF15803D),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.add,
                        size: 18,
                        color: Colors.white,
                      ),
                      onPressed: p.inStock
                          ? () {
                              setState(
                                () => _fibCartQuantities[p.id] = qty + step,
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${p.name} quantity updated'),
                                  duration: const Duration(seconds: 2),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          : null,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHomeFreshInBasketSection(BuildContext context) {
    final derivedCats = _fibProducts
        .map((p) => p.category.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();
    final filterChips = <String>{
      'All',
      ...(_fibCategories.length > 1 ? _fibCategories : derivedCats),
      if (_fibProducts.any((p) => _isVegetableProduct(p.name))) 'Vegetables',
      if (_fibProducts.any((p) => _isFruitProduct(p.name))) 'Fruits',
    }.toList();

    final filtered = _selectedFibCategory == 'All'
        ? _fibProducts
        : _fibProducts.where((p) {
            final sel = _selectedFibCategory.toLowerCase();
            final cat = p.category.toLowerCase();
            final tag = p.tag.toLowerCase();
            if (cat.contains(sel) || tag.contains(sel)) return true;
            if (sel.contains('veg')) return _isVegetableProduct(p.name);
            if (sel.contains('fruit')) return _isFruitProduct(p.name);
            return false;
          }).toList();

    final products = filtered.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppTranslations.tr('FreshInBasket'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppTranslations.tr(
                      'Fresh fruits, vegetables & daily essentials',
                    ),
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: () => _showFreshInBasketSheet(
                context,
                initialTag: _selectedFibCategory,
              ),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppTranslations.tr('Shop All'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF15803D),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 11,
                      color: Color(0xFF15803D),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        if (_fibProducts.isNotEmpty) ...[
          const SizedBox(height: 12),
          // FreshInBasket products with direct add-to-cart
          SizedBox(
            height: 230,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, idx) {
                final p = products[idx];
                final qty = _fibCartQuantities[p.id] ?? 0;
                final unitLabel = p.unit.isNotEmpty ? ' / ${p.unit}' : '';
                return SizedBox(
                  width: 150,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          children: [
                            p.imageUrl.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: p.imageUrl,
                                    height: 110,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    placeholder: (_, _) => Container(
                                      height: 110,
                                      color: const Color(0xFFF1F5F9),
                                    ),
                                    errorWidget: (_, _, _) => Container(
                                      height: 110,
                                      color: const Color(0xFFF1F5F9),
                                      child: const Icon(
                                        Icons.image_outlined,
                                        color: Color(0xFF94A3B8),
                                        size: 28,
                                      ),
                                    ),
                                  )
                                : Container(
                                    height: 110,
                                    color: const Color(0xFFF1F5F9),
                                    child: const Icon(
                                      Icons.image_outlined,
                                      color: Color(0xFF94A3B8),
                                      size: 28,
                                    ),
                                  ),
                            if (p.discountPercent > 0)
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F172A),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '${p.discountPercent.toInt()}% OFF',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '₹${p.price.toStringAsFixed(0)}$unitLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF15803D),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Quantity controls / Add to cart
                      if (qty <= 0)
                        SizedBox(
                          width: double.infinity,
                          height: 34,
                          child: OutlinedButton(
                            onPressed: p.inStock
                                ? () {
                                    setState(() {
                                      _fibCartQuantities[p.id] =
                                          p.quantityStep > 0
                                          ? p.quantityStep
                                          : 1.0;
                                    });
                                  }
                                : null,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF15803D),
                              backgroundColor: const Color(0xFFF0FDF4),
                              side: const BorderSide(
                                color: Color(0xFF15803D),
                                width: 1.2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            child: const Text(
                              'ADD',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          height: 32,
                          child: Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.remove,
                                    size: 18,
                                    color: Color(0xFF15803D),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      final next =
                                          qty -
                                          (p.quantityStep > 0
                                              ? p.quantityStep
                                              : 1.0);
                                      if (next <= 0) {
                                        _fibCartQuantities.remove(p.id);
                                      } else {
                                        _fibCartQuantities[p.id] = next;
                                      }
                                    });
                                  },
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                              ),
                              Expanded(
                                child: Container(
                                  height: 32,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${_formatQty(qty)}${p.unit.trim().isNotEmpty ? ' ${p.unit.trim()}' : ''}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF15803D),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.add,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                  onPressed: () {
                                    if (!p.inStock) return;
                                    setState(() {
                                      _fibCartQuantities[p.id] =
                                          qty +
                                          (p.quantityStep > 0
                                              ? p.quantityStep
                                              : 1.0);
                                    });
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${p.name} quantity updated',
                                        ),
                                        duration: const Duration(seconds: 2),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  },
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
        if (_fibProducts.isNotEmpty && filterChips.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 30,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filterChips.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final cat = filterChips[idx];
                final isSelected = _selectedFibCategory == cat;
                return InkWell(
                  onTap: () => setState(() => _selectedFibCategory = cat),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF15803D)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF15803D)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],

        // Dynamic backend sections: section -> categories -> their products.
        if (_fibSections.isNotEmpty) ...[_buildFreshInBasketDynamicSections()],

        const SizedBox(height: 12),
        if (_fibProducts.isEmpty)
          InkWell(
            onTap: () => _showFreshInBasketSheet(context),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  _buildCategoryPhotoThumb(
                    _categoryImageBySlug('freshinbasket'),
                    const Color(0xFF15803D),
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Explore FreshInBasket Store',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Browse fresh produce & order in minutes',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF15803D),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Open',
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
          )
        else if (products.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'No items in "$_selectedFibCategory"',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                InkWell(
                  onTap: () => setState(() => _selectedFibCategory = 'All'),
                  child: const Text(
                    'Show All',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15803D),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 0.57,
            ),
            itemCount: products.length + 1,
            itemBuilder: (context, idx) {
              if (idx == products.length) {
                return InkWell(
                  onTap: () => _showFreshInBasketSheet(
                    context,
                    initialTag: _selectedFibCategory,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            color: Color(0xFF15803D),
                            size: 18,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'View All',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_fibProducts.length} items',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final product = products[idx];
              return Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                child: InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => FreshInBasketProductDetailScreen(
                          product: product,
                          relatedProducts: _fibProducts
                              .where((p) => p.id != product.id)
                              .take(8)
                              .toList(),
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(5, 5, 5, 0),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                height: 80,
                                width: double.infinity,
                                child: product.imageUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        key: ValueKey(
                                          'fib_${product.id}_${product.imageUrl}',
                                        ),
                                        imageUrl: product.imageUrl,
                                        fit: BoxFit.cover,
                                        placeholder: (_, _) =>
                                            Shimmer.fromColors(
                                              baseColor: const Color(
                                                0xFFE2E8F0,
                                              ),
                                              highlightColor: const Color(
                                                0xFFF8FAFC,
                                              ),
                                              child: Container(
                                                color: Colors.white,
                                              ),
                                            ),
                                        errorWidget: (_, _, _) => Container(
                                          color: const Color(0xFFF8FAFC),
                                          child: const Icon(
                                            Icons.shopping_basket_outlined,
                                            color: Color(0xFF64748B),
                                            size: 28,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        color: const Color(0xFFF8FAFC),
                                        child: const Icon(
                                          Icons.shopping_basket_outlined,
                                          color: Color(0xFF64748B),
                                          size: 28,
                                        ),
                                      ),
                              ),
                            ),
                            if (product.discountPercent > 0)
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF15803D),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    '${product.discountPercent.toInt()}% OFF',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            if (!product.inStock)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF2F2),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: const Color(0xFFFECACA),
                                    ),
                                  ),
                                  child: const Text(
                                    'OUT',
                                    style: TextStyle(
                                      color: Color(0xFFDC2626),
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    product.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          product.unit.isNotEmpty
                                              ? product.unit
                                              : product.category,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '₹${product.price.toStringAsFixed(0)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                      if (product.mrp > product.price) ...[
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            '₹${product.mrp.toStringAsFixed(0)}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 9.5,
                                              color: Color(0xFF94A3B8),
                                              decoration:
                                                  TextDecoration.lineThrough,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                              Container(
                                width: double.infinity,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: product.inStock
                                      ? Colors.white
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: product.inStock
                                        ? const Color(0xFF15803D)
                                        : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (product.inStock) ...[
                                      const Icon(
                                        Icons.add_rounded,
                                        size: 15,
                                        color: Color(0xFF15803D),
                                      ),
                                      const SizedBox(width: 3),
                                    ],
                                    Text(
                                      product.inStock ? 'Add' : 'Unavailable',
                                      style: TextStyle(
                                        color: product.inStock
                                            ? const Color(0xFF15803D)
                                            : const Color(0xFF64748B),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildHomeAdventuresSection(BuildContext context) {
    final adventureServices = _loadedServices.where((s) {
      final lower = s.name.toLowerCase();
      return lower.contains('adventure') ||
          lower.contains('entertainment') ||
          lower.contains('district');
    }).toList();

    final advCategoryNames = <String>{
      'All',
      ..._adventureCategories
          .map((c) => c.name.trim())
          .where((s) => s.isNotEmpty),
      ..._adventureExperiences
          .map((e) => e.category.trim())
          .where((s) => s.isNotEmpty),
    }.toList();

    final filtered = _selectedAdvCategory == 'All'
        ? _adventureExperiences
        : _adventureExperiences
              .where(
                (e) =>
                    e.category.toLowerCase() ==
                        _selectedAdvCategory.toLowerCase() ||
                    e.categoryId.toLowerCase() ==
                        _selectedAdvCategory.toLowerCase(),
              )
              .toList();

    final experiences = filtered.take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppTranslations.tr('Adventures & Outings'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    AppTranslations.tr(
                      'Curated outdoor activities & travel passes',
                    ),
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: () => MainNavScreen.switchTab(context, 1),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppTranslations.tr('Explore All'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFE11D48),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 11,
                      color: Color(0xFFE11D48),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (experiences.isNotEmpty) ...[
          _buildFlipkartShowcaseCard(
            title: AppTranslations.tr('Trending Adventures'),
            gradientColors: const [Color(0xFFE11D48), Color(0xFFDC2626)],
            onViewAll: () => MainNavScreen.switchTab(context, 1),
            items: experiences.take(4).map((e) {
              final priceStr = e.startingPrice > 0
                  ? AppTranslations.fromPrice(e.startingPrice.toStringAsFixed(0))
                  : e.category;
              return (
                title: e.title,
                highlight: priceStr,
                imageUrl: e.imageUrl,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ExperienceDetailsScreen(experience: e),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
        ],
        if (_adventureExperiences.isNotEmpty &&
            advCategoryNames.length > 1) ...[
          SizedBox(
            height: 30,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: advCategoryNames.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final cat = advCategoryNames[idx];
                final isSelected = _selectedAdvCategory == cat;
                return InkWell(
                  onTap: () => setState(() => _selectedAdvCategory = cat),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFE11D48)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFFE11D48)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSelected
                              ? Colors.white
                              : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (adventureServices.isNotEmpty) ...[
          const Text(
            'Adventure Services',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 238,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: adventureServices.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, idx) {
                final service = adventureServices[idx];
                final cityName = UserSession().selectedCity.trim();
                return Container(
                  width: 242,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: () => ServiceSubservicesSheet.show(
                        context,
                        service: service,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(12),
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 120,
                                  child: service.effectiveImageUrl.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: service.effectiveImageUrl,
                                          fit: BoxFit.cover,
                                          fadeInDuration: const Duration(
                                            milliseconds: 120,
                                          ),
                                          placeholder: (_, _) => Container(
                                            color: const Color(0xFFF1F5F9),
                                          ),
                                          errorWidget: (_, _, _) => Container(
                                            color: const Color(0xFF0F172A),
                                            child: const Icon(
                                              Icons.explore_rounded,
                                              color: Colors.white70,
                                              size: 36,
                                            ),
                                          ),
                                        )
                                      : Container(
                                          color: const Color(0xFF0F172A),
                                          child: const Icon(
                                            Icons.explore_rounded,
                                            color: Colors.white70,
                                            size: 36,
                                          ),
                                        ),
                                ),
                              ),
                              if (cityName.isNotEmpty)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.65,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.location_on_rounded,
                                          color: Colors.white,
                                          size: 10,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          cityName,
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
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE11D48),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'SERVICE',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'ADVENTURE SERVICE',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Color(0xFFE11D48),
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        service.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF0F172A),
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        service.shortDescription.isNotEmpty
                                            ? service.shortDescription
                                            : 'Explore packages & activities',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        service.subServices.isNotEmpty
                                            ? '${service.subServices.length} Options'
                                            : 'On Request',
                                        style: const TextStyle(
                                          color: Color(0xFF0F172A),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE11D48),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: const Text(
                                          'Book',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_adventureExperiences.isEmpty && adventureServices.isEmpty)
          InkWell(
            onTap: () => MainNavScreen.switchToAdventure(context),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  _buildCategoryPhotoThumb(
                    _categoryImageBySlug('adventure'),
                    const Color(0xFFE11D48),
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Explore Adventure Passes',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Discover outdoor trips & verified instructors',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE11D48),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Explore',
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
          )
        else if (experiences.isEmpty && _adventureExperiences.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'No activities in "$_selectedAdvCategory"',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                InkWell(
                  onTap: () => setState(() => _selectedAdvCategory = 'All'),
                  child: const Text(
                    'Show All',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFE11D48),
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (experiences.isNotEmpty)
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: experiences.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, idx) {
              final exp = experiences[idx];
              return Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ExperienceDetailsScreen(experience: exp),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(14),
                              ),
                              child: AdventureCardImageCarousel(
                                images: exp.photos,
                                height: 165,
                                fallbackColor: const Color(0xFF0F172A),
                                fallbackIcon: Icons.paragliding_rounded,
                                dotsBottom: 10,
                                counterBottom: 10,
                                counterLeft: 10,
                              ),
                            ),
                            Positioned(
                              top: 10,
                              left: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.location_on_rounded,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      exp.city,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (exp.badge.isNotEmpty)
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE11D48),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    exp.badge,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      exp.category.toUpperCase(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFFE11D48),
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                  if (exp.duration.isNotEmpty)
                                    Text(
                                      exp.duration,
                                      style: const TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                exp.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (exp.tagline.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  exp.tagline,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Starting at',
                                        style: TextStyle(
                                          color: Color(0xFF64748B),
                                          fontSize: 10.5,
                                        ),
                                      ),
                                      Text(
                                        '₹${exp.startingPrice.toStringAsFixed(0)}',
                                        style: const TextStyle(
                                          color: Color(0xFF0F172A),
                                          fontSize: 17,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE11D48),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Book Now',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        SizedBox(width: 4),
                                        Icon(
                                          Icons.arrow_forward_rounded,
                                          color: Colors.white,
                                          size: 14,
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
          ),
      ],
    );
  }
}

class _UnifiedSearchItem {
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final String categorySlug;
  final String imageUrl;
  final String actionLabel;
  final Color categoryColor;
  final VoidCallback onTap;

  const _UnifiedSearchItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.categorySlug,
    required this.imageUrl,
    required this.actionLabel,
    required this.categoryColor,
    required this.onTap,
  });
}

class _VoiceSearchSheet extends StatefulWidget {
  const _VoiceSearchSheet({
    required this.accentColor,
    required this.suggestions,
    required this.onResult,
  });

  final Color accentColor;
  final List<String> suggestions;
  final ValueChanged<String> onResult;

  @override
  State<_VoiceSearchSheet> createState() => _VoiceSearchSheetState();
}

class _VoiceSearchSheetState extends State<_VoiceSearchSheet>
    with SingleTickerProviderStateMixin {
  final SpeechToText _speech = SpeechToText();
  late final AnimationController _pulseController;

  bool _isListening = false;
  bool _permissionDenied = false;
  bool _permanentlyDenied = false;
  bool _speechUnavailable = false;
  bool _submitted = false;
  String _recognizedText = '';
  String _statusText = 'Initializing microphone...';

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    _startVoiceRecognition();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _speech.stop();
    super.dispose();
  }

  Future<void> _startVoiceRecognition() async {
    if (!mounted) return;
    setState(() {
      _permissionDenied = false;
      _permanentlyDenied = false;
      _speechUnavailable = false;
      _recognizedText = '';
      _statusText = 'Checking microphone permission...';
    });

    final status = await Permission.microphone.request();
    if (!mounted) return;

    if (!status.isGranted) {
      setState(() {
        _isListening = false;
        _permissionDenied = true;
        _permanentlyDenied = status.isPermanentlyDenied;
        _statusText = status.isPermanentlyDenied
            ? 'Microphone permission is disabled in Settings.'
            : 'Microphone permission is needed for voice search.';
      });
      return;
    }

    final available = await _speech.initialize(
      onStatus: (s) {
        if (!mounted) return;
        if (s == 'done' || s == 'notListening') {
          setState(() {
            _isListening = false;
            if (_recognizedText.trim().isEmpty && !_submitted) {
              _statusText = 'Didn\'t catch that. Tap the mic to try again.';
            }
          });
        }
      },
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _isListening = false;
          _statusText = 'Could not recognize speech. Tap the mic to retry.';
        });
      },
    );

    if (!mounted) return;
    if (!available) {
      setState(() {
        _isListening = false;
        _speechUnavailable = true;
        _statusText =
            'Speech recognition is unavailable on this device right now.';
      });
      return;
    }

    setState(() {
      _isListening = true;
      _statusText = 'Listening... Speak now';
    });

    await _speech.listen(
      onResult: (result) {
        if (!mounted || _submitted) return;
        final words = result.recognizedWords.trim();
        setState(() {
          _recognizedText = words;
        });
        if (result.finalResult && words.isNotEmpty) {
          _submitted = true;
          _speech.stop();
          widget.onResult(words);
        }
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenFor: const Duration(seconds: 12),
        pauseFor: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      if (!mounted) return;
      final words = _recognizedText.trim();
      if (words.isNotEmpty && !_submitted) {
        _submitted = true;
        widget.onResult(words);
      } else {
        setState(() {
          _isListening = false;
          _statusText = 'Tap the mic to start listening';
        });
      }
    } else {
      await _startVoiceRecognition();
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeMicColor = _isListening
        ? const Color(0xFFE11D48)
        : widget.accentColor;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        28 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Voice Search',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                onPressed: () {
                  _speech.stop();
                  Navigator.pop(context);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: _toggleListening,
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = _isListening
                    ? 1.0 + (_pulseController.value * 0.14)
                    : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      color: activeMicColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: activeMicColor.withValues(
                            alpha: _isListening ? 0.35 : 0.22,
                          ),
                          blurRadius: _isListening ? 22 : 12,
                          spreadRadius: _isListening ? 4 : 0,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                      color: Colors.white,
                      size: 38,
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _recognizedText.isNotEmpty ? '"$_recognizedText"' : _statusText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: _recognizedText.isNotEmpty ? 16 : 14,
              fontWeight: _recognizedText.isNotEmpty
                  ? FontWeight.w700
                  : FontWeight.w600,
              color: const Color(0xFF0F172A),
            ),
          ),
          if (_recognizedText.isNotEmpty && _isListening) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _toggleListening,
              icon: const Icon(Icons.search_rounded, size: 18),
              label: const Text('Search Now'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFE11D48),
              ),
            ),
          ],
          if (_permissionDenied || _speechUnavailable) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_permanentlyDenied)
                  OutlinedButton(
                    onPressed: openAppSettings,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0F172A),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Open Settings'),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: _startVoiceRecognition,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Try Again'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0F172A),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (widget.suggestions.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              'Or tap a popular search:',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: widget.suggestions.map((phrase) {
                return ActionChip(
                  label: Text(
                    phrase,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  backgroundColor: const Color(0xFFF1F5F9),
                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  onPressed: () {
                    _submitted = true;
                    _speech.stop();
                    widget.onResult(phrase);
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}
