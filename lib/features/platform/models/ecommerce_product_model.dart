class EcommerceProduct {
  final String id;
  final String name;
  final String category;
  final double price;
  final double mrp;
  final String unit;
  final double rating;
  final int reviewsCount;
  final bool inStock;
  final String tag;
  final String imageUrl;
  final String description;
  final double minOrderQty;
  final double orderStep;
  final double stock;
  final double taxPercentage;

  const EcommerceProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    this.mrp = 0,
    required this.unit,
    this.rating = 4.8,
    this.reviewsCount = 100,
    this.inStock = true,
    this.tag = '',
    this.imageUrl = '',
    this.description = '',
    this.minOrderQty = 0.0,
    this.orderStep = 1.0,
    this.stock = 0.0,
    this.taxPercentage = 0.0,
  });

  double get discountPercent {
    if (mrp > price && mrp > 0) {
      return (((mrp - price) / mrp) * 100).roundToDouble();
    }
    return 0;
  }

  /// FIB measures quantities in the product's unit. A 0.5 kg step must never
  /// be rounded to an integer quantity.
  double get quantityStep => orderStep > 0 ? orderStep : 1.0;

  /// FIB allows min_order_qty to be zero. In that case the first step is the
  /// smallest purchasable quantity.
  double get minimumQuantity {
    if (minOrderQty > 0) return minOrderQty;
    return quantityStep;
  }

  bool get hasStockLimit => stock > 0;

  double clampQuantity(double quantity) {
    var value = quantity;
    if (value < minimumQuantity) value = minimumQuantity;
    if (hasStockLimit && value > stock) value = stock;
    return value;
  }

  factory EcommerceProduct.fromJson(Map<String, dynamic> json) {
    // 1. Price parsing (handles String e.g. "73.00" or num)
    double parsedPrice = 0.0;
    if (json['price'] is num) {
      parsedPrice = (json['price'] as num).toDouble();
    } else if (json['price'] is String) {
      parsedPrice = double.tryParse(json['price'] as String) ?? 0.0;
    }

    // 2. MRP parsing (handles String e.g. "80.00" or num)
    double parsedMrp = parsedPrice;
    if (json['mrp'] is num) {
      parsedMrp = (json['mrp'] as num).toDouble();
    } else if (json['mrp'] is String) {
      parsedMrp = double.tryParse(json['mrp'] as String) ?? parsedPrice;
    }

    // 3. Unit parsing (can be Map e.g. {"name": "kg"} or String)
    String parsedUnit = '1 unit';
    if (json['unit'] is Map) {
      parsedUnit = json['unit']['name']?.toString() ?? '1 unit';
    } else if (json['unit'] is String && (json['unit'] as String).isNotEmpty) {
      parsedUnit = json['unit'] as String;
    } else if (json['unit_name'] != null &&
        json['unit_name'].toString().isNotEmpty) {
      parsedUnit = json['unit_name'].toString();
    }

    // 4. Category parsing (from category_names list or category or section_name)
    String parsedCategory = 'General';
    if (json['category_names'] is List &&
        (json['category_names'] as List).isNotEmpty) {
      final raw = (json['category_names'] as List).first.toString().trim();
      parsedCategory = raw.isNotEmpty
          ? (raw[0].toUpperCase() + raw.substring(1))
          : 'General';
    } else if (json['category'] != null &&
        json['category'].toString().isNotEmpty) {
      parsedCategory = json['category'].toString();
    } else if (json['section_name'] != null &&
        json['section_name'].toString().isNotEmpty) {
      parsedCategory = json['section_name'].toString();
    }

    // 5. Image URL
    String parsedImage =
        json['image_url']?.toString() ??
        json['imageUrl']?.toString() ??
        json['image']?.toString() ??
        '';

    // 6. Stock & inStock
    final stockVal = json['stock'];
    double stock = 0.0;
    bool hasStock = false;
    if (stockVal is num) {
      stock = stockVal.toDouble();
      hasStock = true;
    } else if (stockVal is String) {
      final parsed = double.tryParse(stockVal);
      if (parsed != null) {
        stock = parsed;
        hasStock = true;
      }
    }

    bool inStock = !hasStock || stock > 0;
    if (json['inStock'] != null) {
      inStock = json['inStock'] == true;
    }
    if (json['in_stock'] != null) {
      inStock = json['in_stock'] == true;
    }
    if (json['is_active'] == false) {
      inStock = false;
    }

    // 7. Order step & Min order qty
    double orderStep = 1.0;
    if (json['order_step'] is num) {
      orderStep = (json['order_step'] as num).toDouble();
    } else if (json['order_step'] is String) {
      orderStep = double.tryParse(json['order_step'] as String) ?? 1.0;
    }
    if (orderStep <= 0) orderStep = 1.0;

    double minOrderQty = 0.0;
    if (json['min_order_qty'] is num) {
      minOrderQty = (json['min_order_qty'] as num).toDouble();
    } else if (json['min_order_qty'] is String) {
      minOrderQty = double.tryParse(json['min_order_qty'] as String) ?? 0.0;
    }

    // 8. Tax
    double taxPercentage = 0.0;
    if (json['tax_percentage'] is num) {
      taxPercentage = (json['tax_percentage'] as num).toDouble();
    } else if (json['tax_percentage'] is String) {
      taxPercentage = double.tryParse(json['tax_percentage'] as String) ?? 0.0;
    }

    // 9. Tag or Discount
    String tag = json['tag']?.toString() ?? '';
    if (tag.isEmpty && parsedMrp > parsedPrice) {
      tag = 'Save ₹${(parsedMrp - parsedPrice).toInt()}';
    }

    return EcommerceProduct(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: parsedCategory,
      price: parsedPrice,
      mrp: parsedMrp > 0 ? parsedMrp : parsedPrice,
      unit: parsedUnit,
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      reviewsCount: (json['reviewsCount'] as num?)?.toInt() ?? 120,
      inStock: inStock,
      tag: tag,
      imageUrl: parsedImage,
      description: json['description']?.toString() ?? '',
      minOrderQty: minOrderQty,
      orderStep: orderStep,
      stock: stock,
      taxPercentage: taxPercentage,
    );
  }
}
