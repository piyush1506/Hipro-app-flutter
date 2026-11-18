class FibConfig {
  FibConfig._();

  /// Base URL used for FreshInBasket API calls.
  ///
  /// A proxy/CORS gateway can be supplied at build time without changing code:
  /// `flutter build apk --dart-define=FIB_API_BASE_URL=https://proxy.example.com`
  static const String baseUrl = String.fromEnvironment(
    'FIB_API_BASE_URL',
    defaultValue: 'https://freshinbasket.com',
  );

  /// Public FreshInBasket website, used for order tracking links.
  static const String webBaseUrl = String.fromEnvironment(
    'FIB_WEB_BASE_URL',
    defaultValue: 'https://freshinbasket.com',
  );

  static bool get isUsingProxy => baseUrl != webBaseUrl;
}
