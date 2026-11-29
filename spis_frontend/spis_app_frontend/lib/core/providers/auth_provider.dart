// lib/core/providers/auth_provider.dart

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import '../api/api_client.dart';
import '../models/models.dart';

enum AuthState {
  idle,
  loading,
  authenticated,
  error,
}

class AuthProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  User? _user;
  AuthState _state = AuthState.idle;
  String? _error;

  // ============================================================
  // GETTERS
  // ============================================================

  User? get user => _user;

  AuthState get state => _state;

  String? get error => _error;

  bool get isAuthenticated => _user != null;

  // ============================================================
  // ROLE CHECKS
  // ============================================================

  bool get isStudent => _user?.role == 'student';

  bool get isProctor => _user?.role == 'proctor';

  bool get isProfessor => _user?.role == 'professor';

  bool get isHOD => _user?.role == 'hod';

  bool get isAdmin => _user?.role == 'admin';

  // ============================================================
  // LOGIN
  // ============================================================

  Future<bool> login(
    String username,
    String password,
  ) async {
    _state = AuthState.loading;
    _error = null;

    notifyListeners();

    try {
      final res = await _api.dio.post(
        '/auth/login/',
        data: {
          'username': username,
          'password': password,
        },
      );

      // --------------------------------------------------------
      // SAVE JWT TOKENS
      // --------------------------------------------------------

      await _api.saveTokens(
        res.data['access'],
        res.data['refresh'],
      );

      // --------------------------------------------------------
      // SAVE USER
      // --------------------------------------------------------

      _user = User.fromJson(
        res.data['user'],
      );

      _state = AuthState.authenticated;

      notifyListeners();

      return true;
    } on DioException catch (e) {
      final data = e.response?.data;

      if (data is Map<String, dynamic>) {
        _error =
            data['detail']?.toString() ??
            data['message']?.toString() ??
            'Login failed. Check your credentials.';
      } else {
        _error =
            'Login failed. Check your credentials.';
      }

      _state = AuthState.error;

      notifyListeners();

      return false;
    } catch (_) {
      _error =
          'Something went wrong. Please try again.';

      _state = AuthState.error;

      notifyListeners();

      return false;
    }
  }

  // ============================================================
  // LOAD CURRENT USER
  // ============================================================

  Future<bool> loadCurrentUser() async {
    try {
      final res = await _api.dio.get(
        '/auth/me/',
      );

      _user = User.fromJson(
        res.data,
      );

      _state = AuthState.authenticated;

      notifyListeners();

      return true;
    } catch (_) {
      return false;
    }
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> logout() async {
    try {
      final refresh =
          await _api.getRefreshToken();

      if (refresh != null &&
          refresh.isNotEmpty) {
        await _api.dio.post(
          '/auth/logout/',
          data: {
            'refresh': refresh,
          },
        );
      }
    } catch (_) {
      // Ignore logout API errors.
    }

    await _api.clearTokens();

    _user = null;
    _state = AuthState.idle;
    _error = null;

    notifyListeners();
  }

  // ============================================================
  // CLEAR ERROR
  // ============================================================

  void clearError() {
    _error = null;
    _state = AuthState.idle;

    notifyListeners();
  }

  // ============================================================
  // ROLE-BASED DASHBOARD
  // ============================================================

  String get dashboardRoute {
    switch (_user?.role) {
      case 'student':
        return '/student-home';

      case 'proctor':
        return '/proctor-home';

      case 'professor':
        return '/professor-home';

      case 'hod':
        return '/hod-home';

      case 'admin':
        return '/admin-home';

      default:
        return '/login';
    }
  }
}