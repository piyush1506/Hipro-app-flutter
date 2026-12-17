import 'package:flutter/material.dart';
import '../../../core/session/user_session.dart';
import '../data/ent_api_service.dart';
import '../models/adventure_category_model.dart';
import '../models/experience_model.dart';
import '../widgets/adventure_card_image_carousel.dart';
import '../widgets/experience_booking_sheet.dart';
import 'experience_details_screen.dart';

class AdventureCategoriesScreen extends StatefulWidget {
  final VoidCallback? onOpenDrawer;
  final String initialCategory;

  const AdventureCategoriesScreen({
    super.key,
    this.onOpenDrawer,
    this.initialCategory = 'All',
  });

  @override
  State<AdventureCategoriesScreen> createState() => _AdventureCategoriesScreenState();
}

class _AdventureCategoriesScreenState extends State<AdventureCategoriesScreen> {
  late String _selectedCategory;
  String _selectedCity = 'All';
  List<ExperienceItem> _backendExperiences = [];
  List<AdventureCategory> _dynamicCategories = [];
  List<String> _cities = ['All'];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    final initialCity = UserSession().selectedCity.trim();
    _selectedCity = initialCity.isEmpty ? 'All' : initialCity;
    _cities = ['All', if (_selectedCity != 'All') _selectedCity];
    _fetchData();
    UserSession().selectedCityNotifier.addListener(_onAppCityChanged);
  }

  @override
  void dispose() {
    UserSession().selectedCityNotifier.removeListener(_onAppCityChanged);
    super.dispose();
  }

  void _onAppCityChanged() {
    final rawCity = UserSession().selectedCity.trim();
    final nextCity = rawCity.isEmpty ? 'All' : rawCity;
    if (!mounted || nextCity == _selectedCity) return;
    setState(() => _selectedCity = nextCity);
    _fetchData();
  }

  void _onSelectCity(String city) {
    if (city == _selectedCity) return;
    setState(() => _selectedCity = city);
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final city = _selectedCity == 'All' ? null : _selectedCity;
      final results = await Future.wait([
        EntApiService().fetchExperiences(city: city),
        EntApiService().fetchDynamicCategories(city: city),
        EntApiService().fetchCities(),
      ]);
      if (mounted) {
        final experiences = results[0] as List<ExperienceItem>;
        final categories = results[1] as List<AdventureCategory>;
        final cities = results[2] as List<String>;
        setState(() {
          _backendExperiences = experiences;
          final normalized = <String>['All', ...cities.where((c) => c.toLowerCase() != 'all')];
          final selected = _selectedCity;
          _cities = (selected != 'All' && !normalized.contains(selected))
              ? <String>['All', selected, ...normalized.where((c) => c != 'All')]
              : normalized;
          if (categories.isNotEmpty) {
            _dynamicCategories = categories;
            if (_selectedCategory != 'All' &&
                !categories.any((c) => c.name.toLowerCase() == _selectedCategory.toLowerCase())) {
              _selectedCategory = 'All';
            }
          }
        });
      }
    } catch (_) {
      // Backend unavailable; keep current data.
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<ExperienceItem> get _itemsForCategory {
    final all = _backendExperiences;

    return all.where((e) {
      final matchesCategory = _selectedCategory == 'All' ||
          e.category.toLowerCase() == _selectedCategory.toLowerCase() ||
          e.categoryId.toLowerCase() == _selectedCategory.toLowerCase() ||
          _dynamicCategories.any((dc) =>
              dc.name.toLowerCase() == _selectedCategory.toLowerCase() &&
              (dc.id.toLowerCase() == e.categoryId.toLowerCase() ||
                  dc.slug.toLowerCase() == e.categoryId.toLowerCase()));
      final matchesCity =
          _selectedCity == 'All' || e.city.toLowerCase() == _selectedCity.toLowerCase();
      return matchesCategory && matchesCity;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _itemsForCategory;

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
            : null,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Adventure Categories',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            Text(
              'Choose your thrill & explore verified packages',
              style: TextStyle(
                color: Color(0xFF64748B),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Horizontal Category Strip
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _dynamicCategories.length + 1,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    final isSelected = _selectedCategory == 'All';
                    return InkWell(
                      onTap: () => setState(() => _selectedCategory = 'All'),
                      borderRadius: BorderRadius.circular(24),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected ? const Color(0xFFE11D48) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isSelected ? const Color(0xFFE11D48) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.grid_view_rounded,
                              size: 18,
                              color: isSelected ? Colors.white : const Color(0xFF475569),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'All',
                              style: TextStyle(
                                color: isSelected ? Colors.white : const Color(0xFF334155),
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                  final cat = _dynamicCategories[i - 1];
                  final isSelected = cat.name.toLowerCase() == _selectedCategory.toLowerCase();
                  const Color catColor = Color(0xFFE11D48);

                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedCategory = cat.name;
                      });
                    },
                    borderRadius: BorderRadius.circular(24),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? catColor
                            : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isSelected ? catColor : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            cat.iconData,
                            size: 18,
                            color: isSelected ? Colors.white : const Color(0xFF475569),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            cat.name,
                            style: TextStyle(
                              color: isSelected ? Colors.white : const Color(0xFF334155),
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // City selector filter chips
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                const Text(
                  'City: ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF64748B),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _cities.map((city) {
                        final isSel = _selectedCity == city;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(city),
                            selected: isSel,
                            showCheckmark: false,
                            onSelected: (val) {
                              if (val) _onSelectCity(city);
                            },
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                              color: isSel ? const Color(0xFFE11D48) : const Color(0xFF64748B),
                            ),
                            selectedColor: const Color(0xFFFFF1F2),
                            backgroundColor: const Color(0xFFF8FAFC),
                            side: BorderSide(
                              color: isSel ? const Color(0xFFFDA4AF) : const Color(0xFFE2E8F0),
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // Experiences List
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFFE11D48)),
                  )
                : items.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFF1F2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.paragliding_rounded,
                                size: 36,
                                color: Color(0xFFE11D48),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No $_selectedCategory in $_selectedCity',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Try selecting "All" cities to view available adventures',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                        itemCount: items.length,
                        itemBuilder: (context, idx) {
                          final exp = items[idx];
                          return _buildAdventureCard(exp);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdventureCard(ExperienceItem exp) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ExperienceDetailsScreen(experience: exp),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Stack
            Stack(
              children: [
                AdventureCardImageCarousel(
                  images: exp.photos,
                  height: 175,
                  showDarkOverlay: true,
                  fallbackColor: const Color(0xFFE2E8F0),
                  fallbackIcon: Icons.broken_image_rounded,
                  dotsBottom: 58,
                  counterTop: 42,
                  counterRight: 12,
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: exp.badge.isEmpty
                      ? const SizedBox.shrink()
                      : Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFE11D48), Color(0xFFF97316)],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            exp.badge.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.location_on_rounded, size: 12, color: Colors.white),
                        const SizedBox(width: 3),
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
                Positioned(
                  bottom: 12,
                  left: 14,
                  right: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exp.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 15, color: Color(0xFFE11D48)),
                          const SizedBox(width: 3),
                          Text(
                            '${exp.rating}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '(${exp.reviewsCount} reviews)',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11,
                            ),
                          ),
                          const Spacer(),
                          const Icon(Icons.timer_outlined, size: 13, color: Colors.white70),
                          const SizedBox(width: 3),
                          Text(
                            exp.duration,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Bottom Content
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Starting from',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Row(
                          children: [
                            Text(
                              '₹${exp.startingPrice.toInt()}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            if (exp.originalPrice != null) ...[
                              const SizedBox(width: 6),
                              Text(
                                '₹${exp.originalPrice!.toInt()}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  decoration: TextDecoration.lineThrough,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                            const Text(
                              ' / person',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => ExperienceBookingSheet(experience: exp),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE11D48),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Book Pass',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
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
}
