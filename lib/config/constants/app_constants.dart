class AppConstants {
  static const String appName = 'Hipro';
  static const String appVersion = '1.0.0';
  static const String currency = '₹';
  static const String supportPhone = '+91 94628 77757';
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://hipro-app-7.onrender.com/api/v1',
  );
  /// Razorpay key id. Supply the production key at build time, e.g.
  /// `flutter build apk --dart-define=RAZORPAY_KEY_ID=rzp_live_xxxx`.
  /// Without it the app falls back to the test key, which only works for
  /// test-mode orders.
  static const String razorpayKeyId = String.fromEnvironment(
    'RAZORPAY_KEY_ID',
    defaultValue: 'rzp_test_Tpmg07aMyYH1Oc',
  );
}
