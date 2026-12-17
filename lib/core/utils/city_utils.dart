/// Helpers for the city parameter that every catalogue, booking and payment
/// endpoint accepts.
///
/// The backend treats an empty value or the "all" sentinel as "every city",
/// while a real city must match the City master table spelling.
class CityUtils {
  static const String allSentinel = 'all';

  /// True when the value is empty or refers to every city.
  static bool isAll(String? city) {
    final c = (city ?? '').trim().toLowerCase();
    return c.isEmpty || c == allSentinel || c == 'all cities';
  }

  /// Canonical city name to send to the API, or an empty string for "all".
  static String normalize(String? city) {
    final c = (city ?? '').trim();
    return isAll(c) ? '' : c;
  }

  /// Label to show to the customer for the current selection.
  static String display(String? city) {
    final c = (city ?? '').trim();
    if (c.isEmpty) return 'All Cities';
    if (c.toLowerCase() == allSentinel) return 'All Cities';
    return c;
  }
}
