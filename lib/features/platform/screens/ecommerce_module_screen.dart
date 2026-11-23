import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/session/user_session.dart';
import '../data/platform_api_service.dart';
import '../models/ecommerce_product_model.dart';
import 'freshinbasket_checkout_screen.dart';
import 'freshinbasket_orders_screen.dart';

class EcommerceModuleScreen extends StatefulWidget {
  final String categorySlug;
  final String categoryTitle;
  final Color themeColor;

  const EcommerceModuleScreen({
    super.key,
    required this.categorySlug,
    required this.categoryTitle,
    this.themeColor = const Color(0xFF2E7D32),
  });

  @override
  State<EcommerceModuleScreen> createState() => _EcommerceModuleScreenState();
}

class _EcommerceModuleScreenState extends State<EcommerceModuleScreen> {
  final PlatformApiService _apiService = PlatformApiService();
  late Future<PlatformFeedResponse?> _feedFuture;

  String _selectedTag = 'All';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final Map<String, double> _cartQuantities = {};

  @override
  void initState() {
    super.initState();
    _feedFuture = _apiService.fetchCategoryFeed(widget.categorySlug);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  int get _cartItemCount =>
      _cartQuantities.values.where((quantity) => quantity > 0.0001).length;

  String _formatQty(double quantity) {
    if ((quantity - quantity.roundToDouble()).abs() < 0.0001) {
      return quantity.round().toString();
    }
    return quantity
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _formatMoney(double amount) {
    if ((amount - amount.roundToDouble()).abs() < 0.0001) {
      return amount.round().toString();
    }
    return amount.toStringAsFixed(2);
  }

  void _setQuantity(EcommerceProduct product, double quantity) {
    setState(() {
      _cartQuantities[product.id] = product.clampQuantity(quantity);
    });
  }

  void _incrementQuantity(EcommerceProduct product) {
    final current = _cartQuantities[product.id] ?? 0;
    if (current <= 0.0001) {
      _setQuantity(product, product.minimumQuantity);
      return;
    }

    final next = current + product.quantityStep;
    if (product.hasStockLimit && next > product.stock + 0.0001) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Only ${_formatQty(product.stock)} ${product.unit} of ${product.name} available.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _setQuantity(product, next);
  }

  void _decrementQuantity(EcommerceProduct product) {
    final current = _cartQuantities[product.id] ?? 0;
    if (current <= 0.0001) return;

    final next = current - product.quantityStep;
    if (next < product.minimumQuantity - 0.0001) {
      setState(() => _cartQuantities.remove(product.id));
      return;
    }
    _setQuantity(product, next);
  }

  void _showCartCheckoutSheet(List<EcommerceProduct> allProducts) {
    final navigator = Navigator.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final cartProducts = allProducts
              .where((p) => (_cartQuantities[p.id] ?? 0) > 0.0001)
              .toList();
          final total = cartProducts.fold<double>(
            0.0,
            (sum, p) => sum + (p.price * (_cartQuantities[p.id] ?? 0)),
          );

          return Container(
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${widget.categoryTitle} Basket',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const Divider(),
                if (cartProducts.isEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('Your basket is empty.')),
                  ),
                ] else ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: cartProducts.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final item = cartProducts[idx];
                        final qty =
                            _cartQuantities[item.id] ?? item.minimumQuantity;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CachedNetworkImage(
                                  imageUrl: item.imageUrl,
                                  width: 44,
                                  height: 44,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      '₹${item.price.toStringAsFixed(item.price == item.price.roundToDouble() ? 0 : 2)} / ${item.unit}',
                                      style: const TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      _decrementQuantity(item);
                                      setSheetState(() {});
                                    },
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Text(
                                      '${_formatQty(qty)}${item.unit.trim().isNotEmpty ? ' ${item.unit.trim()}' : ''}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.add_circle_outline,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      _incrementQuantity(item);
                                      setSheetState(() {});
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(),
                  // Express Delivery & Address Info
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: Color(0xFFEAB308),
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Live delivery slot assigned by FreshInBasket',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              size: 13,
                              color: Color(0xFF1864E8),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Delivering to: ${UserSession().selectedCity.isNotEmpty ? UserSession().selectedCity : "Bhilwara, Rajasthan"}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF475569),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Items Subtotal',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '₹${_formatMoney(total)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: widget.themeColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Taxes and delivery are calculated from FreshInBasket at checkout.',
                    style: TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (cartProducts.isEmpty) return;
                        final quantities = Map<String, double>.from(
                          _cartQuantities,
                        );
                        Navigator.pop(ctx);
                        navigator.push(
                          MaterialPageRoute(
                            builder: (context) => FreshInBasketCheckoutScreen(
                              categorySlug: widget.categorySlug,
                              categoryTitle: widget.categoryTitle,
                              cartProducts: cartProducts,
                              cartQuantities: quantities,
                              themeColor: widget.themeColor,
                              onOrderPlaced: () {
                                setState(_cartQuantities.clear);
                              },
                              onQuantitiesChanged: (updated) {
                                if (!mounted) return;
                                setState(() {
                                  _cartQuantities
                                    ..clear()
                                    ..addAll(updated);
                                });
                              },
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.themeColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Proceed to Checkout',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Color(0xFF0F172A),
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.categoryTitle,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            Row(
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  size: 11,
                  color: Color(0xFF1864E8),
                ),
                const SizedBox(width: 2),
                Text(
                  UserSession().selectedCity.isNotEmpty
                      ? UserSession().selectedCity
                      : 'Bhilwara',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (widget.categorySlug.toLowerCase().contains('freshinbasket'))
            IconButton(
              icon: const Icon(
                Icons.receipt_long_outlined,
                color: Color(0xFF0F172A),
              ),
              tooltip: 'My Orders',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FreshInBasketOrdersScreen(
                      themeColor: widget.themeColor,
                    ),
                  ),
                );
              },
            ),
          Stack(
            children: [
              IconButton(
                icon: const Icon(
                  Icons.shopping_bag_outlined,
                  color: Color(0xFF0F172A),
                ),
                onPressed: () async {
                  final feed = await _feedFuture;
                  if (feed != null && mounted) {
                    _showCartCheckoutSheet(feed.products);
                  }
                },
              ),
              if (_cartItemCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: widget.themeColor,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '$_cartItemCount',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: FutureBuilder<PlatformFeedResponse?>(
        future: _feedFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2.5),
            );
          }

          final feed = snapshot.data;
          final products = feed?.products ?? [];

          // Filter by tag & search with smart category & synonym awareness
          final filtered = products.where((p) {
            final cat = p.category.toLowerCase();
            final tag = p.tag.toLowerCase();
            final name = p.name.toLowerCase();
            final desc = p.description.toLowerCase();

            // 1. Tag selection filter (if user selected a specific chip like 'Vegetables', 'Fruits')
            if (_selectedTag != 'All') {
              final sel = _selectedTag.toLowerCase();
              final matchesTag = cat.contains(sel) ||
                  sel.contains(cat) ||
                  tag.contains(sel) ||
                  sel.contains(tag);
              if (!matchesTag) return false;
            }

            // 2. Query filter
            if (_searchQuery.isNotEmpty) {
              final raw = _searchQuery.toLowerCase().trim();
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
                      t != 'an')
                  .toList();

              if (tokens.isEmpty) return true;

              final matches = tokens.any((t) {
                // Direct property match
                if (name.contains(t) ||
                    desc.contains(t) ||
                    cat.contains(t) ||
                    tag.contains(t)) {
                  return true;
                }

                // Vegetable synonyms & category match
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

                // Fruit synonyms & category match
                final isFruit = t.startsWith('fruit') ||
                    t == 'fal' ||
                    t == 'fruits';
                if (isFruit) {
                  return cat.contains('fruit') ||
                      tag.contains('fruit') ||
                      _isFruitProduct(name);
                }

                // Dairy synonyms & category match
                final isDairy = t == 'dairy' ||
                    t == 'milk' ||
                    t == 'doodh' ||
                    t == 'paneer' ||
                    t == 'dahi' ||
                    t == 'curd' ||
                    t == 'butter';
                if (isDairy) {
                  return cat.contains('dairy') ||
                      cat.contains('milk') ||
                      name.contains('milk') ||
                      name.contains('paneer');
                }

                return false;
              });

              if (!matches) return false;
            }
            return true;
          }).toList();

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _feedFuture = _apiService.fetchCategoryFeed(
                  widget.categorySlug,
                );
              });
              await _feedFuture;
            },
            color: widget.themeColor,
            backgroundColor: Colors.white,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                // 1. Search Input (scrolls naturally with page)
                SliverToBoxAdapter(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    child: Container(
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) =>
                            setState(() => _searchQuery = val.trim()),
                        decoration: InputDecoration(
                          hintText: 'Search in ${widget.categoryTitle}...',
                          hintStyle: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 13,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: Color(0xFF64748B),
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: Color(0xFF64748B),
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ),
                ),

                // 2. Horizontal Category Filter Pills (pinned for easy switching)
                if (feed != null && feed.tags.isNotEmpty)
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _CategoryPillsHeaderDelegate(
                      height: 44,
                      child: Container(
                        color: Colors.white,
                        height: 44,
                        alignment: Alignment.centerLeft,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: feed.tags.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            final tag = feed.tags[idx];
                            final isSelected = tag == _selectedTag;
                            return ChoiceChip(
                              label: Text(tag),
                              selected: isSelected,
                              onSelected: (val) {
                                if (val) setState(() => _selectedTag = tag);
                              },
                              selectedColor: widget.themeColor.withValues(
                                alpha: 0.14,
                              ),
                              backgroundColor: const Color(0xFFF8FAFC),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? widget.themeColor
                                    : const Color(0xFF475569),
                                fontWeight: isSelected
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                fontSize: 12,
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? widget.themeColor
                                    : const Color(0xFFE2E8F0),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                // 3. Promotional Slide/Banner (scrolls away flexibly with products)
                if (feed != null &&
                    feed.banner != null &&
                    feed.banner!['imageUrl'] != null &&
                    feed.banner!['imageUrl'].toString().isNotEmpty &&
                    _searchQuery.isEmpty &&
                    _selectedTag == 'All')
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          children: [
                            CachedNetworkImage(
                              imageUrl: feed.banner!['imageUrl'],
                              height: 125,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => Container(
                                height: 125,
                                color: widget.themeColor.withValues(alpha: 0.1),
                              ),
                              errorWidget: (_, _, _) => const SizedBox.shrink(),
                            ),
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.black.withValues(alpha: 0.55),
                                      Colors.transparent,
                                    ],
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                  ),
                                ),
                              ),
                            ),
                            if (feed.banner!['title'] != null &&
                                feed.banner!['title'].toString().isNotEmpty)
                              Positioned(
                                bottom: 12,
                                left: 14,
                                right: 14,
                                child: Text(
                                  feed.banner!['title'].toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 6)),

                // 4. Product Grid / Empty States
                if (products.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 48,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Could not load ${widget.categoryTitle} products',
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _feedFuture = _apiService.fetchCategoryFeed(
                                  widget.categorySlug,
                                );
                              });
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: widget.themeColor,
                            ),
                            child: const Text(
                              'Retry',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (filtered.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 48,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No products found matching "$_searchQuery"',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.80,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                      delegate: SliverChildBuilderDelegate(
                        (context, idx) {
                          final product = filtered[idx];
                          final qty = _cartQuantities[product.id] ?? 0;

                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.02),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Compact Thumbnail with Badge
                                Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius:
                                          const BorderRadius.vertical(
                                        top: Radius.circular(14),
                                      ),
                                      child: CachedNetworkImage(
                                        imageUrl: product.imageUrl,
                                        height: 88,
                                        width: double.infinity,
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
                                                height: 88,
                                                color: Colors.white,
                                              ),
                                            ),
                                        errorWidget: (_, _, _) => Container(
                                          height: 88,
                                          color: const Color(0xFFF1F5F9),
                                          child: const Icon(
                                            Icons.image_not_supported_outlined,
                                            color: Colors.grey,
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
                                            horizontal: 5,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEF4444),
                                            borderRadius:
                                                BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            '${product.discountPercent.toInt()}% OFF',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),

                                // Details (flexible and safely bounded)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      9,
                                      6,
                                      9,
                                      8,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              product.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF0F172A),
                                                height: 1.2,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              product.unit,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Color(0xFF64748B),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              children: [
                                                Text(
                                                  '₹${_formatMoney(product.price)}',
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: widget.themeColor,
                                                  ),
                                                ),
                                                if (product.mrp >
                                                    product.price) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '₹${_formatMoney(product.mrp)}',
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      color: Color(0xFF94A3B8),
                                                      decoration:
                                                          TextDecoration
                                                              .lineThrough,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ],
                                        ),

                                        // Add to Cart Button or Stepper
                                        qty == 0
                                            ? SizedBox(
                                                width: double.infinity,
                                                height: 28,
                                                child: OutlinedButton(
                                                  onPressed: product.inStock
                                                      ? () =>
                                                          _incrementQuantity(
                                                            product,
                                                          )
                                                      : null,
                                                  style:
                                                      OutlinedButton.styleFrom(
                                                    foregroundColor:
                                                        widget.themeColor,
                                                    side: BorderSide(
                                                      color: widget.themeColor,
                                                      width: 1.2,
                                                    ),
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            7,
                                                          ),
                                                    ),
                                                    padding: EdgeInsets.zero,
                                                  ),
                                                  child: Text(
                                                    product.inStock
                                                        ? 'ADD'
                                                        : 'OUT OF STOCK',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : Container(
                                                height: 28,
                                                decoration: BoxDecoration(
                                                  color: widget.themeColor,
                                                  borderRadius:
                                                      BorderRadius.circular(7),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    InkWell(
                                                      borderRadius:
                                                          const BorderRadius
                                                              .horizontal(
                                                        left: Radius.circular(
                                                          7,
                                                        ),
                                                      ),
                                                      onTap: () =>
                                                          _decrementQuantity(
                                                            product,
                                                          ),
                                                      child: const Padding(
                                                        padding:
                                                            EdgeInsets.symmetric(
                                                          horizontal: 7,
                                                          vertical: 4,
                                                        ),
                                                        child: Icon(
                                                          Icons.remove,
                                                          size: 14,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 2,
                                                        ),
                                                        child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Text(
                                                            '${_formatQty(qty)}${product.unit.trim().isNotEmpty ? ' ${product.unit.trim()}' : ''}',
                                                            style:
                                                                const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              fontSize: 11.5,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    InkWell(
                                                      borderRadius:
                                                          const BorderRadius
                                                              .horizontal(
                                                        right: Radius.circular(
                                                          7,
                                                        ),
                                                      ),
                                                      onTap: () =>
                                                          _incrementQuantity(
                                                            product,
                                                          ),
                                                      child: const Padding(
                                                        padding:
                                                            EdgeInsets.symmetric(
                                                          horizontal: 7,
                                                          vertical: 4,
                                                        ),
                                                        child: Icon(
                                                          Icons.add,
                                                          size: 14,
                                                          color: Colors.white,
                                                        ),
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
                          );
                        },
                        childCount: filtered.length,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),

      // Floating Cart Summary Bar
      bottomSheet: _cartItemCount > 0
          ? Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: SafeArea(
                top: false,
                child: ElevatedButton(
                  onPressed: () async {
                    final feed = await _feedFuture;
                    if (feed != null && mounted) {
                      _showCartCheckoutSheet(feed.products);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.themeColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.shopping_bag_outlined, size: 18),
                          const SizedBox(width: 8),
                          Text(
                            '$_cartItemCount item${_cartItemCount > 1 ? 's' : ''} added',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const Row(
                        children: [
                          Text(
                            'View Basket',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 16),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _CategoryPillsHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  const _CategoryPillsHeaderDelegate({
    required this.height,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(covariant _CategoryPillsHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}
