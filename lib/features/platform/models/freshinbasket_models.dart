class FreshInBasketDeliverySlot {
  final int id;
  final String name;
  final String displayLabel;
  final bool isActive;
  final String startTime;
  final String endTime;

  const FreshInBasketDeliverySlot({
    required this.id,
    required this.name,
    required this.displayLabel,
    this.isActive = true,
    this.startTime = '',
    this.endTime = '',
  });

  factory FreshInBasketDeliverySlot.fromJson(Map<String, dynamic> json) {
    return FreshInBasketDeliverySlot(
      id: json['id'] is num ? (json['id'] as num).toInt() : 1,
      name: json['name']?.toString() ?? 'Morning',
      displayLabel: json['display_label']?.toString() ??
          (json['name']?.toString() ?? '30 minutes - 60 minutes'),
      isActive: json['is_active'] != false,
      startTime: json['delivery_start_time']?.toString() ?? '07:00:00',
      endTime: json['delivery_end_time']?.toString() ?? '21:00:00',
    );
  }
}

class FreshInBasketStoreInfo {
  final double freeDeliveryThreshold;
  final double deliveryCharge;
  final double maxDeliveryRadius; // in km

  const FreshInBasketStoreInfo({
    this.freeDeliveryThreshold = 200.0,
    this.deliveryCharge = 0.0,
    this.maxDeliveryRadius = 9.0,
  });

  static double _toDouble(dynamic val, double fallback) {
    if (val == null) return fallback;
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val) ?? fallback;
    return fallback;
  }

  factory FreshInBasketStoreInfo.fromJson(Map<String, dynamic> json) {
    return FreshInBasketStoreInfo(
      freeDeliveryThreshold:
          _toDouble(json['free_delivery_threshold'], 200.0),
      deliveryCharge: _toDouble(json['delivery_charge'], 0.0),
      maxDeliveryRadius: _toDouble(json['max_delivery_radius'], 9.0),
    );
  }
}

