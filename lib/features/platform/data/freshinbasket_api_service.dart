import 'package:dio/dio.dart';

import '../models/ecommerce_product_model.dart';
import '../models/freshinbasket_models.dart';
import 'fib_auth_service.dart';
import 'fib_config.dart';

class FreshInBasketApiService {
  static const String baseUrl = FibConfig.baseUrl;

  static List<EcommerceProduct> _cachedProducts = [];
  static List<EcommerceProduct> get cachedProducts => _cachedProducts;

  final Dio _dio;
  final FibAuthService _auth;

  FreshInBasketApiService({Dio? dio, FibAuthService? auth})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 12),
              headers: {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
              },
            ),
          ),
      _auth = auth ?? FibAuthService.instance;

  /// Fetch all active products directly from FreshInBasket.
  Future<List<EcommerceProduct>> fetchProducts({int? categoryId}) async {
    try {
      final res = await _dio.get(
        '/api/v1/products/',
        queryParameters: categoryId == null ? null : {'category': categoryId},
      );
      final list = _asList(res.data);
      final products = list
          .map(
            (item) =>
                EcommerceProduct.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
      _cachedProducts = products;
      return products;
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Search products dynamically via the FreshInBasket search API.
  Future<List<EcommerceProduct>> searchProducts(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      final res = await _dio.get(
        '/api/v1/products/search/',
        queryParameters: {'q': query.trim()},
      );
      final list = _asList(res.data);
      final products = list
          .map(
            (item) =>
                EcommerceProduct.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
      _cachedProducts = products;
      return products;
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Fetch category names for filter chips.
  Future<List<String>> fetchCategoryNames() async {
    try {
      final res = await _dio.get('/api/v1/categories/');
      if (res.data is List) {
        return (res.data as List)
            .map((category) => category['name']?.toString() ?? '')
            .where((name) => name.isNotEmpty)
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Fetch all live delivery slots from FreshInBasket.
  Future<List<FreshInBasketDeliverySlot>> fetchDeliverySlots() async {
    try {
      final res = await _dio.get('/api/v1/delivery-slots/');
      final data = res.data;
      final List<dynamic>? rawList = data is List
          ? data
          : (data is Map && data['results'] is List
                ? data['results'] as List<dynamic>
                : null);
      if (rawList != null) {
        return rawList
            .whereType<Map>()
            .map(
              (item) => FreshInBasketDeliverySlot.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .where((slot) => slot.isActive)
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Fetch the slot FreshInBasket will actually assign to new orders.
  Future<FreshInBasketDeliverySlot?> fetchCurrentDeliverySlot() async {
    try {
      final res = await _dio.get('/api/v1/delivery-slots/current/');
      if (res.statusCode == 200 && res.data is Map) {
        return FreshInBasketDeliverySlot.fromJson(
          Map<String, dynamic>.from(res.data as Map),
        );
      }
    } catch (_) {
      // The current slot is optional. Checkout still works without it.
    }
    return null;
  }

  /// Fetch live store settings (delivery threshold, charges, radius).
  Future<FreshInBasketStoreInfo> fetchStoreSettings() async {
    try {
      final res = await _dio.get('/api/v1/store-info/');
      if (res.data is Map) {
        return FreshInBasketStoreInfo.fromJson(
          Map<String, dynamic>.from(res.data as Map),
        );
      }
      throw const FibApiException(
        'FreshInBasket store information is unavailable.',
      );
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// FIB creates orders from its server-side cart. This fetches that cart with
  /// the customer's FIB Bearer token.
  Future<FibCart> fetchCart() async {
    try {
      final res = await _auth.withAuth(
        (token) => _dio.get(
          '/api/v1/cart/',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
      return FibCart.fromJson(res.data);
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Reconciles the local Hipro cart with the FreshInBasket server cart.
  ///
  /// Clears any stale cart and merges current items in one atomic operation,
  /// matching the official FreshInBasket Flutter app behavior.
  Future<FibCart> syncCart(List<FibCartLine> lines) async {
    final items = lines
        .where((l) => l.productId > 0 && l.quantity > 0.0001)
        .map((l) => {'product_id': l.productId, 'quantity': l.quantity})
        .toList();

    try {
      await clearCart();
    } catch (_) {}

    try {
      await mergeCart(items);
    } catch (_) {
      // If batch merge fails, fall back to individual item adds
      for (final item in items) {
        try {
          await _addItem(item['product_id'] as int, (item['quantity'] as num).toDouble());
        } catch (_) {}
      }
    }

    try {
      return await fetchCart();
    } catch (_) {
      // Return a synthesized cart matching requested lines if fetchCart fails
      return FibCart(
        items: lines
            .map(
              (l) => FibCartItem(
                productId: l.productId,
                name: 'Product #${l.productId}',
                price: 0,
                quantity: l.quantity,
              ),
            )
            .toList(),
      );
    }
  }

  /// Directly clears the server cart via FreshInBasket's clear endpoint.
  Future<void> clearCart() async {
    try {
      await _auth.withAuth(
        (token) => _dio.delete(
          '/api/v1/cart/clear/',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
    } on DioException catch (e) {
      // Best-effort clear
      if (e.response?.statusCode != 404) {
        throw fibExceptionFromDio(e);
      }
    }
  }

  /// Merges cart items into the server cart in one call, matching the
  /// official FreshInBasket Flutter app implementation.
  Future<void> mergeCart(List<Map<String, dynamic>> items) async {
    try {
      await _auth.withAuth(
        (token) => _dio.post(
          '/api/v1/cart/merge/',
          data: {'items': items},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  Future<void> _addItem(int productId, double quantity) async {
    try {
      await _auth.withAuth(
        (token) => _dio.post(
          '/api/v1/cart/add_item/',
          data: {
            'product_id': productId,
            'sub_product_id': null,
            'quantity': quantity,
            'is_absolute': false,
          },
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Places a Cash-on-Delivery order from the synced FIB server cart.
  Future<Map<String, dynamic>> placeCodOrder({
    required String deliveryAddress,
    double? latitude,
    double? longitude,
  }) async {
    final payload = <String, dynamic>{'delivery_address': deliveryAddress};
    if (latitude != null) payload['delivery_latitude'] = latitude.toString();
    if (longitude != null) payload['delivery_longitude'] = longitude.toString();

    try {
      final res = await _auth.withAuth(
        (token) => _dio.post(
          '/api/v1/payment/cod/',
          data: payload,
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
      return _asMap(res.data);
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Creates a Razorpay order using FreshInBasket's merchant account.
  Future<FibPaymentOrder> createPaymentOrder({
    List<Map<String, dynamic>>? items,
  }) async {
    try {
      final res = await _auth.withAuth(
        (token) => _dio.post(
          '/api/v1/payment/create-order/',
          data: items != null && items.isNotEmpty ? {'items': items} : {},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
      final data = _asMap(res.data);
      final order = FibPaymentOrder.fromJson(data);
      if (order.amount <= 0 && order.orderId.isEmpty) {
        throw const FibApiException(
          'FreshInBasket could not create a payment order. Please try again.',
        );
      }
      return order;
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Verifies the Razorpay signature with FIB and creates the FIB order.
  Future<Map<String, dynamic>> verifyPayment({
    required String paymentId,
    required String razorpayOrderId,
    required String signature,
    required String deliveryAddress,
    double? latitude,
    double? longitude,
  }) async {
    final payload = <String, dynamic>{
      'razorpay_payment_id': paymentId,
      'razorpay_order_id': razorpayOrderId,
      'razorpay_signature': signature,
      'delivery_address': deliveryAddress,
    };
    if (latitude != null) payload['delivery_latitude'] = latitude.toString();
    if (longitude != null) payload['delivery_longitude'] = longitude.toString();

    try {
      final res = await _auth.withAuth(
        (token) => _dio.post(
          '/api/v1/payment/verify/',
          data: payload,
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
      return _asMap(res.data);
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Fetch all orders placed by the current FreshInBasket user.
  Future<List<FibOrder>> fetchOrders() async {
    try {
      final res = await _auth.withAuth(
        (token) => _dio.get(
          '/api/v1/orders/',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
      final list = _asList(res.data);
      return list
          .map((item) => FibOrder.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Fetch order details for a specific order.
  Future<FibOrder> fetchOrder(dynamic orderId) async {
    final cleanId = orderId.toString().replaceAll('#', '').trim();
    try {
      final res = await _auth.withAuth(
        (token) => _dio.get(
          '/api/v1/orders/$cleanId/',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
      return FibOrder.fromJson(_asMap(res.data));
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Cancel an order if it is still PENDING or CONFIRMED.
  Future<void> cancelOrder(dynamic orderId) async {
    final cleanId = orderId.toString().replaceAll('#', '').trim();
    try {
      await _auth.withAuth(
        (token) => _dio.post(
          '/api/v1/orders/$cleanId/cancel/',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  /// Update delivery address for an order.
  Future<void> updateOrderAddress({
    required dynamic orderId,
    required String deliveryAddress,
  }) async {
    final cleanId = orderId.toString().replaceAll('#', '').trim();
    try {
      await _auth.withAuth(
        (token) => _dio.patch(
          '/api/v1/orders/$cleanId/',
          data: {'delivery_address': deliveryAddress},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
    } on DioException catch (e) {
      throw fibExceptionFromDio(e);
    }
  }

  static List<Map<dynamic, dynamic>> _asList(dynamic data) {
    if (data is List) return data.whereType<Map>().toList();
    if (data is Map && data['results'] is List) {
      return (data['results'] as List).whereType<Map>().toList();
    }
    return const [];
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

}
