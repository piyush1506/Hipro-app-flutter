import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../models/ecommerce_product_model.dart';

class FreshInBasketProductDetailScreen extends StatefulWidget {
  final EcommerceProduct product;
  final double initialQuantity;
  final Color themeColor;
  final ValueChanged<double>? onQuantityChanged;
  final VoidCallback? onViewCart;
  final List<EcommerceProduct> relatedProducts;

  const FreshInBasketProductDetailScreen({
    super.key,
    required this.product,
    this.initialQuantity = 0,
    this.themeColor = const Color(0xFF15803D),
    this.onQuantityChanged,
    this.onViewCart,
    this.relatedProducts = const [],
  });

  @override
  State<FreshInBasketProductDetailScreen> createState() =>
      _FreshInBasketProductDetailScreenState();
}

class _FreshInBasketProductDetailScreenState
    extends State<FreshInBasketProductDetailScreen> {
  late double _quantity;

  @override
  void initState() {
    super.initState();
    _quantity = widget.initialQuantity;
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

  String _formatMoney(double amount) {
    if ((amount - amount.roundToDouble()).abs() < 0.0001) {
      return amount.round().toString();
    }
    return amount.toStringAsFixed(2);
  }

  void _updateQuantity(double next) {
    setState(() {
      _quantity = next;
    });
    widget.onQuantityChanged?.call(next);
  }

  void _increment() {
    final p = widget.product;
    if (!p.inStock) return;
    if (_quantity <= 0.0001) {
      _updateQuantity(p.minimumQuantity);
      return;
    }
    final next = _quantity + p.quantityStep;
    if (p.hasStockLimit && next > p.stock + 0.0001) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Only ${_formatQty(p.stock)} ${p.unit} of ${p.name} available.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _updateQuantity(p.clampQuantity(next));
  }

  void _decrement() {
    final p = widget.product;
    if (_quantity <= p.minimumQuantity + 0.0001) {
      _updateQuantity(0);
      return;
    }
    _updateQuantity(p.clampQuantity(_quantity - p.quantityStep));
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final hasDiscount = product.mrp > product.price && product.discountPercent > 0;
    final savings = (product.mrp - product.price).clamp(0.0, double.infinity);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_quantity);
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: Color(0xFF0F172A),
            ),
            onPressed: () => Navigator.of(context).pop(_quantity),
          ),
          title: Text(
            product.category.isNotEmpty ? product.category : 'FreshInBasket',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          actions: [
            if (_quantity > 0 && widget.onViewCart != null)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop(_quantity);
                    widget.onViewCart?.call();
                  },
                  icon: Icon(
                    Icons.shopping_bag_outlined,
                    size: 18,
                    color: widget.themeColor,
                  ),
                  label: Text(
                    'Cart',
                    style: TextStyle(
                      color: widget.themeColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Hero Product Image Card
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: product.imageUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: product.imageUrl,
                              height: 250,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => Shimmer.fromColors(
                                baseColor: const Color(0xFFE2E8F0),
                                highlightColor: const Color(0xFFF8FAFC),
                                child: Container(
                                  height: 250,
                                  color: Colors.white,
                                ),
                              ),
                              errorWidget: (_, _, _) => Container(
                                height: 250,
                                color: const Color(0xFFF1F5F9),
                                child: const Icon(
                                  Icons.shopping_basket_outlined,
                                  size: 48,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            )
                          : Container(
                              height: 250,
                              color: const Color(0xFFF1F5F9),
                              child: const Icon(
                                Icons.shopping_basket_outlined,
                                size: 48,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                    ),
                    if (hasDiscount)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: widget.themeColor,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${product.discountPercent.toInt()}% OFF',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    if (!product.inStock)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFECACA)),
                          ),
                          child: const Text(
                            'OUT OF STOCK',
                            style: TextStyle(
                              color: Color(0xFFDC2626),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 2. Main Info & Pricing Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (product.category.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: widget.themeColor.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              product.category,
                              style: TextStyle(
                                color: widget.themeColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const Spacer(),
                        if (product.rating > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: widget.themeColor,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  product.rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                if (product.reviewsCount > 0) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${product.reviewsCount})',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.name,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pack / Unit: ${product.unit}',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${_formatMoney(product.price)}',
                          style: TextStyle(
                            color: widget.themeColor,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (product.mrp > product.price) ...[
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              '₹${_formatMoney(product.mrp)}',
                              style: const TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 14,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Save ₹${_formatMoney(savings)}',
                                style: TextStyle(
                                  color: widget.themeColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (product.taxPercentage > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Inclusive of ${product.taxPercentage.toStringAsFixed(0)}% applicable taxes',
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _infoChip(
                          icon: product.inStock
                              ? Icons.check_circle_outline_rounded
                              : Icons.cancel_outlined,
                          label: product.inStock ? 'In Stock' : 'Out of Stock',
                          color: product.inStock
                              ? widget.themeColor
                              : const Color(0xFFDC2626),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 3. Description Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: widget.themeColor,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Product Details',
                          style: TextStyle(
                            color: Color(0xFF0F172A),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.description.trim().isNotEmpty
                          ? product.description.trim()
                          : '${product.name} (${product.unit}) — Freshly sourced under ${product.category.isNotEmpty ? product.category : 'FreshInBasket'}.',
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),

              // 4. Related Products
              if (widget.relatedProducts.isNotEmpty) ...[
                const SizedBox(height: 18),
                const Text(
                  'More in FreshInBasket',
                  style: TextStyle(
                    color: Color(0xFF0F172A),
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 155,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.relatedProducts.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, idx) {
                      final rel = widget.relatedProducts[idx];
                      return InkWell(
                        onTap: () {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => FreshInBasketProductDetailScreen(
                                product: rel,
                                themeColor: widget.themeColor,
                                relatedProducts: widget.relatedProducts
                                    .where((p) => p.id != rel.id)
                                    .toList(),
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 118,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(11),
                                ),
                                child: CachedNetworkImage(
                                  imageUrl: rel.imageUrl,
                                  height: 82,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, _, _) => Container(
                                    height: 82,
                                    color: const Color(0xFFF1F5F9),
                                    child: const Icon(
                                      Icons.shopping_basket_outlined,
                                      color: Color(0xFF94A3B8),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rel.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '₹${_formatMoney(rel.price)} / ${rel.unit}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: widget.themeColor,
                                      ),
                                    ),
                                  ],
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
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _quantity > 0
                          ? '${_formatQty(_quantity)} ${product.unit}'
                          : 'Price (${product.unit})',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      _quantity > 0
                          ? '₹${_formatMoney(product.price * _quantity)}'
                          : '₹${_formatMoney(product.price)}',
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _quantity <= 0.0001
                      ? SizedBox(
                          height: 46,
                          child: ElevatedButton.icon(
                            onPressed: product.inStock ? _increment : null,
                            icon: const Icon(
                              Icons.add_shopping_cart_rounded,
                              size: 18,
                            ),
                            label: Text(
                              product.inStock
                                  ? 'Add to Basket'
                                  : 'Out of Stock',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: widget.themeColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 46,
                                decoration: BoxDecoration(
                                  color: widget.themeColor,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    InkWell(
                                      onTap: _decrement,
                                      borderRadius:
                                          const BorderRadius.horizontal(
                                            left: Radius.circular(12),
                                          ),
                                      child: const SizedBox(
                                        width: 44,
                                        height: 46,
                                        child: Icon(
                                          Icons.remove,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Center(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            '${_formatQty(_quantity)} ${product.unit}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: _increment,
                                      borderRadius:
                                          const BorderRadius.horizontal(
                                            right: Radius.circular(12),
                                          ),
                                      child: const SizedBox(
                                        width: 44,
                                        height: 46,
                                        child: Icon(
                                          Icons.add,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (widget.onViewCart != null) ...[
                              const SizedBox(width: 10),
                              SizedBox(
                                height: 46,
                                child: OutlinedButton(
                                  onPressed: () {
                                    Navigator.of(context).pop(_quantity);
                                    widget.onViewCart?.call();
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: widget.themeColor,
                                    side: BorderSide(color: widget.themeColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                  ),
                                  child: const Text(
                                    'View Cart',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
