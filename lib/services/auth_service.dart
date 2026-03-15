import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_service.dart';
import '../core/app_constants.dart';

class AuthServiceResult {
  final bool success;
  final String? error;
  final String? accessToken;
  final String? refreshToken;
  final String? userId;

  AuthServiceResult({
    required this.success,
    this.error,
    this.accessToken,
    this.refreshToken,
    this.userId,
  });
}

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final _storage = const FlutterSecureStorage();
  final _api = ApiService();

  Future<AuthServiceResult> register(String mobileNumber, String username) async {
    try {
      final response = await _api.postPublic('/auth/register', {
        'mobileNumber': mobileNumber,
        'username': username,
      });

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200) {
        await _saveTokens(
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
          userId: data['userId'],
          mobileNumber: mobileNumber,
          username: username,
        );
        return AuthServiceResult(
          success: true,
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
          userId: data['userId'],
        );
      } else {
        return AuthServiceResult(success: false, error: data['error'] ?? 'Registration failed');
      }
    } catch (e) {
      return AuthServiceResult(success: false, error: 'Network error: $e');
    }
  }

  Future<AuthServiceResult> login(String mobileNumber) async {
    try {
      final response = await _api.postPublic('/auth/login', {
        'mobileNumber': mobileNumber,
      });

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200) {
        await _saveTokens(
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
          userId: data['userId'],
          mobileNumber: mobileNumber,
        );
        return AuthServiceResult(
          success: true,
          accessToken: data['accessToken'],
          refreshToken: data['refreshToken'],
          userId: data['userId'],
        );
      } else {
        return AuthServiceResult(success: false, error: data['error'] ?? 'Login failed');
      }
    } catch (e) {
      return AuthServiceResult(success: false, error: 'Network error: $e');
    }
  }

  Future<void> logout() async {
    await _storage.deleteAll();
    _api.invalidateCache();
  }

  Future<bool> isLoggedIn() async {
    final token = await _storage.read(key: AppConstants.accessTokenKey);
    return token != null && token.isNotEmpty;
  }

  Future<String?> getMobileNumber() async {
    return _storage.read(key: AppConstants.mobileNumberKey);
  }

  Future<String?> getUsername() async {
    return _storage.read(key: AppConstants.usernameKey);
  }

  Future<String?> getUserId() async {
    return _storage.read(key: AppConstants.userIdKey);
  }

  Future<void> _saveTokens({
    required String accessToken,
    required String refreshToken,
    required String userId,
    required String mobileNumber,
    String? username,
  }) async {
    await Future.wait([
      _storage.write(key: AppConstants.accessTokenKey, value: accessToken),
      _storage.write(key: AppConstants.refreshTokenKey, value: refreshToken),
      _storage.write(key: AppConstants.userIdKey, value: userId),
      _storage.write(key: AppConstants.mobileNumberKey, value: mobileNumber),
      if (username != null) _storage.write(key: AppConstants.usernameKey, value: username),
    ]);
    _api.invalidateCache();
  }
}
