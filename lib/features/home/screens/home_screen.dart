import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/network/api_client.dart';
import '../../../core/session/user_session.dart';
import '../../../core/widgets/chat_sheet.dart';
import '../../../core/widgets/promo_slider.dart';
import '../../../main.dart';
import '../../inspections/models/request_model.dart';
import '../../inspections/screens/customer_requests_screen.dart';
import '../../navigation/main_nav_screen.dart';
import '../../offers/models/offer_model.dart';
import '../../offers/screens/offers_screen.dart';
import '../../quotations/models/quotation_model.dart';
import '../../quotations/screens/quotation_details_screen.dart';
import '../../quotations/screens/quotation_screen.dart';
import '../../district/data/ent_api_service.dart';
import '../../district/models/experience_model.dart';
import '../../district/screens/experience_details_screen.dart';
import '../../platform/data/freshinbasket_api_service.dart';
import '../../platform/models/ecommerce_product_model.dart';
import '../../services/models/service_model.dart';
import '../../services/screens/my_direct_bookings_screen.dart';
import '../../services/widgets/service_subservices_sheet.dart';
import '../../platform/screens/ecommerce_module_screen.dart';
import '../data/service_api_service.dart';
import '../models/slide_model.dart';
import '../../../core/widgets/city_selection_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onOpenDrawer, this.onSwitchTab});

  final VoidCallback? onOpenDrawer;
  final ValueChanged<int>? onSwitchTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _searchQuery = '';
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  Timer? _searchDebounceTimer;
  late Future<List<ServiceItem>> _servicesFuture;
  late Future<List<SlideItem>> _slidesFuture;
  late Future<List<OfferItem>> _offersFuture;
  List<EcommerceProduct> _fibProducts = FreshInBasketApiService.cachedProducts;
  List<ExperienceItem> _adventureExperiences = EntApiService.cachedExperiences;
  final ServiceApiService _apiService = ServiceApiService(ApiClient());
  bool _isServicesExpanded = true;
  String? _dismissedQuotationId;
  List<ServiceItem> _loadedServices = [];

  // Super-App Unified Search State
  String _selectedSearchFilter = 'All';
  int _searchPlaceholderIndex = 0;
  Timer? _searchPlaceholderTimer;
  final List<String> _searchPlaceholders = [
    'Search "Civil Construction"...',
    'Search "Fresh Fruits & Veggies"...',
    'Search "Desert Safari & Camping"...',
    'Search "Waterproofing & Leakage"...',
    'Search "AC Repair & Plumbing"...',
  ];

  Future<List<ServiceItem>> _fetchServices({bool forceRefresh = false}) {
    final currentCity = UserSession().selectedCity;
    return _apiService.fetchServices(
      city: currentCity,
      forceRefresh: forceRefresh,
    );
  }

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode();
    _servicesFuture = _fetchServices();
    _slidesFuture = _apiService.fetchSlides(section: 'services');
    _offersFuture = _apiService.fetchOffers(section: 'services');
    _loadFreshInBasketProducts();
    _loadAdventureExperiences();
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

  void _onCityChanged() {
    if (mounted) {
      _reloadServices();
    }
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _searchPlaceholderTimer?.cancel();
    _searchFocusNode.dispose();
    UserSession().selectedCityNotifier.removeListener(_onCityChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _reloadServices({bool refreshSlides = false}) {
    setState(() {
      _servicesFuture = _fetchServices(forceRefresh: true);
      if (refreshSlides) {
        _slidesFuture = _apiService.fetchSlides(
          section: 'services',
          forceRefresh: true,
        );
      }
      _offersFuture = _apiService.fetchOffers(
        section: 'services',
        forceRefresh: true,
      );
    });
    _loadFreshInBasketProducts();
    _loadAdventureExperiences();
  }

  Future<void> _loadFreshInBasketProducts() async {
    try {
      final products = await FreshInBasketApiService().fetchProducts();
      if (mounted && products.isNotEmpty) {
        setState(() {
          _fibProducts = products;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadAdventureExperiences() async {
    try {
      final exps = await EntApiService().fetchExperiences();
      if (mounted && exps.isNotEmpty) {
        setState(() {
          _adventureExperiences = exps;
        });
      }
    } catch (_) {}
  }

  static bool _isVegetableProduct(String name) {
    final lower = name.toLowerCase();
    const vegKeywords = [
      'tomato', 'potato', 'onion', 'spinach', 'palak', 'chilli', 'chili', 'mirch',
      'coriander', 'dhaniya', 'kheera', 'cucumber', 'cauliflower', 'gobi', 'gobhi',
      'cabbage', 'patta', 'bhindi', 'lady finger', 'okra', 'pea', 'peas', 'matar',
      'capsicum', 'shimla', 'carrot', 'gajar', 'ginger', 'adrak', 'garlic', 'lehsun',
      'methi', 'fenugreek', 'lauki', 'gourd', 'brinjal', 'baingan', 'eggplant',
      'radish', 'mooli', 'beetroot', 'chukandar', 'lemon', 'nimbu', 'mushroom',
      'broccoli', 'beans', 'vegetable', 'veggie'
    ];
    return vegKeywords.any((k) => lower.contains(k));
  }

  static bool _isFruitProduct(String name) {
    final lower = name.toLowerCase();
    const fruitKeywords = [
      'apple', 'banana', 'orange', 'mango', 'grape', 'grapes', 'pomegranate',
      'anar', 'papaya', 'guava', 'amrood', 'watermelon', 'tarbooj', 'muskmelon',
      'kharbuja', 'pineapple', 'kiwi', 'strawberry', 'fruit', 'chikoo', 'sapota',
      'pear', 'nashpati', 'plum', 'peach', 'cherry'
    ];
    return fruitKeywords.any((k) => lower.contains(k));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: Stack(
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
              color: const Color(0xFF0F172A),
              backgroundColor: Colors.white,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Top Header: User Profile Avatar & Name + Location Dropdown
                    _buildHindustanHeader(context),

                    const SizedBox(height: 12),

                    // 2. Search Bar: Professional search bar with QR Scan & Mic
                    _buildEnhancedSearchBar(),

                    const SizedBox(height: 14),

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
                        return _buildQuotationReceivedAlertCard(latestQuote);
                      },
                    ),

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
                                const Expanded(
                                  child: Text(
                                    'Could not load services from backend',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: _reloadServices,
                                  child: const Text('Retry'),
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
                          return _buildUnifiedSearchResultsSection(allServices);
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Dynamic Hero Banner ("Build Your Dream with Hipro")
                            _buildHeroBanner(context),

                            const SizedBox(height: 20),

                            // 2. Explore Categories (4 pastel cards in a row)
                            _buildExploreCategoriesSection(context),

                            const SizedBox(height: 20),

                            // 3. Quick Access (5 rounded shortcut cards)
                            _buildQuickAccessSection(context),

                            const SizedBox(height: 20),

                            // 4. Side-by-Side Dual Feature Cards (Popular Services & Fresh Picks)
                            _buildDualFeatureCards(context),

                            const SizedBox(height: 22),

                            // 5. Full Services Directory
                            _buildCategoryDirectory(allServices),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(19),
              ),
              border: Border(
                bottom: BorderSide(
                  color: const Color(0xFF1864E8).withValues(alpha: 0.15),
                  width: 0.8,
                ),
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
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt_rounded, color: Colors.white, size: 13),
                      SizedBox(width: 3),
                      Text(
                        'NEW QUOTATION',
                        style: TextStyle(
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
                const Expanded(
                  child: Text(
                    'You have received a quotation',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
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
        : 'User';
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
            onTap: widget.onOpenDrawer ?? () => widget.onSwitchTab?.call(2),
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 19,
                    backgroundColor: const Color(0xFFF1F5F9),
                    foregroundImage: (photo != null && photo.isNotEmpty)
                        ? NetworkImage(photo)
                        : null,
                    child: (photo == null || photo.isEmpty) && initials.isEmpty
                        ? const Icon(
                            Icons.person_rounded,
                            size: 20,
                            color: Color(0xFF475569),
                          )
                        : Text(
                            initials.isEmpty ? 'U' : initials,
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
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
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Everything You Need, In One App',
                        style: TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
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
        // Location Dropdown (replaces notification bell & profile avatar)
        InkWell(
          onTap: () => CitySelectionSheet.show(context),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  color: Color(0xFF0F172A),
                  size: 15,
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
                          color: Color(0xFF0F172A),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Color(0xFF64748B),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // 3. Dynamic Hero Banner (admin-managed slides with static fallback)
  Widget _buildHeroBanner(BuildContext context) {
    return FutureBuilder<List<SlideItem>>(
      future: _slidesFuture,
      initialData: ServiceApiService.getCachedSlides(section: 'services'),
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
          return _buildHeroBannerSkeleton();
        }

        if (slides.isNotEmpty) {
          return PromoSlider(
            slides: slides,
            height: 170,
            showContent: false,
            overlayDots: true,
            activeDotColor: Colors.white,
            onSwitchTab: widget.onSwitchTab,
          );
        }

        return _buildFallbackHeroBanner(context);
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
          borderRadius: BorderRadius.circular(22),
        ),
      ),
    );
  }

  Widget _buildFallbackHeroBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 165,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: const Color(0xFF20458B),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF214C97).withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // Construction & Modern Villa Image on the Right
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: MediaQuery.of(context).size.width * 0.54,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=1000&q=80',
                    fit: BoxFit.cover,
                    placeholder: (_, _) =>
                        Container(color: const Color(0xFF20458B)),
                    errorWidget: (_, _, _) =>
                        Container(color: const Color(0xFF20458B)),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF20458B),
                          const Color(0xFF20458B).withValues(alpha: 0.35),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.40, 1.0],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Left Content: Headline + Subtitle + Button
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: -0.4,
                        height: 1.15,
                      ),
                      children: [
                        TextSpan(text: 'Build Your Dream\nwith '),
                        TextSpan(
                          text: 'Hipro',
                          style: TextStyle(color: Color(0xFFFFC51A)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Construction • Renovation • Maintenance',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => widget.onSwitchTab?.call(1),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Explore Services',
                            style: TextStyle(
                              color: Color(0xFF10337A),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: Color(0xFF10337A),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Dynamic Gateways for FreshInBasket
  void _showFreshInBasketSheet(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const EcommerceModuleScreen(
          categorySlug: 'freshinbasket',
          categoryTitle: 'FreshInBasket',
          themeColor: Color(0xFF2E7D32),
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
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1.0),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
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
                          _searchPlaceholders[_searchPlaceholderIndex],
                          key: ValueKey<int>(_searchPlaceholderIndex),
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

  void _showVoiceSearchSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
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
              const SizedBox(height: 18),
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
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF64748B),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F172A).withValues(alpha: 0.25),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.mic_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Listening for services, products or experiences...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Speak clearly or tap any suggested phrase below:',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children:
                    [
                      'Waterproofing',
                      'Civil Construction',
                      'Fresh Apples',
                      'Organic Milk',
                      'Casual Shirts',
                      'Desert Safari',
                      'Plumbing Repair',
                    ].map((phrase) {
                      return ActionChip(
                        label: Text(
                          phrase,
                          style: const TextStyle(
                            fontSize: 12.5,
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
                          Navigator.pop(context);
                          _searchDebounceTimer?.cancel();
                          _searchController.text = phrase;
                          _searchController.selection =
                              TextSelection.fromPosition(
                                TextPosition(offset: phrase.length),
                              );
                          FocusScope.of(context).unfocus();
                          setState(() => _searchQuery = phrase);
                        },
                      );
                    }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  // 1. Explore Categories (3 cards: Hipro, FreshInBasket, Adventure)
  Widget _buildExploreCategoriesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Explore Categories',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.3,
              ),
            ),
            InkWell(
              onTap: () => widget.onSwitchTab?.call(1),
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View All',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                    SizedBox(width: 3),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 13,
                      color: Color(0xFF1D4ED8),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildExploreCategoryCard(
              title: 'Hipro',
              subtitle: 'Construction & Home Services',
              bgColor: const Color(0xFFEFF6FF),
              borderColor: const Color(0xFFDBEAFE),
              arrowBgColor: const Color(0xFF2563EB),
              icon: const _HiproCategoryIcon(size: 40),
              onTap: () => widget.onSwitchTab?.call(1),
            ),
            const SizedBox(width: 10),
            _buildExploreCategoryCard(
              title: 'FreshInBasket',
              subtitle: 'Fruits & Vegetables',
              bgColor: const Color(0xFFF0FDF4),
              borderColor: const Color(0xFFDCFCE7),
              arrowBgColor: const Color(0xFF059669),
              icon: const _FreshCategoryIcon(size: 40),
              onTap: () => _showFreshInBasketSheet(context),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildExploreCategoryCard(
          title: 'Adventure',
          subtitle: 'Travel & Local Experiences',
          bgColor: const Color(0xFFFFFBEB),
          borderColor: const Color(0xFFFEF3C7),
          arrowBgColor: const Color(0xFFD97706),
          icon: const _AdventureCategoryIcon(size: 38),
          onTap: () => MainNavScreen.switchToAdventure(context),
          isWide: true,
        ),
      ],
    );
  }

  Widget _buildExploreCategoryCard({
    required String title,
    required String subtitle,
    required Color bgColor,
    required Color borderColor,
    required Color arrowBgColor,
    required Widget icon,
    required VoidCallback onTap,
    bool isWide = false,
  }) {
    final cardContent = Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.0),
      ),
      child: isWide
          ? Row(
              children: [
                icon,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: arrowBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    icon,
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: arrowBgColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
    );

    final tapWidget = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: cardContent,
    );

    return isWide ? tapWidget : Expanded(child: tapWidget);
  }

  // 2. Quick Access (My Requests, My Orders, Offers & Deals, Reviews, Support)
  Widget _buildQuickAccessSection(BuildContext context) {
    final items = [
      {
        'title': 'My Requests',
        'icon': Icons.assignment_outlined,
        'color': const Color(0xFF2563EB),
        'onTap': () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const CustomerRequestsScreen(),
            ),
          );
        },
      },
      {
        'title': 'My Orders',
        'icon': Icons.shopping_bag_outlined,
        'color': const Color(0xFF2563EB),
        'onTap': () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const MyDirectBookingsScreen(),
            ),
          );
        },
      },
      {
        'title': 'Offers & Deals',
        'icon': Icons.percent_rounded,
        'color': const Color(0xFF2563EB),
        'onTap': () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (context) => const OffersScreen()));
        },
      },
      {
        'title': 'Reviews',
        'icon': Icons.star_rounded,
        'color': const Color(0xFFF59E0B),
        'onTap': () => _showReviewsSheet(context),
      },
      {
        'title': 'Support',
        'icon': Icons.headset_mic_outlined,
        'color': const Color(0xFF2563EB),
        'onTap': () {
          ChatSheet.show(
            context,
            title: 'Hipro Support 24/7',
            subtitle: 'Real-time support & project consultation',
          );
        },
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Access',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: List.generate(items.length, (index) {
            final item = items[index];
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: index < items.length - 1 ? 6 : 0,
                ),
                child: InkWell(
                  onTap: item['onTap'] as VoidCallback,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item['icon'] as IconData,
                          size: 24,
                          color: item['color'] as Color,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item['title'] as String,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFF334155),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  // 3. Side-by-Side Dual Feature Cards
  Widget _buildDualFeatureCards(BuildContext context) {
    return Row(
      children: [
        // Card 1: Popular Services – Hipro
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFDBEAFE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Popular Services – Hipro',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      onTap: () => widget.onSwitchTab?.call(1),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View All',
                            style: TextStyle(
                              color: Color(0xFF1D4ED8),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 10,
                            color: Color(0xFF1D4ED8),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: 'https://images.unsplash.com/photo-1618221195710-dd6b41faaea6?auto=format&fit=crop&w=400&q=80',
                        width: 58,
                        height: 58,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => Container(color: Colors.white),
                        errorWidget: (_, _, _) => Container(
                          width: 58,
                          height: 58,
                          color: Colors.white,
                          child: const Icon(
                            Icons.home_work_outlined,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Interior Design &\nHome Renovation',
                            style: TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          const Row(
                            children: [
                              Icon(
                                Icons.star_rounded,
                                color: Color(0xFFF59E0B),
                                size: 12,
                              ),
                              SizedBox(width: 2),
                              Text(
                                '4.8 (1.2k)',
                                style: TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ElevatedButton(
                            onPressed: () => widget.onSwitchTab?.call(1),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1D4ED8),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            child: const Text(
                              'Book Now',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        // Card 2: Fresh Picks – FreshInBasket
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFDCFCE7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Fresh Picks – FreshInBasket',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      onTap: () => _showFreshInBasketSheet(context),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'View All',
                            style: TextStyle(
                              color: Color(0xFF15803D),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(width: 2),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 10,
                            color: Color(0xFF15803D),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: 'https://images.unsplash.com/photo-1610832958506-aa56368176cf?auto=format&fit=crop&w=400&q=80',
                        width: 58,
                        height: 58,
                        fit: BoxFit.cover,
                        placeholder: (_, _) => Container(color: Colors.white),
                        errorWidget: (_, _, _) => Container(
                          width: 58,
                          height: 58,
                          color: Colors.white,
                          child: const Icon(
                            Icons.shopping_basket_outlined,
                            color: Color(0xFF15803D),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Fresh Fruits &\nVegetables',
                            style: TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              height: 1.15,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          const Row(
                            children: [
                              Icon(
                                Icons.star_rounded,
                                color: Color(0xFFF59E0B),
                                size: 12,
                              ),
                              SizedBox(width: 2),
                              Text(
                                '4.7 (856)',
                                style: TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ElevatedButton(
                            onPressed: () => _showFreshInBasketSheet(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF15803D),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            child: const Text(
                              'Shop Now',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showReviewsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              children: [
                Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 30),
                SizedBox(width: 8),
                Text(
                  '4.8',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF0F172A),
                  ),
                ),
                SizedBox(width: 8),
                Text(
                  '• 1,240+ Verified Customer Reviews',
                  style: TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildReviewItem(
              'Rajesh Sharma',
              'Electrical & Switchboard Repair',
              'Engineer arrived within 45 mins. Very polite and thoroughly fixed all loose connections.',
              5,
            ),
            const Divider(height: 20),
            _buildReviewItem(
              'Priya Verma',
              'Plumbing & Water Leakage',
              'Clean workmanship. Transparent pricing with complete digital quote receipt.',
              5,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewItem(
    String author,
    String service,
    String text,
    int stars,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              author,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
            Row(
              children: List.generate(
                stars,
                (_) => const Icon(
                  Icons.star_rounded,
                  size: 14,
                  color: Color(0xFFF59E0B),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          service,
          style: const TextStyle(
            color: Color(0xFF1864E8),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          text,
          style: const TextStyle(color: Color(0xFF475569), fontSize: 12.5),
        ),
      ],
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
            'No results found for "$_searchQuery"',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Try searching for home services, fresh fruits, or adventures',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 12,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Popular categories you can try:',
            style: TextStyle(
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
            children:
                [
                  'Civil Construction',
                  'Waterproofing',
                  'Fresh Apples',
                  'Organic Milk',
                  'House Painting',
                  'AC Repair',
                  'Desert Safari',
                  'Electrical Repairs',
                ].map((tag) {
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
                      _searchController.selection = TextSelection.fromPosition(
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
            label: const Text(
              'View All Categories',
              style: TextStyle(fontWeight: FontWeight.w700),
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
                  'Search Results ($totalCount)',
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
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  'Clear Search',
                  style: TextStyle(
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
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: item.onTap,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Thumbnail Image
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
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
          '$label ($count)',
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
      String subSummary = s.shortDescription;
      if (query.isNotEmpty) {
        final matchedSubs = s.subServices
            .where(
              (sub) =>
                  sub.name.toLowerCase().contains(query) ||
                  sub.desc.toLowerCase().contains(query),
            )
            .toList();
        if (matchedSubs.isNotEmpty) {
          subSummary =
              'Includes: ${matchedSubs.take(2).map((x) => x.name).join(", ")}';
        }
      }
      return _UnifiedSearchItem(
        id: 'srv_${s.id}',
        title: s.name,
        subtitle: subSummary.isNotEmpty
            ? subSummary
            : 'Verified Hipro engineering service',
        category: 'Hipro Services',
        categorySlug: 'services',
        imageUrl: s.effectiveImageUrl,
        actionLabel: 'Book',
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
              final isVeg = t.startsWith('veg') ||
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
              final isFruit = t.startsWith('fruit') ||
                  t == 'fal' ||
                  t == 'fruits';
              if (isFruit) {
                return cat.contains('fruit') ||
                    tag.contains('fruit') ||
                    _isFruitProduct(name);
              }
              // Dairy category & synonyms
              final isDairy = t == 'dairy' ||
                  t == 'milk' ||
                  t == 'doodh' ||
                  t == 'paneer';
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
        .where((t) =>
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
            t != 'at')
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
        // Top 3 High-Priority Services
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFDDE5FF)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF10183F).withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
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
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFDDE5FF)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10183F).withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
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
                                ? 'Show Less'
                                : 'View All (${gridServices.length} Services)',
                            style: const TextStyle(
                              color: Color(0xFF0753ED),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            _isServicesExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: const Color(0xFF0753ED),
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
        borderRadius: BorderRadius.circular(16),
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
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFF),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFDDE5FF)),
                  ),
                  padding: EdgeInsets.zero,
                  child: CachedNetworkImage(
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
                service.name,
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
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          ServiceSubservicesSheet.show(context, service: service);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFF),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFDDE5FF)),
                  ),
                  padding: EdgeInsets.zero,
                  child: CachedNetworkImage(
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
                service.name,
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
}

class _HiproCategoryIcon extends StatelessWidget {
  const _HiproCategoryIcon({this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _HiproCategoryIconPainter()),
    );
  }
}

class _HiproCategoryIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final wallPaint = Paint()..color = const Color(0xFF60A5FA);
    final darkWallPaint = Paint()..color = const Color(0xFF3B82F6);
    final roofPaint = Paint()..color = const Color(0xFF1D4ED8);
    final windowPaint = Paint()..color = const Color(0xFF1E3A8A);

    // Main house (left/center)
    final mainRoof = Path()
      ..moveTo(w * 0.12, h * 0.45)
      ..lineTo(w * 0.45, h * 0.20)
      ..lineTo(w * 0.78, h * 0.45)
      ..close();
    canvas.drawPath(mainRoof, roofPaint);

    final mainWall = Rect.fromLTRB(w * 0.18, h * 0.44, w * 0.72, h * 0.90);
    canvas.drawRRect(
      RRect.fromRectAndRadius(mainWall, const Radius.circular(2)),
      wallPaint,
    );

    // Secondary taller side wing
    final sideRoof = Path()
      ..moveTo(w * 0.55, h * 0.30)
      ..lineTo(w * 0.88, h * 0.12)
      ..lineTo(w * 0.98, h * 0.22)
      ..lineTo(w * 0.70, h * 0.38)
      ..close();
    canvas.drawPath(sideRoof, roofPaint);

    final sideWall = Rect.fromLTRB(w * 0.68, h * 0.35, w * 0.94, h * 0.90);
    canvas.drawRRect(
      RRect.fromRectAndRadius(sideWall, const Radius.circular(2)),
      darkWallPaint,
    );

    // Windows on main wall
    final win1 = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.26, h * 0.50, w * 0.14, h * 0.14),
      const Radius.circular(2),
    );
    final win2 = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.48, h * 0.50, w * 0.14, h * 0.14),
      const Radius.circular(2),
    );
    final win3 = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.26, h * 0.70, w * 0.14, h * 0.14),
      const Radius.circular(2),
    );
    final door = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.48, h * 0.68, w * 0.14, h * 0.22),
      const Radius.circular(2),
    );

    canvas.drawRRect(win1, windowPaint);
    canvas.drawRRect(win2, windowPaint);
    canvas.drawRRect(win3, windowPaint);
    canvas.drawRRect(door, windowPaint);

    // Windows on side wall
    final win4 = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.75, h * 0.42, w * 0.12, h * 0.14),
      const Radius.circular(1.5),
    );
    final win5 = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.75, h * 0.62, w * 0.12, h * 0.14),
      const Radius.circular(1.5),
    );
    canvas.drawRRect(win4, windowPaint);
    canvas.drawRRect(win5, windowPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FreshCategoryIcon extends StatelessWidget {
  const _FreshCategoryIcon({this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _FreshCategoryIconPainter()),
    );
  }
}

class _FreshCategoryIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Green leafy vegetables (broccoli / lettuce heads)
    final leafPaint = Paint()..color = const Color(0xFF22C55E);
    canvas.drawCircle(Offset(w * 0.40, h * 0.32), w * 0.16, leafPaint);
    canvas.drawCircle(Offset(w * 0.58, h * 0.28), w * 0.14, leafPaint);

    // Red tomato
    final redPaint = Paint()..color = const Color(0xFFEF4444);
    canvas.drawCircle(Offset(w * 0.72, h * 0.36), w * 0.12, redPaint);

    // Carrot sticking out
    final carrotPaint = Paint()..color = const Color(0xFFF97316);
    final carrotPath = Path()
      ..moveTo(w * 0.22, h * 0.16)
      ..lineTo(w * 0.32, h * 0.20)
      ..lineTo(w * 0.44, h * 0.45)
      ..lineTo(w * 0.34, h * 0.48)
      ..close();
    canvas.drawPath(carrotPath, carrotPaint);

    // Carrot greens
    final carrotTopPaint = Paint()
      ..color = const Color(0xFF16A34A)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(w * 0.26, h * 0.18),
      Offset(w * 0.18, h * 0.10),
      carrotTopPaint,
    );
    canvas.drawLine(
      Offset(w * 0.28, h * 0.18),
      Offset(w * 0.24, h * 0.08),
      carrotTopPaint,
    );

    // Shopping Cart basket
    final cartPaint = Paint()
      ..color = const Color(0xFF0F766E)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final cartFill = Paint()
      ..color = const Color(0xFFCCFBF1).withValues(alpha: 0.6);

    final basket = Path()
      ..moveTo(w * 0.12, h * 0.42)
      ..lineTo(w * 0.88, h * 0.42)
      ..lineTo(w * 0.78, h * 0.76)
      ..lineTo(w * 0.24, h * 0.76)
      ..close();
    canvas.drawPath(basket, cartFill);
    canvas.drawPath(basket, cartPaint);

    // Basket grid lines
    canvas.drawLine(
      Offset(w * 0.18, h * 0.58),
      Offset(w * 0.83, h * 0.58),
      cartPaint..strokeWidth = 1.4,
    );
    canvas.drawLine(
      Offset(w * 0.42, h * 0.42),
      Offset(w * 0.38, h * 0.76),
      cartPaint,
    );
    canvas.drawLine(
      Offset(w * 0.62, h * 0.42),
      Offset(w * 0.58, h * 0.76),
      cartPaint,
    );

    // Cart wheels
    final wheelPaint = Paint()..color = const Color(0xFF0F766E);
    canvas.drawCircle(Offset(w * 0.32, h * 0.88), w * 0.08, wheelPaint);
    canvas.drawCircle(Offset(w * 0.70, h * 0.88), w * 0.08, wheelPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AdventureCategoryIcon extends StatelessWidget {
  const _AdventureCategoryIcon({this.size = 38});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AdventureCategoryIconPainter()),
    );
  }
}

class _AdventureCategoryIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Golden sun in the background
    final sunPaint = Paint()..color = const Color(0xFFFBBF24);
    canvas.drawCircle(Offset(w * 0.66, h * 0.36), w * 0.18, sunPaint);

    // Sun rays
    final rayPaint = Paint()
      ..color = const Color(0xFFFCD34D)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.66, h * 0.12),
      Offset(w * 0.66, h * 0.04),
      rayPaint,
    );
    canvas.drawLine(
      Offset(w * 0.86, h * 0.22),
      Offset(w * 0.94, h * 0.16),
      rayPaint,
    );
    canvas.drawLine(
      Offset(w * 0.88, h * 0.36),
      Offset(w * 0.96, h * 0.36),
      rayPaint,
    );

    // Left mountain peak (dark slate)
    final leftPeak = Path()
      ..moveTo(w * 0.06, h * 0.88)
      ..lineTo(w * 0.42, h * 0.26)
      ..lineTo(w * 0.74, h * 0.88)
      ..close();
    final leftPaint = Paint()..color = const Color(0xFF334155);
    canvas.drawPath(leftPeak, leftPaint);

    // Left peak snow cap
    final leftSnow = Path()
      ..moveTo(w * 0.42, h * 0.26)
      ..lineTo(w * 0.52, h * 0.44)
      ..lineTo(w * 0.46, h * 0.40)
      ..lineTo(w * 0.42, h * 0.45)
      ..lineTo(w * 0.36, h * 0.40)
      ..lineTo(w * 0.32, h * 0.44)
      ..close();
    canvas.drawPath(leftSnow, Paint()..color = Colors.white);

    // Right mountain peak (overlapping, lighter slate)
    final rightPeak = Path()
      ..moveTo(w * 0.36, h * 0.88)
      ..lineTo(w * 0.68, h * 0.36)
      ..lineTo(w * 0.96, h * 0.88)
      ..close();
    final rightPaint = Paint()..color = const Color(0xFF475569);
    canvas.drawPath(rightPeak, rightPaint);

    // Right peak snow cap
    final rightSnow = Path()
      ..moveTo(w * 0.68, h * 0.36)
      ..lineTo(w * 0.77, h * 0.50)
      ..lineTo(w * 0.72, h * 0.46)
      ..lineTo(w * 0.68, h * 0.51)
      ..lineTo(w * 0.62, h * 0.46)
      ..lineTo(w * 0.58, h * 0.50)
      ..close();
    canvas.drawPath(rightSnow, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
