import '../../../core/network/api_client.dart';
import '../../../core/session/user_session.dart';
import '../models/banner_slide.dart';

class SliderApiService {
  Future<List<BannerSlide>> fetchSliders({String? city}) async {
    try {
      // Slides are city scoped on the backend, so the current city must be
      // sent or the customer sees banners for a city they cannot book in.
      final resolvedCity = (city != null && city.trim().isNotEmpty)
          ? city.trim()
          : UserSession().selectedCity;
      final response = await ApiClient().dio.get(
        '/slides',
        queryParameters: {
          if (resolvedCity.isNotEmpty) 'city': resolvedCity,
        },
      );
      if (response.data != null) {
        final list = response.data['data'] ?? response.data['slides'] ?? response.data;
        if (list is List && list.isNotEmpty) {
          return list
              .map((e) => BannerSlide.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }
}
