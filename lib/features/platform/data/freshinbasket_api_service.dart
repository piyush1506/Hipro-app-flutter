import 'package:dio/dio.dart';
import '../models/ecommerce_product_model.dart';
import '../models/freshinbasket_models.dart';

class FreshInBasketApiService {
  static const String baseUrl = 'https://freshinbasket.com';

  final Dio _dio;

  FreshInBasketApiService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl,
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 8),
                headers: {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            );

  /// Fetch all active products directly from FreshInBasket
  Future<List<EcommerceProduct>> fetchProducts({int? categoryId}) async {
    final res = await _dio.get(
      '/api/v1/products/',
      queryParameters: {
        'category': ?categoryId,
      },
    );
    if (res.statusCode == 200 && res.data != null) {
      final list = res.data is List
          ? (res.data as List)
          : (res.data is Map ? (res.data['results'] as List? ?? []) : []);
      return list
          .map((item) =>
              EcommerceProduct.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    throw Exception('Failed to fetch products from FreshInBasket (Status: ${res.statusCode})');
  }

  /// Search products dynamically via FreshInBasket Search API
  Future<List<EcommerceProduct>> searchProducts(String query) async {
    if (query.trim().isEmpty) return [];
    final res = await _dio.get(
      '/api/v1/products/search/',
      queryParameters: {'q': query.trim()},
    );
    if (res.statusCode == 200 && res.data != null) {
      final list = res.data is List
          ? (res.data as List)
          : (res.data is Map ? (res.data['results'] as List? ?? []) : []);
      return list
          .map((item) =>
              EcommerceProduct.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    }
    throw Exception('Failed to search FreshInBasket products');
  }

  /// Fetch categories dynamically
  Future<List<String>> fetchCategoryNames() async {
    final res = await _dio.get('/api/v1/categories/');
    if (res.statusCode == 200 && res.data is List) {
      final list = res.data as List;
      return list
          .map((c) => c['name']?.toString() ?? '')
          .where((name) => name.isNotEmpty)
          .toList();
    }
    return [];
  }

  /// Fetch all live delivery slots dynamically from FreshInBasket
  Future<List<FreshInBasketDeliverySlot>> fetchDeliverySlots() async {
    final res = await _dio.get('/api/v1/delivery-slots/');
    if (res.statusCode == 200 && res.data is List) {
      final list = res.data as List;
      final slots = list
          .map((item) =>
              FreshInBasketDeliverySlot.fromJson(Map<String, dynamic>.from(item)))
          .where((s) => s.isActive)
          .toList();
      return slots;
    }
    throw Exception('Could not fetch delivery slots from FreshInBasket API');
  }

  /// Fetch current active delivery slot dynamically
  Future<FreshInBasketDeliverySlot?> fetchCurrentDeliverySlot() async {
    try {
      final res = await _dio.get('/api/v1/delivery-slots/current/');
      if (res.statusCode == 200 && res.data is Map) {
        return FreshInBasketDeliverySlot.fromJson(
            Map<String, dynamic>.from(res.data));
      }
    } catch (_) {}
    return null;
  }

  /// Fetch live store settings (free delivery threshold, radius, etc.)
  Future<FreshInBasketStoreInfo> fetchStoreSettings() async {
    final res = await _dio.get('/api/v1/store-info/');
    if (res.statusCode == 200 && res.data is Map) {
      return FreshInBasketStoreInfo.fromJson(
          Map<String, dynamic>.from(res.data));
    }
    throw Exception('Could not fetch FreshInBasket store info');
  }

  /// Add product to cart via API
  Future<void> addToCartApi({
    required int productId,
    required double quantity,
    String? token,
  }) async {
    try {
      await _dio.post(
        '/api/v1/cart/add_item/',
        data: {
          'product_id': productId,
          'quantity': quantity,
          'is_absolute': false,
        },
        options: Options(
          headers: {
            if (token != null && token.isNotEmpty) 'Authorization': 'Token $token',
          },
        ),
      );
    } catch (e) {
      // Backend cart sync attempt (logging for traceability)
    }
  }

  /// Remove item from cart via API
  Future<void> removeFromCartApi({
    required int productId,
    String? token,
  }) async {
    try {
      await _dio.delete(
        '/api/v1/cart/remove_item/',
        data: {'product_id': productId},
        options: Options(
          headers: {
            if (token != null && token.isNotEmpty) 'Authorization': 'Token $token',
          },
        ),
      );
    } catch (_) {}
  }

  /// Clear cart via API
  Future<void> clearCartApi({String? token}) async {
    try {
      await _dio.delete(
        '/api/v1/cart/clear/',
        options: Options(
          headers: {
            if (token != null && token.isNotEmpty) 'Authorization': 'Token $token',
          },
        ),
      );
    } catch (_) {}
  }

  /// Merge items into backend cart via API
  Future<void> mergeCartApi({
    required List<Map<String, dynamic>> items,
    String? token,
  }) async {
    try {
      await _dio.post(
        '/api/v1/cart/merge/',
        data: {'items': items},
        options: Options(
          headers: {
            if (token != null && token.isNotEmpty) 'Authorization': 'Token $token',
          },
        ),
      );
    } catch (_) {}
  }
}
