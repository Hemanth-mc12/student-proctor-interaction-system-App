// lib/core/api/api_client.dart
// Central HTTP client using Dio — handles auth, errors, refresh

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiClient {
  // Live Render backend domain
  static const String _renderHost =
      'student-proctor-interaction-system-app.onrender.com';

  static const String baseUrl = kReleaseMode
      ? 'https://$_renderHost/api/v1'
      : 'http://127.0.0.1:8000/api/v1';

  static const String wsBase = kReleaseMode
      ? 'wss://$_renderHost/ws'
      : 'ws://127.0.0.1:8000/ws';

  // Singleton instance
  static final ApiClient _instance = ApiClient._internal();

  factory ApiClient() => _instance;

  late final Dio dio;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  // Private constructor
  ApiClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        // Add access token to every request
        onRequest: (options, handler) async {
          final token = await _storage.read(key: 'access_token');

          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }

          return handler.next(options);
        },

        // Handle errors
        onError: (DioException error, handler) async {
          if (error.response?.statusCode == 401) {
            // Try refreshing the access token
            final refreshed = await _refreshToken();

            if (refreshed) {
              final token = await _storage.read(key: 'access_token');

              if (token != null) {
                error.requestOptions.headers['Authorization'] = 'Bearer $token';

                try {
                  // Retry original request
                  final response = await dio.fetch(error.requestOptions);

                  return handler.resolve(response);
                } catch (e) {
                  return handler.next(error);
                }
              }
            }
          }

          return handler.next(error);
        },
      ),
    );
  }

  // --------------------------------------------------
  // Refresh Access Token
  // --------------------------------------------------

  Future<bool> _refreshToken() async {
    try {
      final refresh = await _storage.read(key: 'refresh_token');

      if (refresh == null || refresh.isEmpty) {
        return false;
      }

      // Use a separate Dio instance so the refresh request
      // does not trigger the interceptor again.
      final refreshDio = Dio();

      final response = await refreshDio.post(
        '$baseUrl/auth/token/refresh/',
        data: {'refresh': refresh},
      );

      final newAccessToken = response.data['access'];

      if (newAccessToken == null) {
        return false;
      }

      await _storage.write(
        key: 'access_token',
        value: newAccessToken.toString(),
      );

      return true;
    } catch (e) {
      return false;
    }
  }

  // --------------------------------------------------
  // Save Tokens
  // --------------------------------------------------

  Future<void> saveTokens(String access, String refresh) async {
    await _storage.write(key: 'access_token', value: access);

    await _storage.write(key: 'refresh_token', value: refresh);
  }

  // --------------------------------------------------
  // Clear Tokens
  // --------------------------------------------------

  Future<void> clearTokens() async {
    await _storage.deleteAll();
  }

  // --------------------------------------------------
  // Get Access Token
  // --------------------------------------------------

  Future<String?> getAccessToken() async {
    return await _storage.read(key: 'access_token');
  }

  // --------------------------------------------------
  // Get Refresh Token
  // --------------------------------------------------

  Future<String?> getRefreshToken() async {
    return await _storage.read(key: 'refresh_token');
  }

  // --------------------------------------------------
  // WebSocket URL
  // --------------------------------------------------

  String wsUrl(int groupId) {
    return '$wsBase/chat/$groupId/';
  }
}