import 'package:flutter/foundation.dart';
import '../models/service_model.dart';
import '../../../core/services/activity_tracker.dart';
import '../../../core/utils/city_utils.dart';

class CartItem {
  final ServiceItem service;
  final SubService subService;
  final DateTime addedAt;

  /// City whose catalogue this item was picked from. A cart must not mix
  /// cities, because the booking is submitted for a single city.
  final String city;

  CartItem({
    required this.service,
    required this.subService,
    required this.city,
    DateTime? addedAt,
  }) : addedAt = addedAt ?? DateTime.now();

  String get id => subService.id;
  String get name => subService.name;
  String? get titleHi => subService.titleHi;
  String get serviceName => service.name;
  double get visitingCharge => subService.visitingCharge;

  /// Charge lines above the visiting fee for this item.
  double get additionalChargeTotal => subService.additionalCharges
      .where((c) => !c.isFree)
      .fold(0.0, (sum, c) => sum + c.amount);

  /// Amount the server will charge for this item.
  double get totalAmount => subService.totalAmount;

  String? get image =>
      (subService.image != null && subService.image!.isNotEmpty)
          ? subService.image
          : (service.imageUrl.isNotEmpty ? service.imageUrl : null);
}

class CartService extends ChangeNotifier {
  CartService._();
  static final CartService instance = CartService._();

  final List<CartItem> _items = [];

  List<CartItem> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => _items.isNotEmpty;

  double get totalVisitingCharge =>
      _items.fold(0.0, (sum, item) => sum + item.visitingCharge);

  double get totalAdditionalCharges =>
      _items.fold(0.0, (sum, item) => sum + item.additionalChargeTotal);

  /// Amount the backend charges for the whole cart. It must equal the sum of
  /// each item's total, otherwise the customer is quoted one figure and
  /// charged another.
  double get totalAmount => _items.fold(0.0, (sum, item) => sum + item.totalAmount);

  /// Distinct cities the cart currently mixes.
  Set<String> get cities => _items
      .map((i) => i.city.trim().toLowerCase())
      .where((c) => c.isNotEmpty)
      .toSet();

  bool isInCart(String subServiceId) {
    return _items.any((item) => item.subService.id == subServiceId);
  }

  bool addItem(SubService subService, ServiceItem service, {String? city}) {
    if (!subService.bookNowEnabled) return false;
    if (isInCart(subService.id)) return false;
    // The "all cities" sentinel is not a city, so it must not be stored as
    // one. An empty city means the item is booked for whichever city the
    // customer picks during checkout.
    final cleanCity = CityUtils.normalize(city);
    _items.add(
      CartItem(
        service: service,
        subService: subService,
        city: cleanCity,
      ),
    );
    notifyListeners();
    ActivityTracker.instance.trackCartUpdate(
      eventType: 'ADDED_TO_CART',
      items: _items,
      serviceId: service.id,
      serviceName: service.name,
      subServiceId: subService.id,
      subServiceName: subService.name,
      city: cleanCity,
    );
    return true;
  }

  void removeItem(String subServiceId) {
    CartItem? removed;
    for (final item in _items) {
      if (item.subService.id == subServiceId) {
        removed = item;
        break;
      }
    }
    _items.removeWhere((item) => item.subService.id == subServiceId);
    notifyListeners();
    ActivityTracker.instance.trackCartUpdate(
      eventType: 'REMOVED_FROM_CART',
      items: _items,
      serviceId: removed?.service.id,
      serviceName: removed?.service.name,
      subServiceId: subServiceId,
      subServiceName: removed?.subService.name,
      city: removed?.city,
    );
  }

  bool toggleItem(SubService subService, ServiceItem service, {String? city}) {
    if (isInCart(subService.id)) {
      removeItem(subService.id);
      return false;
    }
    // The return value of addItem must be kept: it is false when the item is
    // not bookable, and the caller reports that to the customer.
    return addItem(subService, service, city: city);
  }

  void clear() {
    _items.clear();
    notifyListeners();
    ActivityTracker.instance.trackCartUpdate(
      eventType: 'CLEARED_CART',
      items: _items,
    );
  }
}
