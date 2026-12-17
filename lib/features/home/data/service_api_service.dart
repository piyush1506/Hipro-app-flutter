import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/network/api_client.dart';
import '../../../core/session/user_session.dart';
import '../../services/models/service_model.dart';
import '../../offers/models/offer_model.dart';
import '../models/city_model.dart';
import '../models/slide_model.dart';

class ServiceApiService {
  final ApiClient apiClient;

  ServiceApiService(this.apiClient);

  // In-memory instant caches
  static final Map<String, List<ServiceItem>> _cachedServicesMap = {};
  static final Map<String, List<SlideItem>> _cachedSlidesMap = {};
  static final Map<String, List<OfferItem>> _cachedOffersMap = {};
  static List<CityItem>? _cachedCities;

  static String _cityKey(String? city) =>
      (city == null || city.trim().isEmpty) ? 'default' : city.trim().toLowerCase();

  static String _sectionKey(String? section) =>
      (section == null || section.trim().isEmpty) ? 'all' : section.trim().toLowerCase();

  /// Synchronous retrieval of cached services for instant widget build without shimmer delay
  static List<ServiceItem> getCachedServices(String? city) {
    final key = _cityKey(city);
    if (_cachedServicesMap.containsKey(key) && _cachedServicesMap[key]!.isNotEmpty) {
      return _cachedServicesMap[key]!;
    }
    final raw = UserSession.prefs?.getString('cache_services_$key');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final list = decoded
              .map((json) => ServiceItem.fromJson(json as Map<String, dynamic>))
              .toList();
          _cachedServicesMap[key] = list;
          return list;
        }
      } catch (e) {
        debugPrint('Error restoring cached services: $e');
      }
    }
    return [];
  }

  static String _cacheKey({String? city, String? section}) =>
      '${_cityKey(city)}_${_sectionKey(section)}';

  /// Synchronous retrieval of cached slides for instant banner paint
  static List<SlideItem> getCachedSlides({String? section, String? city}) {
    final resolvedCity =
        (city == null || city.trim().isEmpty) ? UserSession().selectedCity : city.trim();
    final key = _cacheKey(city: resolvedCity, section: section);
    if (_cachedSlidesMap.containsKey(key) && _cachedSlidesMap[key]!.isNotEmpty) {
      return _cachedSlidesMap[key]!;
    }
    final raw = UserSession.prefs?.getString('cache_slides_$key');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final list = decoded
              .map((json) => SlideItem.fromJson(json as Map<String, dynamic>))
              .toList();
          _cachedSlidesMap[key] = list;
          return list;
        }
      } catch (e) {
        debugPrint('Error restoring cached slides: $e');
      }
    }
    return [];
  }

  /// Synchronous retrieval of cached offers for instant deals display
  static List<OfferItem> getCachedOffers({String? section, String? city}) {
    final resolvedCity =
        (city == null || city.trim().isEmpty) ? UserSession().selectedCity : city.trim();
    final key = _cacheKey(city: resolvedCity, section: section);
    if (_cachedOffersMap.containsKey(key) && _cachedOffersMap[key]!.isNotEmpty) {
      return _cachedOffersMap[key]!;
    }
    final raw = UserSession.prefs?.getString('cache_offers_$key');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final list = decoded
              .map((json) => OfferItem.fromJson(json as Map<String, dynamic>))
              .toList();
          _cachedOffersMap[key] = list;
          return list;
        }
      } catch (e) {
        debugPrint('Error restoring cached offers: $e');
      }
    }
    return [];
  }

  Future<List<ServiceItem>> fetchServices({
    String? city,
    String? section,
    bool forceRefresh = true,
  }) async {
    final resolvedCity =
        (city == null || city.trim().isEmpty) ? UserSession().selectedCity : city.trim();
    final key = _cityKey(resolvedCity);
    final cached = getCachedServices(resolvedCity);

    if (!forceRefresh && cached.isNotEmpty) {
      _revalidateServices(city: resolvedCity, section: section, key: key);
      return cached;
    }

    return _fetchServicesFromNetwork(
      city: resolvedCity,
      section: section,
      key: key,
      cachedFallback: cached,
    );
  }

  Future<List<ServiceItem>> _fetchServicesFromNetwork({
    String? city,
    String? section,
    required String key,
    List<ServiceItem>? cachedFallback,
  }) async {
    try {
      final response = await apiClient.dio.get(
        '/services',
        queryParameters: {
          if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
          if (section != null && section.trim().isNotEmpty) 'section': section.trim(),
        },
        options: Options(
          headers: const {
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
          },
        ),
      );
      if (response.statusCode == 200 && response.data != null) {
        final dynamic rawlist =
            response.data['services'] ?? response.data['data'] ?? response.data;
        if (rawlist is List) {
          final list = rawlist
              .map((json) => ServiceItem.fromJson(json as Map<String, dynamic>))
              .toList();
          _cachedServicesMap[key] = list;
          // Persist to local disk for 0ms startup on next launch
          UserSession.prefs?.setString(
            'cache_services_$key',
            jsonEncode(list.map((e) => e.toJson()).toList()),
          );
          return list;
        }
      }
      return cachedFallback ?? [];
    } catch (e) {
      if (cachedFallback != null && cachedFallback.isNotEmpty) {
        return cachedFallback;
      }
      return [];
    }
  }

  void _revalidateServices({String? city, String? section, required String key}) {
    _fetchServicesFromNetwork(city: city, section: section, key: key).catchError((_) => <ServiceItem>[]);
  }

  /// Returns true if there are 2 or more operational cities.
  /// If false, only a single city exists and city selection should be bypassed.
  static bool get hasMultipleCities {
    if (_cachedCities == null) return true;
    final active = _cachedCities!.where((c) => c.isActive).toList();
    return active.length > 1;
  }

  /// Returns the single operational city if exactly one city exists, else null.
  static CityItem? get singleOperationalCity {
    if (_cachedCities == null) return null;
    final active = _cachedCities!.where((c) => c.isActive).toList();
    return active.length == 1 ? active.first : null;
  }

  /// Fetches supported operational cities dynamically from backend DB
  Future<List<CityItem>> fetchSupportedCities({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedCities != null && _cachedCities!.isNotEmpty) {
      return _cachedCities!;
    }
    try {
      final response = await apiClient.dio.get('/services/cities');
      if (response.statusCode == 200 && response.data != null) {
        final raw = response.data['cities'];
        if (raw is List) {
          final list = raw.map((e) => CityItem.fromJson(e as Map<String, dynamic>)).toList();
          _cachedCities = list;
          return list;
        }
      }
      return _cachedCities ?? [];
    } catch (e) {
      return _cachedCities ?? [];
    }
  }

  /// Fetches verified partner technicians for the given city dynamically from backend DB
  Future<List<PartnerItem>> fetchPartners({String? city}) async {
    try {
      final response = await apiClient.dio.get(
        '/services/partners',
        queryParameters: {
          if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
        },
      );
      if (response.statusCode == 200 && response.data != null) {
        final raw = response.data['partners'];
        if (raw is List) {
          return raw.map((e) => PartnerItem.fromJson(e as Map<String, dynamic>)).toList();
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<List<ServiceCategory>> fetchCategories({String? city}) async {
    try {
      final resolvedCity =
          (city == null || city.trim().isEmpty) ? UserSession().selectedCity : city.trim();
      final response = await apiClient.dio.get(
        '/services',
        queryParameters: {if (resolvedCity.isNotEmpty) 'city': resolvedCity},
      );
      if (response.statusCode == 200 && response.data != null) {
        final dynamic rawList =
            response.data['services'] ?? response.data['data'] ?? response.data;
        if (rawList is List) {
          return rawList
              .map((json) =>
                  ServiceCategory.fromJson(json as Map<String, dynamic>))
              .toList();
        }
      }
      return [];
    } catch (e) {
      rethrow;
    }
  }

  Future<ServiceItem?> fetchServiceById(String id, {String? city}) async {
    try {
      final resolvedCity =
          (city == null || city.trim().isEmpty) ? UserSession().selectedCity : city.trim();
      final response = await apiClient.dio.get(
        '/services/$id',
        queryParameters: {'city': resolvedCity},
      );
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data['data'] ?? response.data;
        return ServiceItem.fromJson(data);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to fetch service: $e');
    }
  }

  Future<List<SlideItem>> fetchSlides({
    String? section,
    String? city,
    bool forceRefresh = true,
  }) async {
    final resolvedCity =
        (city == null || city.trim().isEmpty) ? UserSession().selectedCity : city.trim();
    final key = _cacheKey(city: resolvedCity, section: section);
    final cached = getCachedSlides(section: section, city: resolvedCity);

    if (!forceRefresh && cached.isNotEmpty) {
      _revalidateSlides(section: section, city: resolvedCity, key: key);
      return cached;
    }

    return _fetchSlidesFromNetwork(
      section: section,
      city: resolvedCity,
      key: key,
      cachedFallback: cached,
    );
  }

  Future<List<SlideItem>> _fetchSlidesFromNetwork({
    String? section,
    String? city,
    required String key,
    List<SlideItem>? cachedFallback,
  }) async {
    try {
      final queryParameters = <String, dynamic>{};
      if (section != null && section.trim().isNotEmpty) {
        queryParameters['section'] = section.trim();
      }
      if (city != null && city.trim().isNotEmpty) {
        queryParameters['city'] = city.trim();
      }
      final response = await apiClient.dio.get(
        '/slides',
        queryParameters: queryParameters.isEmpty ? null : queryParameters,
        options: Options(
          headers: const {
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
          },
        ),
      );
      if (response.statusCode == 200 && response.data != null) {
        final dynamic rawList =
            response.data['slides'] ?? response.data['data'] ?? response.data;
        if (rawList is List) {
          final list = rawList
              .map((json) => SlideItem.fromJson(json as Map<String, dynamic>))
              .toList();
          _cachedSlidesMap[key] = list;
          UserSession.prefs?.setString(
            'cache_slides_$key',
            jsonEncode(list.map((e) => e.toJson()).toList()),
          );
          return list;
        }
      }
    } catch (_) {
      // Return cached fallback on network issues
    }

    return cachedFallback ?? [];
  }

  void _revalidateSlides({String? section, String? city, required String key}) {
    _fetchSlidesFromNetwork(section: section, city: city, key: key)
        .catchError((_) => <SlideItem>[]);
  }

  Future<List<OfferItem>> fetchOffers({
    String? section,
    String? city,
    bool forceRefresh = true,
  }) async {
    final resolvedCity =
        (city == null || city.trim().isEmpty) ? UserSession().selectedCity : city.trim();
    final key = _cacheKey(city: resolvedCity, section: section);
    final cached = getCachedOffers(section: section, city: resolvedCity);

    if (!forceRefresh && cached.isNotEmpty) {
      _revalidateOffers(section: section, city: resolvedCity, key: key);
      return cached;
    }

    return _fetchOffersFromNetwork(
      section: section,
      city: resolvedCity,
      key: key,
      cachedFallback: cached,
    );
  }

  Future<List<OfferItem>> _fetchOffersFromNetwork({
    String? section,
    String? city,
    required String key,
    List<OfferItem>? cachedFallback,
  }) async {
    try {
      final session = UserSession();
      final response = await apiClient.dio.get(
        '/offers',
        queryParameters: {
          if (section != null) ...{'section': section},
          if (city != null && city.trim().isNotEmpty) 'city': city.trim(),
          if (session.phone != null && session.phone!.trim().isNotEmpty)
            'phone': session.phone!.trim(),
          if (session.userId != null && session.userId!.trim().isNotEmpty)
            'userId': session.userId!.trim(),
          if (session.email != null && session.email!.trim().isNotEmpty)
            'email': session.email!.trim(),
        },
        options: Options(
          headers: const {
            'Cache-Control': 'no-cache',
            'Pragma': 'no-cache',
          },
        ),
      );
      if (response.statusCode == 200 && response.data != null) {
        final dynamic rawList =
            response.data['offers'] ?? response.data['data'] ?? response.data;
        if (rawList is List) {
          final list = rawList
              .map((json) => OfferItem.fromJson(json as Map<String, dynamic>))
              .toList();
          _cachedOffersMap[key] = list;
          UserSession.prefs?.setString(
            'cache_offers_$key',
            jsonEncode(list.map((e) => e.toJson()).toList()),
          );
          return list;
        }
      }
    } catch (_) {
      // Return cached fallback on network issues
    }

    return cachedFallback ?? [];
  }

  void _revalidateOffers({String? section, String? city, required String key}) {
    _fetchOffersFromNetwork(section: section, city: city, key: key)
        .catchError((_) => <OfferItem>[]);
  }

  Future<AppliedCoupon?> validateCoupon({
    required String code,
    required double amount,
    String? section,
    String? city,
  }) async {
    try {
      final session = UserSession();
      final resolvedCity =
          (city == null || city.trim().isEmpty) ? session.selectedCity : city.trim();
      final response = await apiClient.dio.post(
        '/offers/validate',
        data: {
          'code': code.trim().toUpperCase(),
          'amount': amount,
          if (section != null) ...{'section': section},
          'city': resolvedCity,
          'phone': session.phone ?? '',
          'userId': session.userId ?? '',
          'email': session.email ?? '',
        },
      );
      if (response.data != null &&
          response.data['success'] == true &&
          response.data['coupon'] != null) {
        return AppliedCoupon.fromJson(
            response.data['coupon'] as Map<String, dynamic>);
      }
    } on DioException catch (dioErr) {
      final msg = dioErr.response?.data?['message']?.toString() ??
          'Invalid or expired coupon code';
      throw Exception(msg);
    } catch (e) {
      throw Exception(e.toString());
    }
    return null;
  }
}
