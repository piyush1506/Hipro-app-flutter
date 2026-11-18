double? _optionalDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

int _asInt(dynamic value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  if (value is Map) return _asInt(value['id']);
  return 0;
}

int? _optionalInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  if (value is Map) return _optionalInt(value['id']);
  return null;
}

String _unitName(dynamic value) {
  if (value is Map) {
    final name = value['name']?.toString().trim() ?? '';
    return name.isEmpty ? 'unit' : name;
  }
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? 'unit' : text;
}

double _asDouble(dynamic value, double fallback) {
  return _optionalDouble(value) ?? fallback;
}

bool _asBool(dynamic value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final normalised = value.toLowerCase().trim();
    if (normalised == 'true' || normalised == '1') return true;
    if (normalised == 'false' || normalised == '0') return false;
  }
  return fallback;
}

class FreshInBasketDeliverySlot {
  final int id;
  final String name;
  final String displayLabel;
  final bool isActive;
  final String startTime;
  final String endTime;
  final String orderCutoffTime;
  final bool isNextDay;

  const FreshInBasketDeliverySlot({
    required this.id,
    required this.name,
    required this.displayLabel,
    this.isActive = true,
    this.startTime = '',
    this.endTime = '',
    this.orderCutoffTime = '',
    this.isNextDay = false,
  });

  factory FreshInBasketDeliverySlot.fromJson(Map<String, dynamic> json) {
    return FreshInBasketDeliverySlot(
      id: json['id'] is num ? (json['id'] as num).toInt() : 1,
      name: json['name']?.toString() ?? 'Morning',
      displayLabel:
          json['display_label']?.toString() ??
          (json['name']?.toString() ?? '30 minutes - 60 minutes'),
      isActive: json['is_active'] != false,
      startTime: json['delivery_start_time']?.toString() ?? '07:00:00',
      endTime: json['delivery_end_time']?.toString() ?? '21:00:00',
      orderCutoffTime: json['order_cutoff_time']?.toString() ?? '',
      isNextDay: json['is_next_day'] == true,
    );
  }
}

class FreshInBasketStoreInfo {
  final double freeDeliveryThreshold;
  final double deliveryCharge;
  final double maxDeliveryRadius; // in km
  final bool freeDeliveryFirstOrder;
  final bool isFreeDhaniyaActive;
  final double freeDhaniyaThresholdKg;
  final String logoUrl;

  const FreshInBasketStoreInfo({
    this.freeDeliveryThreshold = 200.0,
    this.deliveryCharge = 0.0,
    this.maxDeliveryRadius = 9.0,
    this.freeDeliveryFirstOrder = false,
    this.isFreeDhaniyaActive = false,
    this.freeDhaniyaThresholdKg = 0.0,
    this.logoUrl = '',
  });

  factory FreshInBasketStoreInfo.fromJson(Map<String, dynamic> json) {
    return FreshInBasketStoreInfo(
      freeDeliveryThreshold: _asDouble(json['free_delivery_threshold'], 200.0),
      deliveryCharge: _asDouble(json['delivery_charge'], 0.0),
      maxDeliveryRadius: _asDouble(json['max_delivery_radius'], 9.0),
      freeDeliveryFirstOrder: _asBool(json['free_delivery_first_order']),
      isFreeDhaniyaActive: _asBool(json['is_free_dhaniya_active']),
      freeDhaniyaThresholdKg: _asDouble(json['free_dhaniya_threshold_kg'], 0.0),
      logoUrl: (json['logo_url'] ?? json['logo'])?.toString() ?? '',
    );
  }
}

class FibCartItem {
  final int productId;
  final int? subProductId;
  final String name;
  final double price;
  final double quantity;
  final String unit;
  final double taxPercentage;
  final double orderStep;
  final double minOrderQty;
  final double stock;

  const FibCartItem({
    required this.productId,
    this.subProductId,
    required this.name,
    required this.price,
    required this.quantity,
    this.unit = 'unit',
    this.taxPercentage = 0,
    this.orderStep = 1,
    this.minOrderQty = 0,
    this.stock = 0,
  });

  factory FibCartItem.fromJson(Map<String, dynamic> json) {
    // Depending on the FIB deployment, `product` is either a numeric id or a
    // nested product object. Handle both so cart reconciliation can match ids.
    final rawProduct = json['product'];
    final product = rawProduct is Map
        ? Map<String, dynamic>.from(rawProduct)
        : const <String, dynamic>{};

    dynamic pick(String key) => json[key] ?? product[key];

    final rawProductId = rawProduct is Map
        ? rawProduct['id']
        : (rawProduct ?? json['product_id'] ?? json['productId']);
    final rawSubProductId = _optionalInt(
      json['sub_product'] ?? json['sub_product_id'],
    );

    return FibCartItem(
      productId: _asInt(rawProductId),
      // FIB sometimes serialises "no variant" as 0 instead of null.
      subProductId: (rawSubProductId ?? 0) > 0 ? rawSubProductId : null,
      name: pick('name')?.toString() ?? '',
      price: _asDouble(pick('price'), 0),
      quantity: _asDouble(json['quantity'], 0),
      unit: _unitName(pick('unit')),
      taxPercentage: _asDouble(pick('tax_percentage'), 0),
      orderStep: _asDouble(pick('order_step'), 1),
      minOrderQty: _asDouble(pick('min_order_qty'), 0),
      stock: _asDouble(pick('stock'), 0),
    );
  }
}

class FibCart {
  final List<FibCartItem> items;
  final double? subtotal;
  final double? deliveryCharge;
  final double? grandTotal;
  final double? freeDeliveryThreshold;

  const FibCart({
    this.items = const [],
    this.subtotal,
    this.deliveryCharge,
    this.grandTotal,
    this.freeDeliveryThreshold,
  });

  bool get isEmpty => items.isEmpty;

  double get computedSubtotal =>
      items.fold(0.0, (sum, item) => sum + (item.price * item.quantity));

  double get computedTax => items.fold(
    0.0,
    (sum, item) =>
        sum + (item.price * item.quantity * item.taxPercentage / 100),
  );

  /// Cart totals returned by FIB are authoritative. Fall back to local
  /// arithmetic when an older FIB deployment does not return them.
  double get payableTotal {
    final total = grandTotal;
    if (total != null) return total;
    return (subtotal ?? computedSubtotal) + computedTax + (deliveryCharge ?? 0);
  }

  factory FibCart.fromJson(dynamic raw) {
    dynamic value = raw;
    if (value is List) {
      value = value.isEmpty ? <String, dynamic>{} : value.first;
    }
    var map = value is Map
        ? Map<String, dynamic>.from(value)
        : <String, dynamic>{};
    if (map['items'] == null && map['cart'] is Map) {
      map = Map<String, dynamic>.from(map['cart'] as Map);
    }
    final rawItems = map['items'];

    return FibCart(
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (item) =>
                      FibCartItem.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : const [],
      subtotal: _optionalDouble(map['subtotal']),
      deliveryCharge: _optionalDouble(map['delivery_charge']),
      grandTotal: _optionalDouble(map['grand_total']),
      freeDeliveryThreshold: _optionalDouble(map['free_delivery_threshold']),
    );
  }
}

class FibCartLine {
  final int productId;
  final double quantity;

  const FibCartLine({required this.productId, required this.quantity});
}

class FibPaymentOrder {
  final String key;
  final int amount; // paise
  final String currency;
  final String orderId;

  const FibPaymentOrder({
    required this.key,
    required this.amount,
    required this.currency,
    required this.orderId,
  });

  factory FibPaymentOrder.fromJson(Map<String, dynamic> json) {
    return FibPaymentOrder(
      key: json['key']?.toString() ?? '',
      amount: (json['amount'] is num)
          ? (json['amount'] as num).toInt()
          : int.tryParse(json['amount']?.toString() ?? '') ?? 0,
      currency: json['currency']?.toString() ?? 'INR',
      orderId: json['order_id']?.toString() ?? '',
    );
  }
}
