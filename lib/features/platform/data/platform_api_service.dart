import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../models/ecommerce_product_model.dart';
import '../models/freshinbasket_models.dart';
import '../models/platform_category_model.dart';
import '../models/universal_search_result_model.dart';
import 'fib_config.dart';

class PlatformFeedResponse {
  final String source;
  final String moduleType;
  final Map<String, dynamic>? banner;
  final List<String> tags;
  final List<EcommerceProduct> products;
  final List<dynamic> services;

  const PlatformFeedResponse({
    required this.source,
    required this.moduleType,
    this.banner,
    this.tags = const [],
    this.products = const [],
    this.services = const [],
  });
}

/// One category inside a FreshInBasket home section, with its products.
class FibHomeCategory {
  final String name;
  final List<EcommerceProduct> products;

  const FibHomeCategory({required this.name, required this.products});
}

/// A dynamic FreshInBasket home section (e.g. "FarmFresh") grouping
/// categories; every product belongs to one of these categories.
class FibHomeSection {
  final String name;
  final List<FibHomeCategory> categories;

  const FibHomeSection({required this.name, required this.categories});
}

class PlatformApiService {
  static const String freshInBasketBaseUrl = FibConfig.baseUrl;

  final ApiClient _client;

  PlatformApiService([ApiClient? client]) : _client = client ?? ApiClient();

  /// Fetches platform categories dynamically configured via Admin & Gateway
  Future<List<PlatformCategory>> fetchCategories() async {
    try {
      final res = await _client.dio.get('/platform/categories');
      if (res.data is Map && res.data['categories'] is List) {
        final list = res.data['categories'] as List;
        return list
            .map((c) => PlatformCategory.fromJson(Map<String, dynamic>.from(c)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  /// Fetches a dynamic category feed (direct from microservice if FreshInBasket, or proxied by Gateway)
  Future<PlatformFeedResponse?> fetchCategoryFeed(String categorySlug) async {
    final slug = categorySlug.toLowerCase().trim();

    // 1. Direct integration for FreshInBasket
    if (slug == 'freshinbasket' ||
        slug == 'fresh_in_basket' ||
        slug == 'grocery') {
      final fibFeed = await _fetchFreshInBasketFeed();
      if (fibFeed != null && fibFeed.products.isNotEmpty) {
        return fibFeed;
      }
    }

    // 2. Gateway Proxy
    try {
      final res = await _client.dio.get(
        '/platform/categories/$categorySlug/feed',
      );
      if (res.data is Map) {
        final data = res.data as Map;
        final source = data['source']?.toString() ?? 'Gateway';
        final moduleType = data['moduleType']?.toString() ?? 'ecommerce';

        final banner = data['banner'] is Map
            ? Map<String, dynamic>.from(data['banner'])
            : null;
        final tags =
            (data['tags'] as List?)?.map((t) => t.toString()).toList() ??
            ['All'];

        List<EcommerceProduct> products = [];
        if (data['products'] is List) {
          products = (data['products'] as List)
              .map(
                (p) => EcommerceProduct.fromJson(Map<String, dynamic>.from(p)),
              )
              .toList();
        }

        List<dynamic> services = [];
        if (data['services'] is List) {
          services = data['services'] as List;
        }

        return PlatformFeedResponse(
          source: source,
          moduleType: moduleType,
          banner: banner,
          tags: tags,
          products: products,
          services: services,
        );
      }
    } catch (_) {}

    return null;
  }

  /// Direct integration with FreshInBasket backend API
  Future<PlatformFeedResponse?> _fetchFreshInBasketFeed() async {
    final dio = Dio(
      BaseOptions(
        baseUrl: freshInBasketBaseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 12),
        headers: {'Accept': 'application/json'},
      ),
    );

    try {
      // Concurrently fetch products, categories, and home feed
      final responses = await Future.wait([
        dio.get('/api/v1/products/'),
        dio
            .get('/api/v1/categories/')
            .catchError(
              (_) => Response(
                requestOptions: RequestOptions(path: ''),
                data: [],
              ),
            ),
        dio
            .get('/api/v1/home/')
            .catchError(
              (_) => Response(
                requestOptions: RequestOptions(path: ''),
                data: {},
              ),
            ),
      ]);

      final productsRes = responses[0];
      final categoriesRes = responses[1];
      final homeRes = responses[2];

      List<EcommerceProduct> products = [];
      if (productsRes.data is List) {
        products = (productsRes.data as List)
            .map((p) => EcommerceProduct.fromJson(Map<String, dynamic>.from(p)))
            .toList();
      }

      // Collect categories as filter tags
      final tags = <String>['All'];
      if (categoriesRes.data is List) {
        for (final item in categoriesRes.data as List) {
          final name = item['name']?.toString();
          if (name != null && name.trim().isNotEmpty) {
            final formatted =
                name.trim()[0].toUpperCase() + name.trim().substring(1);
            if (!tags.contains(formatted)) {
              tags.add(formatted);
            }
          }
        }
      }

      // Also ensure any category present on products is represented in tags
      for (final p in products) {
        if (p.category.isNotEmpty && !tags.contains(p.category)) {
          tags.add(p.category);
        }
      }

      // Banner from home slides
      Map<String, dynamic>? banner;
      if (homeRes.data is Map && homeRes.data['slides'] is List) {
        final slides = homeRes.data['slides'] as List;
        if (slides.isNotEmpty) {
          final first = slides.first;
          banner = {
            'imageUrl': first['image_url'] ?? '',
            'title': (first['title']?.toString().isNotEmpty == true)
                ? first['title']
                : 'Fresh Farm Produce',
            'subtitle': 'Delivered Fresh To Your Doorstep in 25-30 Mins',
            'cta': first['button_text'] ?? 'Shop Now',
          };
        }
      }

      return PlatformFeedResponse(
        source: 'FreshInBasket',
        moduleType: 'ecommerce',
        banner: banner,
        tags: tags,
        products: products,
      );
    } catch (_) {
      return null;
    }
  }

  /// Universal Federated Search across All Modules (Services, Fresh Produce, Fashion)
  Future<List<UniversalSearchResult>> searchAll(
    String query, {
    String? city,
  }) async {
    if (query.trim().isEmpty) return [];
    final results = <UniversalSearchResult>[];

    // 1. Search Gateway
    try {
      final res = await _client.dio.get(
        '/platform/search',
        queryParameters: {
          'q': query.trim(),
          if (city != null && city.isNotEmpty) 'city': city.trim(),
        },
      );
      if (res.data is Map && res.data['results'] is List) {
        final list = res.data['results'] as List;
        results.addAll(
          list.map(
            (item) =>
                UniversalSearchResult.fromJson(Map<String, dynamic>.from(item)),
          ),
        );
      }
    } catch (_) {}

    // 2. Also search FreshInBasket live API
    try {
      final fibDio = Dio(
        BaseOptions(
          baseUrl: freshInBasketBaseUrl,
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final res = await fibDio.get(
        '/api/v1/products/search/',
        queryParameters: {'q': query.trim()},
      );
      final list = res.data is List
          ? (res.data as List)
          : (res.data is Map ? (res.data['results'] as List? ?? []) : []);

      for (final item in list) {
        final p = EcommerceProduct.fromJson(Map<String, dynamic>.from(item));
        results.add(
          UniversalSearchResult(
            id: 'fib_${p.id}',
            title: p.name,
            subtitle: '₹${p.price.toInt()} / ${p.unit} • FreshInBasket',
            categorySlug: 'freshinbasket',
            categoryName: 'FreshInBasket',
            moduleType: 'ecommerce',
            badge: p.tag.isNotEmpty ? p.tag : 'Fresh Produce',
            imageUrl: p.imageUrl,
            price: p.price,
            actionLabel: 'Buy Now',
            payload: {
              'productId': p.id,
              'name': p.name,
              'price': p.price,
              'unit': p.unit,
              'imageUrl': p.imageUrl,
            },
          ),
        );
      }
    } catch (_) {}

    return results;
  }

  /// Fetches all home slides from FreshInBasket (not just the first banner).
  Future<List<Map<String, dynamic>>> fetchFreshInBasketHomeSlides() async {
    try {
      final dio = Dio(
        BaseOptions(
          baseUrl: freshInBasketBaseUrl,
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 12),
          headers: {'Accept': 'application/json'},
        ),
      );
      final res = await dio.get('/api/v1/home/');
      if (res.data is Map && res.data['slides'] is List) {
        return List<Map<String, dynamic>>.from(res.data['slides']);
      }
    } catch (_) {}
    return [];
  }

  /// Fetches the dynamic home sections from FreshInBasket: each section
  /// groups categories, and every product is connected to one category.
  /// GET /api/v1/home/ -> { slides: [...], sections: [{ name, categories:
  /// [{ name, products: [...] }] }] }
  Future<List<FibHomeSection>> fetchFreshInBasketHomeSections() async {
    try {
      final dio = Dio(
        BaseOptions(
          baseUrl: freshInBasketBaseUrl,
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 12),
          headers: {'Accept': 'application/json'},
        ),
      );
      final res = await dio.get('/api/v1/home/');
      if (res.data is Map && res.data['sections'] is List) {
        final sections = <FibHomeSection>[];
        for (final rawSection in res.data['sections'] as List) {
          if (rawSection is! Map) continue;
          final categories = <FibHomeCategory>[];
          final rawCategories = rawSection['categories'];
          if (rawCategories is List) {
            for (final rawCategory in rawCategories) {
              if (rawCategory is! Map) continue;
              final products = <EcommerceProduct>[];
              final rawProducts = rawCategory['products'];
              if (rawProducts is List) {
                for (final rawProduct in rawProducts) {
                  if (rawProduct is Map) {
                    products.add(
                      EcommerceProduct.fromJson(
                        Map<String, dynamic>.from(rawProduct),
                      ),
                    );
                  }
                }
              }
              categories.add(
                FibHomeCategory(
                  name: rawCategory['name']?.toString() ?? '',
                  products: products,
                ),
              );
            }
          }
          sections.add(
            FibHomeSection(
              name: rawSection['name']?.toString() ?? '',
              categories: categories,
            ),
          );
        }
        return sections;
      }
    } catch (_) {}
    return [];
  }

  /// Fetches the live active delivery slot from FreshInBasket
  Future<FreshInBasketDeliverySlot?> fetchFreshInBasketSlot() async {
    try {
      final fibDio = Dio(
        BaseOptions(
          baseUrl: freshInBasketBaseUrl,
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final res = await fibDio.get('/api/v1/delivery-slots/current/');
      if (res.statusCode == 200 && res.data is Map) {
        return FreshInBasketDeliverySlot.fromJson(
          Map<String, dynamic>.from(res.data),
        );
      }
    } catch (_) {}
    return null;
  }

  /// Fetches live store information (delivery threshold, charges, radius) from FreshInBasket
  Future<FreshInBasketStoreInfo> fetchFreshInBasketStoreInfo() async {
    try {
      final fibDio = Dio(
        BaseOptions(
          baseUrl: freshInBasketBaseUrl,
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final res = await fibDio.get('/api/v1/store-info/');
      if (res.statusCode == 200 && res.data is Map) {
        return FreshInBasketStoreInfo.fromJson(
          Map<String, dynamic>.from(res.data),
        );
      }
    } catch (_) {}
    return const FreshInBasketStoreInfo();
  }

  /// Places an order for FreshInBasket / Fashion Basket items
  Future<Map<String, dynamic>?> placeOrder({
    required String categorySlug,
    required String categoryTitle,
    required String customerName,
    required String customerPhone,
    required String deliveryAddress,
    required String city,
    required List<Map<String, dynamic>> items,
    required double totalAmount,
    String paymentMethod = 'COD',
    String? deliverySlot,
    String? deliveryNotes,
    double? latitude,
    double? longitude,
    String? paymentId,
  }) async {
    final slug = categorySlug.toLowerCase().trim();
    if (slug == 'freshinbasket' ||
        slug == 'fresh_in_basket' ||
        slug == 'grocery') {
      throw Exception(
        'FreshInBasket orders must be placed through the FreshInBasket payment flow.',
      );
    }

    final payload = <String, dynamic>{
      'categorySlug': categorySlug,
      'categoryTitle': categoryTitle,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'deliveryAddress': deliveryAddress,
      'city': city,
      'items': items,
      'totalAmount': totalAmount,
      'paymentMethod': paymentMethod,
    };
    if (deliverySlot != null) payload['deliverySlot'] = deliverySlot;
    if (deliveryNotes != null) payload['deliveryNotes'] = deliveryNotes;
    if (latitude != null) payload['latitude'] = latitude;
    if (longitude != null) payload['longitude'] = longitude;
    if (paymentId != null) payload['paymentId'] = paymentId;

    try {
      final res = await _client.dio.post('/platform/orders', data: payload);
      if (res.data is Map) {
        final map = res.data as Map;
        if (map['success'] == true && map['order'] != null) {
          return Map<String, dynamic>.from(map['order'] as Map);
        }
        if (map['error'] != null) {
          throw Exception(map['error'].toString());
        }
        if (map['message'] != null && map['success'] == false) {
          throw Exception(map['message'].toString());
        }
      }
    } on DioException catch (dioErr) {
      String? msg;
      final dynamic errData = dioErr.response?.data;
      if (errData is Map) {
        msg =
            errData['message']?.toString() ??
            errData['error']?.toString() ??
            errData['detail']?.toString();
      } else if (errData is String && !errData.trim().startsWith('<')) {
        msg = errData;
      }

      // Never fabricate a successful order. If the gateway is not deployed or
      // the network is down, the customer must see a real failure.
      throw Exception(msg ?? dioErr.message ?? 'Order placement failed');
    }
    return null;
  }
}
