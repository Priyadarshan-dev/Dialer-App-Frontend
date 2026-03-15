import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../core/app_constants.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  final _storage = const FlutterSecureStorage();
  String? _cachedAccessToken;

  Future<String?> _getAccessToken() async {
    _cachedAccessToken ??= await _storage.read(key: AppConstants.accessTokenKey);
    return _cachedAccessToken;
  }

  void invalidateCache() {
    _cachedAccessToken = null;
  }

  Future<Map<String, String>> _authHeaders() async {
    final token = await _getAccessToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // Unauthenticated POST
  Future<http.Response> postPublic(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('${AppConstants.baseUrl}$path');
    return http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
  }

  // Authenticated GET
  Future<http.Response> get(String path) async {
    final uri = Uri.parse('${AppConstants.baseUrl}$path');
    final headers = await _authHeaders();
    final response = await http.get(uri, headers: headers);
    if (response.statusCode == 401) {
      final refreshed = await _tryRefreshToken();
      if (refreshed) {
        final newHeaders = await _authHeaders();
        return http.get(uri, headers: newHeaders);
      }
    }
    return response;
  }

  // Authenticated POST
  Future<http.Response> post(String path, Map<String, dynamic> body) async {
    final uri = Uri.parse('${AppConstants.baseUrl}$path');
    final headers = await _authHeaders();
    final response = await http.post(
      uri,
      headers: headers,
      body: jsonEncode(body),
    );
    if (response.statusCode == 401) {
      final refreshed = await _tryRefreshToken();
      if (refreshed) {
        final newHeaders = await _authHeaders();
        return http.post(uri, headers: newHeaders, body: jsonEncode(body));
      }
    }
    return response;
  }

  Future<bool> _tryRefreshToken() async {
    try {
      final refreshToken = await _storage.read(key: AppConstants.refreshTokenKey);
      if (refreshToken == null) return false;

      final response = await postPublic('/auth/refresh', {'refreshToken': refreshToken});
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final newToken = data['accessToken'];
        await _storage.write(key: AppConstants.accessTokenKey, value: newToken);
        _cachedAccessToken = newToken;
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}
