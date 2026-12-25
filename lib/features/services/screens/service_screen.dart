import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/i18n/app_translations.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/user_session.dart';
import '../../../core/widgets/app_ui.dart';
import '../../../core/widgets/chat_sheet.dart';
import '../../../core/widgets/city_selection_sheet.dart';
import '../../home/data/service_api_service.dart';
import '../data/cart_service.dart';
import '../models/service_model.dart';
import '../widgets/cart_sheet.dart';
import '../widgets/service_subservices_sheet.dart';
import 'create_inspection_screen.dart';

class ServicesScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;

  const ServicesScreen({super.key, this.onOpenDrawer});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen>
    with WidgetsBindingObserver {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  DateTime _lastResumeSync = DateTime.fromMillisecondsSinceEpoch(0);

  late Future<List<ServiceItem>> _servicesFuture;
  final ServiceApiService _apiService = ServiceApiService(ApiClient());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _servicesFuture = _apiService.fetchServices(
      city: UserSession().selectedCity,
      forceRefresh: true,
    );
    UserSession().selectedCityNotifier.addListener(_onCityChanged);
  }

  void _onCityChanged() {
    if (mounted) _reloadServices();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final now = DateTime.now();
      if (now.difference(_lastResumeSync).inSeconds >= 2) {
        _lastResumeSync = now;
        _reloadServices();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    UserSession().selectedCityNotifier.removeListener(_onCityChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _reloadServices() {
    setState(() {
      _servicesFuture = _apiService.fetchServices(
        city: UserSession().selectedCity,
        forceRefresh: true,
      );
    });
  }

  Future<void> _showEmergencyServicePicker(List<ServiceItem> services) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.72,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.bolt_rounded,
                    color: Color(0xFFE11D48),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppTranslations.tr('Book a Service Now'),
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        AppTranslations.tr('Pick a service and book a visit'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Color(0xFF64748B)),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (services.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    AppTranslations.tr('No services available right now.'),
                    style: const TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: services.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final service = services[idx];
                    return InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        ServiceSubservicesSheet.show(
                          context,
                          service: service,
                          initialMode: BookingMode.instant,
                        );
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: service.effectiveImageUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: service.effectiveImageUrl,
                                        width: 44,
                                        height: 44,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, _, _) => const Icon(
                                          Icons.home_repair_service_rounded,
                                          color: Color(0xFFE11D48),
                                          size: 20,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.home_repair_service_rounded,
                                        color: Color(0xFFE11D48),
                                        size: 20,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppTranslations.serviceTitle(
                                      service.name,
                                      service.titleHi,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  if (service.shortDescription.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      AppTranslations.serviceDescription(
                                        service.shortDescription,
                                        service.descriptionHi,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE11D48),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                AppTranslations.tr('Book'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyBookingBanner(List<ServiceItem> services) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF1F2), Color(0xFFFFE4E6)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECDD3)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showEmergencyServicePicker(services),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE11D48),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.bolt_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppTranslations.tr('Need Urgent Help?'),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF881337),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        AppTranslations.tr(
                          'Book an emergency instant service visit now',
                        ),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF9F1239),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE11D48),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    AppTranslations.tr('Book Now'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (context, _, _) => _buildLocalizedScaffold(context),
    );
  }

  Widget _buildLocalizedScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: widget.onOpenDrawer != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded, size: 24),
                color: const Color(0xFF0F172A),
                onPressed: widget.onOpenDrawer,
              )
            : (Navigator.of(context).canPop()
                  ? IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                      ),
                      color: const Color(0xFF0F172A),
                      onPressed: () => Navigator.of(context).pop(),
                    )
                  : null),
        title: GestureDetector(
          onTap: ServiceApiService.hasMultipleCities
              ? () => CitySelectionSheet.show(context)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTranslations.tr('Services'),
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 12,
                    color: Color(0xFF475569),
                  ),
                  const SizedBox(width: 2),
                  ValueListenableBuilder<String>(
                    valueListenable: UserSession().selectedCityNotifier,
                    builder: (context, city, _) => Text(
                      city.isNotEmpty
                          ? city
                          : AppTranslations.tr('Select Location'),
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (ServiceApiService.hasMultipleCities) ...[
                    const SizedBox(width: 1),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 14,
                      color: Color(0xFF475569),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.chat_outlined,
              color: Color(0xFF475569),
              size: 21,
            ),
            tooltip: AppTranslations.tr('Chat with Expert'),
            onPressed: () {
              ChatSheet.show(
                context,
                title: 'Hipro Service Expert',
                subtitle: 'Tell us what you need help with',
                contextType: 'SERVICE',
              );
            },
          ),
          ListenableBuilder(
            listenable: CartService.instance,
            builder: (context, _) {
              final count = CartService.instance.count;
              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.shopping_bag_outlined,
                      color: Color(0xFF0F172A),
                      size: 21,
                    ),
                    tooltip: AppTranslations.tr('View Cart'),
                    onPressed: () => CartSheet.show(context),
                  ),
                  if (count > 0)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xFFE11D48),
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '$count',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: Color(0xFF64748B),
              size: 21,
            ),
            tooltip: AppTranslations.tr('Refresh Services'),
            onPressed: _reloadServices,
          ),
        ],
        centerTitle: false,
      ),
      floatingActionButton: Material(
        color: const Color(0xFF2563EB),
        borderRadius: BorderRadius.circular(20),
        elevation: 3,
        shadowColor: const Color(0xFF2563EB).withValues(alpha: 0.28),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            ChatSheet.show(
              context,
              title: 'Hipro Service Expert',
              subtitle: 'Tell us what you need help with',
              contextType: 'SERVICE',
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.chat_bubble_rounded,
                  size: 14,
                  color: Colors.white,
                ),
                const SizedBox(width: 5),
                Text(
                  AppTranslations.tr('Chat with Expert'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: FutureBuilder<List<ServiceItem>>(
        future: _servicesFuture,
        initialData: ServiceApiService.getCachedServices(
          UserSession().selectedCity,
        ),
        builder: (context, snapshot) {
          final rawServices = snapshot.data ?? [];
          if (snapshot.connectionState == ConnectionState.waiting &&
              rawServices.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF1864E8)),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFEF2F2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.cloud_off_rounded,
                        color: Color(0xFFEF4444),
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppTranslations.tr('Failed to load services'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${snapshot.error}'.replaceAll('Exception: ', ''),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: _reloadServices,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(AppTranslations.tr('Try Again')),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1864E8),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final services = rawServices.where((s) {
            final lower = s.name.toLowerCase();
            return !lower.contains('adventure') &&
                !lower.contains('entertainment') &&
                !lower.contains('district');
          }).toList();
          final dynamicCategories = ['All', ...services.map((s) => s.name)];

          // Filter by category and search query
          final filteredServices = services.where((item) {
            final matchesCategory =
                _selectedCategory == 'All' ||
                item.name == _selectedCategory ||
                item.name.toLowerCase().contains(
                  _selectedCategory.toLowerCase(),
                );

            final matchesSearch =
                _searchQuery.isEmpty ||
                item.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                AppTranslations.serviceTitle(item.name, item.titleHi)
                    .toLowerCase()
                    .contains(_searchQuery.toLowerCase()) ||
                item.shortDescription.toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ) ||
                AppTranslations.serviceDescription(
                  item.shortDescription,
                  item.descriptionHi,
                ).toLowerCase().contains(_searchQuery.toLowerCase());

            return matchesCategory && matchesSearch;
          }).toList();

          return RefreshIndicator(
            onRefresh: () async {
              _reloadServices();
              await _servicesFuture;
            },
            color: const Color(0xFF2563EB),
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFF0F6FF),
                    Color(0xFFF8FAFC),
                    Color(0xFFFFFFFF),
                  ],
                ),
              ),
              child: Column(
                children: [
                  // Blue Gradient Search & Category Filter Header (matching My Bookings design)
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF0B5CE8), Color(0xFF1D4ED8)],
                      ),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(24),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1864E8).withValues(alpha: 0.22),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      children: [
                        // Clean Minimalist Search Bar
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0F172A)
                                    .withValues(alpha: 0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) =>
                                setState(() => _searchQuery = val.trim()),
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              hintText: AppTranslations.tr(
                                'Search services, repairs, waterproofing...',
                              ),
                              hintStyle: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w400,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: Color(0xFF64748B),
                                size: 22,
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      splashRadius: 18,
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: Color(0xFF94A3B8),
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Category Horizontal Filter Pills (Dynamic from backend)
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: dynamicCategories.length,
                            separatorBuilder: (_, index) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final cat = dynamicCategories[index];
                              final isSelected = cat == _selectedCategory;
                              return InkWell(
                                onTap: () =>
                                    setState(() => _selectedCategory = cat),
                                borderRadius: BorderRadius.circular(20),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.white.withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      cat == 'All'
                                          ? AppTranslations.tr('All services')
                                          : AppTranslations.serviceTitle(cat),
                                      style: TextStyle(
                                        color: isSelected
                                            ? const Color(0xFF0B5CE8)
                                            : Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Services List / Empty State
                  Expanded(
                    child: filteredServices.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(28, 48, 28, 140),
                            children: [
                              Center(
                                child: Container(
                                  width: 72,
                                  height: 72,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFF1F5F9),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.search_off_rounded,
                                    color: Color(0xFF64748B),
                                    size: 34,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                AppTranslations.tr('No Services Found'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? AppTranslations.noServicesMatching(
                                        _searchQuery,
                                      )
                                    : AppTranslations.noServicesUnderCategory(
                                        _selectedCategory,
                                      ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Color(0xFF64748B),
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Center(
                                child: OutlinedButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchQuery = '';
                                      _selectedCategory = 'All';
                                    });
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF0F172A),
                                    side: const BorderSide(
                                      color: Color(0xFFCBD5E1),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 20,
                                      vertical: 11,
                                    ),
                                  ),
                                  child: Text(
                                    AppTranslations.tr('View All Services'),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 140),
                            itemCount: filteredServices.length + 1,
                            separatorBuilder: (_, index) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Hero Banner: Home Services Your Way
                                    Container(
                                      height: 112,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          begin: Alignment.centerLeft,
                                          end: Alignment.centerRight,
                                          colors: [
                                            Color(0xFFEFF6FF),
                                            Color(0xFFDBEAFE),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: const Color(0xFFBFDBFE),
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Stack(
                                        children: [
                                          Positioned(
                                            right: 0,
                                            top: 0,
                                            bottom: 0,
                                            child: Image.asset(
                                              'assets/images/hero.png',
                                              width: 145,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              14,
                                              14,
                                              135,
                                              12,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Text(
                                                  AppTranslations.tr(
                                                    'Home Services\nYour Way',
                                                  ),
                                                  style: const TextStyle(
                                                    color: Color(0xFF0F172A),
                                                    fontSize: 16.5,
                                                    fontWeight: FontWeight.w800,
                                                    height: 1.15,
                                                  ),
                                                ),
                                                const SizedBox(height: 5),
                                                Text(
                                                  AppTranslations.tr(
                                                    'Book directly or get an on-site inspection & quote.',
                                                  ),
                                                  style: TextStyle(
                                                    color: const Color(0xFF334155)
                                                        .withValues(alpha: 0.9),
                                                    fontSize: 10.5,
                                                    height: 1.25,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    // Two mode cards: Direct Booking & Get Inspection & Quote
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Container(
                                            padding: const EdgeInsets.all(11),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEFF6FF),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: const Color(0xFFBFDBFE),
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.all(8),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFF2563EB),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                  ),
                                                  child: const Icon(
                                                    Icons.event_available_rounded,
                                                    color: Colors.white,
                                                    size: 18,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        AppTranslations.tr(
                                                          'Direct Booking',
                                                        ),
                                                        style: const TextStyle(
                                                          color:
                                                              Color(0xFF0F172A),
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        AppTranslations.tr(
                                                          'Book instantly at fixed price',
                                                        ),
                                                        maxLines: 2,
                                                        style: const TextStyle(
                                                          color:
                                                              Color(0xFF475569),
                                                          fontSize: 9.5,
                                                          height: 1.2,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            onTap: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      const CreateInspectionScreen(),
                                                ),
                                              );
                                            },
                                            child: Container(
                                              padding: const EdgeInsets.all(11),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFFFF7ED),
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                border: Border.all(
                                                  color:
                                                      const Color(0xFFFED7AA),
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.all(8),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFFF97316,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                    child: const Icon(
                                                      Icons
                                                          .assignment_outlined,
                                                      color: Colors.white,
                                                      size: 18,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          AppTranslations.tr(
                                                            'Get Inspection',
                                                          ),
                                                          style: const TextStyle(
                                                            color: Color(
                                                              0xFF0F172A,
                                                            ),
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          AppTranslations.tr(
                                                            'Expert visits & sends quote',
                                                          ),
                                                          maxLines: 2,
                                                          style: const TextStyle(
                                                            color: Color(
                                                              0xFF475569,
                                                            ),
                                                            fontSize: 9.5,
                                                            height: 1.2,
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
                                    ),
                                    _buildEmergencyBookingBanner(services),
                                    const SizedBox(height: 14),
                                    Text(
                                      AppTranslations.tr('Popular Services'),
                                      style: const TextStyle(
                                        color: Color(0xFF0F172A),
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                );
                              }
                              final service = filteredServices[index - 1];
                              return AppCard(
                                onTap: () {
                                  ServiceSubservicesSheet.show(
                                    context,
                                    service: service,
                                  );
                                },
                                padding: const EdgeInsets.all(14),
                                borderRadius: 12,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Service Image
                                    GradientIconTile(
                                      size: 82,
                                      iconSize: 34,
                                      borderRadius: 10,
                                      background: const Color(0xFFF1F5F9),
                                      iconColor: const Color(0xFF64748B),
                                      child: CachedNetworkImage(
                                        key: ValueKey(
                                          'srv_${service.id}_${service.effectiveImageUrl}',
                                        ),
                                        imageUrl: service.effectiveImageUrl,
                                        fit: BoxFit.cover,
                                        filterQuality: FilterQuality.high,
                                        fadeInDuration: const Duration(
                                          milliseconds: 120,
                                        ),
                                        fadeOutDuration: const Duration(
                                          milliseconds: 120,
                                        ),
                                        placeholder: (_, _) =>
                                            Shimmer.fromColors(
                                              baseColor: const Color(
                                                0xFFE2E8F0,
                                              ),
                                              highlightColor: const Color(
                                                0xFFF8FAFC,
                                              ),
                                              child: Container(
                                                width: 82,
                                                height: 82,
                                                color: Colors.white,
                                              ),
                                            ),
                                        errorWidget: (_, _, _) => const Icon(
                                          Icons.construction_rounded,
                                          color: Color(0xFF64748B),
                                          size: 32,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),

                                    // Service Content
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            AppTranslations.serviceTitle(
                                              service.name,
                                              service.titleHi,
                                            ),
                                            style: const TextStyle(
                                              color: Color(0xFF0F172A),
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          if (service
                                              .shortDescription
                                              .isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              AppTranslations.serviceDescription(
                                                service.shortDescription,
                                                service.descriptionHi,
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Color(0xFF64748B),
                                                fontSize: 12.5,
                                                height: 1.3,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Builder(
                                            builder: (_) {
                                              final supportsBookNow = service
                                                  .subServices
                                                  .any((s) => s.bookNowEnabled);
                                              return Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 3.5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: supportsBookNow
                                                          ? const Color(0xFFE3EEFF)
                                                          : const Color(0xFFDEF3E4),
                                                      borderRadius:
                                                          BorderRadius.circular(8),
                                                    ),
                                                    child: Text(
                                                      AppTranslations.tr(
                                                        supportsBookNow
                                                            ? 'Book Directly'
                                                            : 'Inspection Required',
                                                      ),
                                                      style: TextStyle(
                                                        color: supportsBookNow
                                                            ? const Color(0xFF0866F5)
                                                            : const Color(0xFF1D7C42),
                                                        fontSize: 10.5,
                                                        fontWeight: FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  const Text(
                                                    '→',
                                                    style: TextStyle(
                                                      color: Color(0xFF0866F5),
                                                      fontSize: 19,
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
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
              ),
            ),
          );
        },
      ),
    );
  }
}
