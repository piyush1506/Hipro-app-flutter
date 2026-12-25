import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fib_config.dart';

class FibApiException implements Exception {
  final String message;
  final int? statusCode;

  const FibApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class FibUser {
  final String id;
  final String username;
  final String email;
  final String phoneNumber;

  const FibUser({
    this.id = '',
    this.username = '',
    this.email = '',
    this.phoneNumber = '',
  });

  bool get hasName => username.trim().isNotEmpty;

  String get displayName {
    if (hasName) return username.trim();
    if (phoneNumber.trim().isNotEmpty) return phoneNumber.trim();
    if (email.trim().isNotEmpty) return email.trim();
    return 'FreshInBasket customer';
  }

  factory FibUser.fromJson(Map<String, dynamic> json) {
    return FibUser(
      id: (json['id'] ?? json['user_id'] ?? json['pk'])?.toString() ?? '',
      username: (json['username'] ??
              json['name'] ??
              json['full_name'] ??
              json['first_name'] ??
              json['display_name'])
              ?.toString() ??
          '',
      email: json['email']?.toString() ?? '',
      phoneNumber:
          (json['phone_number'] ?? json['phone'] ?? json['mobile'])?.toString() ??
              '',
    );
  }

  FibUser copyWith({String? username}) {
    return FibUser(
      id: id,
      username: username ?? this.username,
      email: email,
      phoneNumber: phoneNumber,
    );
  }
}

class FibAuthSession {
  final String accessToken;
  final String refreshToken;
  final FibUser user;
  final bool isNewUser;

  const FibAuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
    this.isNewUser = false,
  });
}

/// Owns the FreshInBasket login lifecycle.
///
/// Hipro users authenticate to FreshInBasket with the same mobile number using
/// FIB's OTP login. Tokens are kept separately from the Hipro JWT, so a Hipro
/// token is never forwarded to the third-party domain.
class FibAuthService {
  FibAuthService._() {
    ensureLoaded();
  }

  static final FibAuthService instance = FibAuthService._();

  static const String _keyAccess = 'fib_access_token';
  static const String _keyRefresh = 'fib_refresh_token';
  static const String _keyUser = 'fib_user';

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: FibConfig.baseUrl,
      connectTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 12),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );

  SharedPreferences? _prefs;
  Future<void>? _loading;

  String? _accessToken;
  String? _refreshToken;
  FibUser? _user;

  FibUser? get user => _user;
  bool get isAuthenticated =>
      _accessToken != null && _accessToken!.trim().isNotEmpty;

  FibAuthSession? get session {
    final access = _accessToken;
    final user = _user;
    if (access == null || access.isEmpty || user == null) return null;
    return FibAuthSession(
      accessToken: access,
      refreshToken: _refreshToken ?? '',
      user: user,
    );
  }

  Future<void> ensureLoaded() {
    return _loading ??= _load();
  }

  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    _accessToken = _prefs?.getString(_keyAccess);
    _refreshToken = _prefs?.getString(_keyRefresh);

    final rawUser = _prefs?.getString(_keyUser);
    if (rawUser != null && rawUser.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map) {
          _user = FibUser.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {
        // A corrupt cached profile should not block checkout. It is replaced
        // as soon as the user signs in again.
      }
    }
  }

  /// Sends a 6-digit login OTP to a 10-digit Indian mobile number.
  Future<String> sendOtp(String phoneNumber) async {
    final phone = _normalisePhone(phoneNumber);
    try {
      final res = await _dio.post(
        '/api/v1/auth/send-otp/',
        data: {'phone_number': phone},
      );
      final data = _asMap(res.data);
      final reqId = data['reqId'] ?? data['req_id'] ?? data['request_id'];
      if (reqId == null || reqId.toString().trim().isEmpty) {
        throw const FibApiException(
          'FreshInBasket did not return an OTP request id. Please try again.',
        );
      }
      return reqId.toString();
    } on DioException catch (e) {
      throw _dioException(e);
    }
  }

  Future<FibAuthSession> verifyOtp({
    required String phoneNumber,
    required String otpCode,
    required String requestId,
  }) async {
    final phone = _normalisePhone(phoneNumber);
    try {
      final res = await _dio.post(
        '/api/v1/auth/verify-otp/',
        data: {
          'phone_number': phone,
          'otp_code': otpCode.trim(),
          'reqId': requestId,
        },
      );
      final data = _asMap(res.data);
      return await _persistSession(
        data,
        isNewUser: data['is_new_user'] == true,
        fallbackPhone: phone,
      );
    } on DioException catch (e) {
      throw _dioException(e);
    }
  }

  Future<FibAuthSession> login({
    required String email,
    required String password,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/auth/login/',
        data: {'email': email.trim(), 'password': password},
      );
      return await _persistSession(_asMap(res.data));
    } on DioException catch (e) {
      throw _dioException(e);
    }
  }

  Future<FibUser?> fetchProfile() async {
    try {
      final res = await withAuth(
        (token) => _dio.get(
          '/api/v1/users/me/',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
      final data = _asMap(res.data);
      final rawUser = data['user'] is Map ? data['user'] : data;
      if (rawUser is Map && rawUser.isNotEmpty) {
        final parsed = FibUser.fromJson(Map<String, dynamic>.from(rawUser));
        final current = _user ?? const FibUser();
        _user = FibUser(
          id: parsed.id.isNotEmpty ? parsed.id : current.id,
          username: parsed.username.isNotEmpty ? parsed.username : current.username,
          email: parsed.email.isNotEmpty ? parsed.email : current.email,
          phoneNumber: parsed.phoneNumber.isNotEmpty
              ? parsed.phoneNumber
              : current.phoneNumber,
        );
        await _saveUser();
      }
      return _user;
    } on DioException catch (e) {
      throw _dioException(e);
    }
  }

  Future<void> updateName(String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const FibApiException('Please enter your name.');
    }

    try {
      final res = await withAuth(
        (token) => _dio.patch(
          '/api/v1/users/me/',
          data: {'username': cleanName},
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        ),
      );
      final data = _asMap(res.data);
      final rawUser = data['user'] is Map ? data['user'] : data;
      if (rawUser is Map && rawUser.isNotEmpty) {
        final parsed = FibUser.fromJson(Map<String, dynamic>.from(rawUser));
        final current = _user ?? const FibUser();
        _user = FibUser(
          id: parsed.id.isNotEmpty ? parsed.id : current.id,
          username: parsed.username.isNotEmpty ? parsed.username : cleanName,
          email: parsed.email.isNotEmpty ? parsed.email : current.email,
          phoneNumber: parsed.phoneNumber.isNotEmpty
              ? parsed.phoneNumber
              : current.phoneNumber,
        );
      } else {
        _user = (_user ?? const FibUser()).copyWith(username: cleanName);
      }
      await _saveUser();
    } on DioException catch (e) {
      throw _dioException(e);
    }
  }

  /// Returns a usable access token, refreshing it when it is close to expiry.
  Future<String?> getAccessToken({bool forceRefresh = false}) async {
    await ensureLoaded();

    if (forceRefresh || (_accessToken != null && _isExpiring(_accessToken!))) {
      final refreshed = await _refreshAccessToken();
      if (refreshed != null) return refreshed;
      if (forceRefresh) return null;
    }

    if (_accessToken != null && _accessToken!.trim().isNotEmpty) {
      return _accessToken;
    }

    if (_refreshToken != null && _refreshToken!.trim().isNotEmpty) {
      return _refreshAccessToken();
    }
    return null;
  }

  /// Runs an authenticated request and retries once after a 401.
  Future<T> withAuth<T>(Future<T> Function(String token) request) async {
    final token = await getAccessToken();
    if (token == null) {
      throw const FibApiException(
        'Please connect your FreshInBasket account to continue.',
        statusCode: 401,
      );
    }

    try {
      return await request(token);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        final refreshed = await getAccessToken(forceRefresh: true);
        if (refreshed != null) {
          return request(refreshed);
        }
      }
      rethrow;
    }
  }

  Future<String?> _refreshAccessToken() async {
    final refresh = _refreshToken;
    if (refresh == null || refresh.trim().isEmpty) return null;

    try {
      final res = await _dio.post(
        '/api/v1/auth/refresh/',
        data: {'refresh': refresh},
      );
      final data = _asMap(res.data);
      final access = data['access']?.toString();
      if (access == null || access.isEmpty) {
        await clear();
        return null;
      }
      _accessToken = access;
      _refreshToken = data['refresh']?.toString() ?? refresh;
      await _saveTokens();
      return _accessToken;
    } on DioException catch (e) {
      // Only clear if the refresh token is explicitly rejected (HTTP 401 or 403)
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        await clear();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<FibAuthSession> _persistSession(
    Map<String, dynamic> data, {
    bool isNewUser = false,
    String? fallbackPhone,
  }) async {
    final access = (data['access'] ??
            data['token'] ??
            data['accessToken'] ??
            data['access_token'] ??
            data['key'] ??
            data['tokens']?['access'] ??
            data['data']?['access'] ??
            data['data']?['token'])
        ?.toString();
    final refresh = (data['refresh'] ??
            data['refreshToken'] ??
            data['refresh_token'] ??
            data['tokens']?['refresh'] ??
            data['data']?['refresh'])
        ?.toString();
    if (access == null || access.trim().isEmpty) {
      throw const FibApiException(
        'FreshInBasket did not return a login token. Please try again.',
      );
    }

    final rawUser = data['user'] ?? data['data']?['user'] ?? data['profile'];
    FibUser user;
    if (rawUser is Map) {
      final parsed = FibUser.fromJson(Map<String, dynamic>.from(rawUser));
      user = FibUser(
        id: parsed.id,
        username: parsed.username,
        email: parsed.email,
        phoneNumber: parsed.phoneNumber.isNotEmpty
            ? parsed.phoneNumber
            : (fallbackPhone ?? ''),
      );
    } else {
      user = FibUser(
        phoneNumber: (data['phone_number'] ?? data['phone'] ?? fallbackPhone ?? '').toString(),
        username: (data['username'] ?? data['name'] ?? '').toString(),
      );
    }

    _accessToken = access;
    _refreshToken = refresh ?? _refreshToken;
    _user = user;
    await _saveTokens();
    await _saveUser();

    // Fetch full profile so newly created/linked account fields persist locally.
    try {
      await fetchProfile();
    } catch (_) {}

    return FibAuthSession(
      accessToken: access,
      refreshToken: _refreshToken ?? '',
      user: _user ?? user,
      isNewUser: isNewUser,
    );
  }

  Future<void> _saveTokens() async {
    _prefs ??= await SharedPreferences.getInstance();
    if (_accessToken != null) {
      await _prefs?.setString(_keyAccess, _accessToken!);
    }
    if (_refreshToken != null) {
      await _prefs?.setString(_keyRefresh, _refreshToken!);
    }
  }

  Future<void> _saveUser() async {
    _prefs ??= await SharedPreferences.getInstance();
    final user = _user;
    if (user != null) {
      await _prefs?.setString(
        _keyUser,
        jsonEncode({
          'id': user.id,
          'username': user.username,
          'email': user.email,
          'phone_number': user.phoneNumber,
        }),
      );
    }
  }

  /// Signs out locally. The remote logout call is best-effort because the
  /// local session must be cleared even when the network is unavailable.
  Future<void> logout() async {
    await ensureLoaded();
    final access = _accessToken;
    final refresh = _refreshToken;

    if (access != null && refresh != null) {
      try {
        await _dio.post(
          '/api/v1/auth/logout/',
          data: {'refresh': refresh},
          options: Options(headers: {'Authorization': 'Bearer $access'}),
        );
      } catch (_) {
        // Ignore remote logout failures.
      }
    }
    await clear();
  }

  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
    _user = null;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs?.remove(_keyAccess);
    await _prefs?.remove(_keyRefresh);
    await _prefs?.remove(_keyUser);
  }

  static String _normalisePhone(String phoneNumber) {
    final digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return digits;
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    throw const FibApiException('Please enter a valid 10-digit mobile number.');
  }

  static bool _isExpiring(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map) return false;
      final exp = payload['exp'];
      if (exp is! num) return false;
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
      return DateTime.now().isAfter(
        expiresAt.subtract(const Duration(seconds: 30)),
      );
    } catch (_) {
      return false;
    }
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  static FibApiException _dioException(DioException error) {
    final data = error.response?.data;
    String? message;

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final nonField = map['non_field_errors'];
      if (nonField is List && nonField.isNotEmpty) {
        message = nonField.first.toString();
      }
      message ??= map['detail']?.toString();
      message ??= map['error']?.toString();
      message ??= map['message']?.toString();

      if (message == null) {
        for (final entry in map.entries) {
          final value = entry.value;
          if (value is List && value.isNotEmpty) {
            message = '${entry.key}: ${value.first}';
            break;
          }
          if (value is String && value.trim().isNotEmpty) {
            message = value;
            break;
          }
        }
      }
    } else if (data is List && data.isNotEmpty) {
      final first = data.first;
      if (first is Map) {
        message = first['message']?.toString() ??
            first['detail']?.toString() ??
            first['error']?.toString();
      } else {
        message = first.toString();
      }
    } else if (data is String &&
        data.trim().isNotEmpty &&
        !data.trim().startsWith('<')) {
      message = data;
    }

    return FibApiException(
      message ?? error.message ?? 'FreshInBasket request failed.',
      statusCode: error.response?.statusCode,
    );
  }
}

/// Public bridge so other FreshInBasket services can reuse the same error
/// parsing without exposing the auth service internals.
FibApiException fibExceptionFromDio(DioException error) =>
    FibAuthService._dioException(error);
