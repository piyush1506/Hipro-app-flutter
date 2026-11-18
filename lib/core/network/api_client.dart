import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../config/constants/app_constants.dart';
import '../session/user_session.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;

  static const String baseUrl = AppConstants.baseUrl;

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
}