import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/app_config.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String? _token;
  String? _refreshToken;
  String? _tenantId;
  String? _storeId;
  bool _isRefreshing = false;
  
  Future<String?> getToken() async {
    if (_token != null) return _token;
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('access_token');
    return _token;
  }

  Future<String?> getRefreshToken() async {
    if (_refreshToken != null) return _refreshToken;
    final prefs = await SharedPreferences.getInstance();
    _refreshToken = prefs.getString('refresh_token');
    return _refreshToken;
  }

  Future<void> saveToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', token);
  }

  Future<void> saveRefreshToken(String refreshToken) async {
    _refreshToken = refreshToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('refresh_token', refreshToken);
  }

  Future<void> saveTokens(String accessToken, String refreshToken) async {
    await saveToken(accessToken);
    await saveRefreshToken(refreshToken);
  }

  Future<void> clearToken() async {
    _token = null;
    _refreshToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
  }

  Future<bool> refreshAccessToken() async {
    // Prevent multiple simultaneous refresh attempts
    if (_isRefreshing) {
      // Wait for ongoing refresh to complete
      int attempts = 0;
      while (_isRefreshing && attempts < 50) {
        await Future.delayed(const Duration(milliseconds: 100));
        attempts++;
      }
      return _token != null;
    }

    _isRefreshing = true;
    try {
      final refreshToken = await getRefreshToken();
      if (refreshToken == null) {
        debugPrint('No refresh token available');
        return false;
      }

      final url = '${AppConfig.baseUrl}/mobile/auth/refresh';
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': refreshToken}),
      );

      final result = _handleResponse(response);
      
      if (result['success'] == true) {
        final newAccessToken = result['accessToken'] as String?;
        final newRefreshToken = result['refreshToken'] as String?;
        
        if (newAccessToken != null) {
          await saveToken(newAccessToken);
          if (newRefreshToken != null) {
            await saveRefreshToken(newRefreshToken);
          }
          _logResponse('POST', url, response.statusCode, result);
          return true;
        }
      }
      
      // If refresh fails, clear tokens
      await clearToken();
      return false;
    } catch (e) {
      debugPrint('Token refresh error: $e');
      await clearToken();
      return false;
    } finally {
      _isRefreshing = false;
    }
  }

  Future<String?> getTenantId() async {
    if (_tenantId != null) return _tenantId;
    final prefs = await SharedPreferences.getInstance();
    _tenantId = prefs.getString('tenant_id');
    return _tenantId;
  }

  Future<void> saveTenantId(String tenantId) async {
    _tenantId = tenantId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tenant_id', tenantId);
  }

  Future<String?> getStoreId() async {
    if (_storeId != null) return _storeId;
    final prefs = await SharedPreferences.getInstance();
    _storeId = prefs.getString('store_id');
    return _storeId;
  }

  Future<void> saveStoreId(String? storeId) async {
    _storeId = storeId;
    final prefs = await SharedPreferences.getInstance();
    if (storeId != null) {
      await prefs.setString('store_id', storeId);
    } else {
      await prefs.remove('store_id');
    }
  }

  Future<void> clearTenantStore() async {
    _tenantId = null;
    _storeId = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('tenant_id');
    await prefs.remove('store_id');
  }

  Future<Map<String, String>> _getHeaders({bool requiresAuth = false}) async {
    final headers = {
      'Content-Type': 'application/json',
    };
    
    if (requiresAuth) {
      final token = await getToken();
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }
    
    return headers;
  }

  void _logRequest(String method, String url, Map<String, String> headers, Map<String, dynamic>? body) {
    if (kDebugMode) {
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('📤 API REQUEST');
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('Method: $method');
      debugPrint('URL: $url');
      debugPrint('Headers: ${jsonEncode(headers)}');
      if (body != null) {
        debugPrint('Body: ${jsonEncode(body)}');
      }
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    }
  }

  void _logResponse(String method, String url, int statusCode, Map<String, dynamic> response, {Duration? duration}) {
    if (kDebugMode) {
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('📥 API RESPONSE');
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('Method: $method');
      debugPrint('URL: $url');
      debugPrint('Status Code: $statusCode');
      if (duration != null) {
        debugPrint('Duration: ${duration.inMilliseconds}ms');
      }
      debugPrint('Response: ${jsonEncode(response)}');
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    }
  }

  void _logError(String method, String url, dynamic error) {
    if (kDebugMode) {
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('❌ API ERROR');
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      debugPrint('Method: $method');
      debugPrint('URL: $url');
      debugPrint('Error: $error');
      debugPrint('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
    }
  }

  Future<String> _buildUrl(String endpoint, {String? tenantId, String? storeId}) async {
    String url = '${AppConfig.baseUrl}$endpoint';
    final uri = Uri.parse(url);
    final queryParams = Map<String, String>.from(uri.queryParameters);
    
    // Add tenantId and storeId if provided or available
    final effectiveTenantId = tenantId ?? _tenantId ?? await getTenantId();
    final effectiveStoreId = storeId ?? _storeId ?? await getStoreId();
    
    if (effectiveTenantId != null) {
      queryParams['tenantId'] = effectiveTenantId;
    }
    if (effectiveStoreId != null) {
      queryParams['storeId'] = effectiveStoreId;
    }
    
    // Rebuild URI with updated query parameters
    final newUri = uri.replace(queryParameters: queryParams);
    return newUri.toString();
  }

  Future<Map<String, dynamic>> get(String endpoint, {bool requiresAuth = false, String? tenantId, String? storeId}) async {
    final url = await _buildUrl(endpoint, tenantId: tenantId, storeId: storeId);
    final startTime = DateTime.now();
    
    try {
      final headers = await _getHeaders(requiresAuth: requiresAuth);
      _logRequest('GET', url, headers, null);
      
      var response = await http.get(
        Uri.parse(url),
        headers: headers,
      );
      
      // If 401 and requires auth, try to refresh token and retry once
      if (response.statusCode == 401 && requiresAuth) {
        final refreshed = await refreshAccessToken();
        if (refreshed) {
          // Retry with new token
          final newHeaders = await _getHeaders(requiresAuth: requiresAuth);
          _logRequest('GET', url, newHeaders, null);
          response = await http.get(
            Uri.parse(url),
            headers: newHeaders,
          );
        } else {
          // Refresh failed, return error
          final duration = DateTime.now().difference(startTime);
          _logError('GET', url, 'Token refresh failed');
          return {'success': false, 'error': 'Session expired. Please sign in again.'};
        }
      }
      
      final duration = DateTime.now().difference(startTime);
      final result = _handleResponse(response);
      _logResponse('GET', url, response.statusCode, result, duration: duration);
      
      return result;
    } catch (e) {
      final duration = DateTime.now().difference(startTime);
      _logError('GET', url, e);
      // Return generic error - auth provider will convert to user-friendly message
      return {'success': false, 'error': 'Network error occurred'};
    }
  }

  Future<Map<String, dynamic>> post(String endpoint, Map<String, dynamic> data, {bool requiresAuth = false, String? tenantId, String? storeId}) async {
    final url = await _buildUrl(endpoint, tenantId: tenantId, storeId: storeId);
    final startTime = DateTime.now();
    
    try {
      final headers = await _getHeaders(requiresAuth: requiresAuth);
      _logRequest('POST', url, headers, data);
      
      var response = await http.post(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(data),
      );
      
      // If 401 and requires auth, try to refresh token and retry once
      if (response.statusCode == 401 && requiresAuth) {
        final refreshed = await refreshAccessToken();
        if (refreshed) {
          // Retry with new token
          final newHeaders = await _getHeaders(requiresAuth: requiresAuth);
          _logRequest('POST', url, newHeaders, data);
          response = await http.post(
            Uri.parse(url),
            headers: newHeaders,
            body: jsonEncode(data),
          );
        } else {
          // Refresh failed, return error
          final duration = DateTime.now().difference(startTime);
          _logError('POST', url, 'Token refresh failed');
          return {'success': false, 'error': 'Session expired. Please sign in again.'};
        }
      }
      
      final duration = DateTime.now().difference(startTime);
      final result = _handleResponse(response);
      _logResponse('POST', url, response.statusCode, result, duration: duration);
      
      return result;
    } catch (e) {
      final duration = DateTime.now().difference(startTime);
      _logError('POST', url, e);
      // Return generic error - auth provider will convert to user-friendly message
      return {'success': false, 'error': 'Network error occurred'};
    }
  }

  Future<Map<String, dynamic>> put(String endpoint, Map<String, dynamic> data, {bool requiresAuth = false, String? tenantId, String? storeId}) async {
    final url = await _buildUrl(endpoint, tenantId: tenantId, storeId: storeId);
    final startTime = DateTime.now();
    
    try {
      final headers = await _getHeaders(requiresAuth: requiresAuth);
      _logRequest('PUT', url, headers, data);
      
      var response = await http.put(
        Uri.parse(url),
        headers: headers,
        body: jsonEncode(data),
      );
      
      // If 401 and requires auth, try to refresh token and retry once
      if (response.statusCode == 401 && requiresAuth) {
        final refreshed = await refreshAccessToken();
        if (refreshed) {
          // Retry with new token
          final newHeaders = await _getHeaders(requiresAuth: requiresAuth);
          _logRequest('PUT', url, newHeaders, data);
          response = await http.put(
            Uri.parse(url),
            headers: newHeaders,
            body: jsonEncode(data),
          );
        } else {
          // Refresh failed, return error
          final duration = DateTime.now().difference(startTime);
          _logError('PUT', url, 'Token refresh failed');
          return {'success': false, 'error': 'Session expired. Please sign in again.'};
        }
      }
      
      final duration = DateTime.now().difference(startTime);
      final result = _handleResponse(response);
      _logResponse('PUT', url, response.statusCode, result, duration: duration);
      
      return result;
    } catch (e) {
      final duration = DateTime.now().difference(startTime);
      _logError('PUT', url, e);
      // Return generic error - auth provider will convert to user-friendly message
      return {'success': false, 'error': 'Network error occurred'};
    }
  }

  Future<Map<String, dynamic>> delete(String endpoint, {bool requiresAuth = false, String? tenantId, String? storeId}) async {
    final url = await _buildUrl(endpoint, tenantId: tenantId, storeId: storeId);
    final startTime = DateTime.now();
    
    try {
      final headers = await _getHeaders(requiresAuth: requiresAuth);
      _logRequest('DELETE', url, headers, null);
      
      var response = await http.delete(
        Uri.parse(url),
        headers: headers,
      );
      
      // If 401 and requires auth, try to refresh token and retry once
      if (response.statusCode == 401 && requiresAuth) {
        final refreshed = await refreshAccessToken();
        if (refreshed) {
          // Retry with new token
          final newHeaders = await _getHeaders(requiresAuth: requiresAuth);
          _logRequest('DELETE', url, newHeaders, null);
          response = await http.delete(
            Uri.parse(url),
            headers: newHeaders,
          );
        } else {
          // Refresh failed, return error
          final duration = DateTime.now().difference(startTime);
          _logError('DELETE', url, 'Token refresh failed');
          return {'success': false, 'error': 'Session expired. Please sign in again.'};
        }
      }
      
      final duration = DateTime.now().difference(startTime);
      final result = _handleResponse(response);
      _logResponse('DELETE', url, response.statusCode, result, duration: duration);
      
      return result;
    } catch (e) {
      final duration = DateTime.now().difference(startTime);
      _logError('DELETE', url, e);
      // Return generic error - calling code will convert to user-friendly message
      return {'success': false, 'error': 'Network error occurred'};
    }
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    try {
      final data = jsonDecode(response.body);
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return data;
      } else {
        // Return the error from API if available, otherwise generic message
        // The error will be converted to user-friendly message by the provider
        return {
          'success': false,
          'error': data['error'] ?? 'Request failed',
        };
      }
    } catch (e) {
      // Log parsing error but return generic message
      debugPrint('❌ [ApiService] Failed to parse response: $e');
      debugPrint('❌ [ApiService] Response body: ${response.body}');
      return {
        'success': false,
        'error': 'Invalid response from server',
      };
    }
  }

  /// Get signed URL for Supabase Storage images
  /// Since the bucket is now public, this method just returns the URL as-is
  /// Kept for backward compatibility
  Future<String> getSignedUrl(String url) async {
    // Bucket is public, so we can use URLs directly without signing
    return url;
  }
}

