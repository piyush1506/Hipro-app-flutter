import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/api_client.dart';
import '../services/push_notification_service.dart';

 class UserSession {
  static final UserSession _instance = UserSession._internal();
  factory UserSession() => _instance;
  UserSession._internal();

  static SharedPreferences? _prefs;
  static SharedPreferences? get prefs => _prefs;

  String? id;
  String? name;
  String? email;
  String? token;
  String? photoUrl;
  String? phone;
  String? city;

  static const String defaultCity = 'Bhilwara';

  /// The JWT is kept in the platform keystore instead of plain preferences.
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  /// Global reactive notifier for selected city
  final ValueNotifier<String> selectedCityNotifier =
      ValueNotifier<String>(defaultCity);

  String? get userId => id;
  String? get userName => name;
  String? get userEmail => email;
  String? get userPhone => phone;
  String get selectedCity =>
      (city != null && city!.trim().isNotEmpty) ? city! : defaultCity;

  /// True only after the customer has actually picked a city. The default
  /// fallback city must not count as a choice, otherwise the city onboarding
  /// screen can never be reached.
  bool get hasSelectedCity => _cityChosen;

  static const String _keyId = 'user_id';
  static const String _keyName = 'user_name';
  static const String _keyEmail = 'user_email';
  static const String _keyToken = 'user_token';
  static const String _keyPhoto = 'user_photo';
  static const String _keyPhone = 'user_phone';
  static const String _keyCity = 'user_selected_city';
  static const String _keyCityChosen = 'user_city_chosen';

  bool _cityChosen = false;

  /// Initializes SharedPreferences and restores user session from disk
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final instance = UserSession();

    instance.id = _prefs?.getString(_keyId);
    instance.name = _prefs?.getString(_keyName);
    instance.email = _prefs?.getString(_keyEmail);
    instance.token = await _readToken();
    instance.photoUrl = _prefs?.getString(_keyPhoto);
    instance.phone = _prefs?.getString(_keyPhone);
    final savedCity = _prefs?.getString(_keyCity);
    instance.city = (savedCity != null && savedCity.trim().isNotEmpty)
        ? savedCity.trim()
        : defaultCity;
    instance.selectedCityNotifier.value = instance.city!;
    instance._cityChosen = _prefs?.getBool(_keyCityChosen) ??
        (savedCity != null &&
            savedCity.trim().isNotEmpty &&
            savedCity.trim() != defaultCity);

    if (instance.token != null && instance.token!.isNotEmpty) {
      ApiClient().setAuthToken(instance.token!);
    }
  }

  /// Reads the JWT from the encrypted store, migrating tokens written by
  /// older builds that kept them in plain SharedPreferences.
  static Future<String?> _readToken() async {
    try {
      final secureToken = await _secureStorage.read(key: _keyToken);
      if (secureToken != null && secureToken.isNotEmpty) return secureToken;
    } catch (e) {
      debugPrint('Secure token read failed: $e');
    }

    final legacy = _prefs?.getString(_keyToken);
    if (legacy != null && legacy.isNotEmpty) {
      await _writeToken(legacy);
      return legacy;
    }
    return null;
  }

  static Future<void> _writeToken(String token) async {
    try {
      await _secureStorage.write(key: _keyToken, value: token);
      await _prefs?.remove(_keyToken);
    } catch (e) {
      debugPrint('Secure token write failed, falling back to preferences: $e');
      await _prefs?.setString(_keyToken, token);
    }
  }

  static Future<void> _deleteToken() async {
    try {
      await _secureStorage.delete(key: _keyToken);
    } catch (e) {
      debugPrint('Secure token delete failed: $e');
    }
    await _prefs?.remove(_keyToken);
  }

  /// Sets and persists the user's selected delivery city
  Future<void> setSelectedCity(String newCity) async {
    final cleanCity = newCity.trim();
    if (cleanCity.isEmpty) return;
    city = cleanCity;
    selectedCityNotifier.value = cleanCity;
    _cityChosen = true;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setString(_keyCity, cleanCity);
    await _prefs?.setBool(_keyCityChosen, true);
  }

  /// Whether a valid user session is stored 
  bool get isLoggedIn {
    return token != null && token!.trim().isNotEmpty;
  }

  /// Persists user credentials to disk
  Future<void> setUser({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? photoUrl,
    String? token,
  }) async {
      this.id = id ?? this.id;
      this.name = name ?? this.name;
      this.phone = phone ?? this.phone;
      this.photoUrl = photoUrl ?? this.photoUrl;
      this.token = token ?? this.token;
      this.email = email ?? this.email;
   
    _prefs ??= await SharedPreferences.getInstance();
    if (this.id != null) await _prefs?.setString(_keyId, this.id!);
    if (this.name != null) await _prefs?.setString(_keyName, this.name!);
    if (this.email != null) await _prefs?.setString(_keyEmail, this.email!);
    if (this.photoUrl != null) await _prefs?.setString(_keyPhoto, this.photoUrl!);
    if (this.phone != null) await _prefs?.setString(_keyPhone, this.phone!);

    if (this.token != null) {
      await _writeToken(this.token!);
      ApiClient().setAuthToken(this.token!);
      final fcm = PushNotificationService().fcmToken;
      if (fcm != null) {
        PushNotificationService().syncTokenWithBackend(fcm);
      }
    }
  }

  /// Persists the customer's phone number, e.g. after it was collected on the
  /// payment screen, so it survives an app restart.
  Future<void> setPhone(String value) async {
    final clean = value.trim();
    if (clean.isEmpty) return;
    phone = clean;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.setString(_keyPhone, clean);
  }

  /// Clears user credentials from memory and disk on logout
  Future<void> clear() async {
    id = null;
    name = null;
    email = null;
    photoUrl = null;
    token = null;
    phone = null;

    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.remove(_keyId);
    await _prefs?.remove(_keyName);
    await _prefs?.remove(_keyEmail);
    await _deleteToken();
    await _prefs?.remove(_keyPhoto);
    await _prefs?.remove(_keyPhone);

    ApiClient().clearAuthToken();
  }
}