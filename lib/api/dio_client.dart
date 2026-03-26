// lib/api/dio_client.dart

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'; // Added for debugPrint
import 'package:shared_preferences/shared_preferences.dart';

class DioClient {
  // Private constructor
  DioClient._();

  static final DioClient instance = DioClient._();

  static final Dio _dio = _createDio();
  static Dio get dio => _dio;

  static Dio _createDio() {
    final dio = Dio(BaseOptions(
      baseUrl: "http://16.16.107.254/api/",
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Accept': 'application/json',
      },
    ));

    // 1. Auth Interceptor (Injects Token)
    dio.interceptors.add(AuthInterceptor());

    // 2. NEW: Logging Interceptor (Shows all API routes and responses in VS Code Terminal)
    dio.interceptors.add(LogInterceptor(
      request: true,
      requestHeader: true,
      requestBody: true,
      responseHeader: false, // Set to false to avoid terminal clutter
      responseBody: true,
      error: true,
      logPrint: (object) {
        // Forces the log to print clearly in the VS Code Debug Console/Terminal
        debugPrint('API LOG 🌐: $object');
      },
    ));

    return dio;
  }
}

class AuthInterceptor extends Interceptor {
  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.path.contains('/outlet/login')) {
      return super.onRequest(options, handler);
    }

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    super.onRequest(options, handler);
  }
}
