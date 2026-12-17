import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../config/constants/app_constants.dart';
import '../session/user_session.dart';

/// Invoked when the backend rejects the stored session with a 401.
typedef SessionExpiredHandler = Future<void> Function();

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  static const String baseUrl = AppConstants.baseUrl;

  /// Set by the app shell to send the customer back to the login screen.
  static SessionExpiredHandler? onSessionExpired;

  static Future<void>? _sessionExpiryTask;

  late final Dio dio;

  ApiClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Accept': 'application/json',
        },
      ),
    );

    // Automatically attach Bearer token to all outgoing requests if available
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = UserSession().token;
          if (token != null &&
              token.trim().isNotEmpty &&
              !options.headers.containsKey('Authorization')) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (error, handler) {
          // An expired token must end the session instead of leaving the app
          // in a state where every request fails silently.
          if (error.response?.statusCode == 401) {
            _handleSessionExpired(error.requestOptions.path);
          }
          return handler.next(error);
        },
      ),
    );

    // Only log essential errors in debug mode; disable verbose body logging to eliminate UI thread stalls
    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(
          requestHeader: false,
          requestBody: false,
          responseHeader: false,
          responseBody: false,
          error: true,
        ),
      );
    }
  }

  void setAuthToken(String token) {
    dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearAuthToken() {
    dio.options.headers.remove('Authorization');
  }

  /// Clears the dead session once, so a burst of parallel 401s does not
  /// trigger repeated logouts.
  static void _handleSessionExpired(String path) {
    if (_isAuthEndpoint(path)) return;
    if (UserSession().token == null || UserSession().token!.trim().isEmpty) {
      return;
    }
    final handler = onSessionExpired;
    if (handler == null) return;
    if (_sessionExpiryTask != null) return;

    _sessionExpiryTask = _runSessionExpiryHandler(handler);
  }

  static Future<void> _runSessionExpiryHandler(SessionExpiredHandler handler) async {
    try {
      await handler();
    } catch (e) {
      debugPrint('Session expiry handling failed: $e');
    } finally {
      _sessionExpiryTask = null;
    }
  }

  /// Login and registration endpoints legitimately answer 401 for bad
  /// credentials and must not log the customer out.
  static bool _isAuthEndpoint(String path) {
    const authPaths = [
      '/auth/login',
      '/auth/register',
      '/auth/google',
      '/auth/otp',
      '/auth/verify-otp',
      '/auth/refresh',
      '/auth/send-otp',
    ];
    return authPaths.any((p) => path.contains(p));
  }
}
