import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/push_notification_service.dart';
import '../utils/app_config.dart';
import '../utils/error_handler.dart';

class AuthProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  User? _user;
  bool _isLoading = false;
  String? _error;

  User? get user => _user;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _user != null;

  /// Convert technical errors to user-friendly messages
  String _getUserFriendlyError(dynamic error) {
    return ErrorHandler.getUserFriendlyError(error);
  }

  /// Get Web Client ID from Android strings.xml
  Future<String?> _getWebClientId() async {
    try {
      const platform = MethodChannel('com.grofuze.customer/web_client_id');
      final String? webClientId = await platform.invokeMethod('getWebClientId');
      return webClientId;
    } catch (e) {
      debugPrint('⚠️ [AuthProvider] Method channel not available, using AndroidManifest: $e');
      // Fallback: Return null to use AndroidManifest default
      return null;
    }
  }

  Future<bool> signUp(String email, String password, String name, {String? phone, String? tenantId, String? storeId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    debugPrint('📝 [AuthProvider] Starting sign up for: $email');
    
    try {
      final response = await _apiService.post(
        AppConfig.authSignup,
        {
          'email': email,
          'password': password,
          'name': name,
          if (phone != null) 'phone': phone,
          if (tenantId != null) 'tenantId': tenantId,
          if (storeId != null) 'storeId': storeId,
        },
        requiresAuth: false,
        tenantId: tenantId,
        storeId: storeId,
      );

      debugPrint('✅ [AuthProvider] Sign up API response: ${response['success']}');

      _isLoading = false;

      if (response['success'] == true) {
        _user = User.fromJson(response['user']);
        debugPrint('✅ [AuthProvider] Sign up successful for user: ${_user?.email}');
        
        // Initialize push notifications after successful sign up
        try {
          await PushNotificationService().initialize();
          debugPrint('✅ [AuthProvider] Push notifications initialized');
        } catch (e) {
          debugPrint('⚠️ [AuthProvider] Failed to initialize push notifications: $e');
        }
        
        notifyListeners();
        return true;
      } else {
        final apiError = response['error'] ?? 'Sign up failed';
        debugPrint('❌ [AuthProvider] Sign up failed: $apiError');
        _error = _getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AuthProvider] Sign up exception: $e');
      _error = _getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> signIn(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    debugPrint('🔐 [AuthProvider] Starting sign in for: $email');
    
    try {
      final response = await _apiService.post(
        AppConfig.authSignin,
        {
          'email': email,
          'password': password,
        },
      );

      debugPrint('✅ [AuthProvider] Sign in API response: ${response['success']}');

      _isLoading = false;

      if (response['success'] == true) {
        _user = User.fromJson(response['user']);
        final token = response['accessToken'];
        final refreshToken = response['refreshToken'];
        
        debugPrint('✅ [AuthProvider] Sign in successful for user: ${_user?.email}');
        debugPrint('🔑 [AuthProvider] Token received: ${token != null ? "Yes" : "No"}');
        
        if (token != null) {
          if (refreshToken != null) {
            await _apiService.saveTokens(token, refreshToken);
            debugPrint('✅ [AuthProvider] Tokens saved');
          } else {
            await _apiService.saveToken(token);
            debugPrint('✅ [AuthProvider] Access token saved');
          }
        }
        
        // Initialize push notifications after successful sign in
        try {
          await PushNotificationService().initialize();
          debugPrint('✅ [AuthProvider] Push notifications initialized');
        } catch (e) {
          debugPrint('⚠️ [AuthProvider] Failed to initialize push notifications: $e');
        }
        
        notifyListeners();
        return true;
      } else {
        final apiError = response['error'] ?? 'Sign in failed';
        debugPrint('❌ [AuthProvider] Sign in failed: $apiError');
        _error = _getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AuthProvider] Sign in exception: $e');
      _error = _getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    debugPrint('🚪 [AuthProvider] Starting sign out');
    
    // Sign out and disconnect from Google Sign-In
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn();
      debugPrint('🔓 [AuthProvider] Signing out from Google...');
      // First sign out
      await googleSignIn.signOut();
      debugPrint('✅ [AuthProvider] Google sign out successful');
      
      // Then disconnect to fully clear the session
      await googleSignIn.disconnect();
      debugPrint('✅ [AuthProvider] Google disconnect successful');
    } catch (e) {
      debugPrint('⚠️ [AuthProvider] Google sign out error (non-critical): $e');
    }
    
    // Unregister push notification token
    try {
      debugPrint('📱 [AuthProvider] Unregistering push token...');
      await PushNotificationService().unregisterToken();
      debugPrint('✅ [AuthProvider] Push token unregistered');
    } catch (e) {
      debugPrint('⚠️ [AuthProvider] Push token unregister error (non-critical): $e');
    }
    
    _user = null;
    await _apiService.clearToken();
    debugPrint('✅ [AuthProvider] Sign out complete - tokens cleared');
    notifyListeners();
  }

  Future<void> loadUser() async {
    final token = await _apiService.getToken();
    if (token != null) {
      try {
        final response = await _apiService.get(AppConfig.profile, requiresAuth: true);
        if (response['success'] == true) {
          // Handle both 'user' and 'customer' field names for backward compatibility
          final userData = response['user'] ?? response['customer'];
          if (userData != null) {
            _user = User.fromJson(userData);
            notifyListeners();
            return;
          }
        }
        
        // If we get here, either success is false or user/customer is null
        // Check if it's a session expired error (token refresh might have failed)
        if (response['error']?.toString().contains('Session expired') == true) {
          // Token refresh failed, clear tokens and user
          await _apiService.clearToken();
          _user = null;
          notifyListeners();
        } else {
          // Other error, try to keep session but clear user
          _user = null;
          notifyListeners();
        }
      } catch (e) {
        // Network or other error - don't clear token, might be temporary
        debugPrint('Error loading user: $e');
        _user = null;
        notifyListeners();
      }
    } else {
      _user = null;
      notifyListeners();
    }
  }

  Future<bool> signInWithGoogle({String? tenantId, String? storeId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    debugPrint('🔵 [AuthProvider] Starting Google Sign-In');
    debugPrint('📋 [AuthProvider] Tenant ID: $tenantId, Store ID: $storeId');

    try {
      // First, ensure we're signed out and disconnected from any previous session
      final GoogleSignIn googleSignInCleanup = GoogleSignIn();
      try {
        debugPrint('🧹 [AuthProvider] Cleaning up previous Google session...');
        await googleSignInCleanup.signOut();
        await googleSignInCleanup.disconnect();
        debugPrint('✅ [AuthProvider] Previous session cleaned up');
      } catch (e) {
        // Ignore errors during cleanup
        debugPrint('⚠️ [AuthProvider] Cleanup warning (non-critical): $e');
      }

      // Initialize Google Sign-In with proper configuration
      // Get Web Client ID from Android strings.xml via method channel
      String? webClientId;
      try {
        webClientId = await _getWebClientId();
        if (webClientId != null && webClientId.isNotEmpty && webClientId != "YOUR_WEB_CLIENT_ID_HERE") {
          debugPrint('🔑 [AuthProvider] Web Client ID retrieved: ${webClientId.substring(0, webClientId.length > 30 ? 30 : webClientId.length)}...');
        } else {
          debugPrint('⚠️ [AuthProvider] Web Client ID is empty or placeholder');
          webClientId = null;
        }
      } catch (e) {
        debugPrint('⚠️ [AuthProvider] Could not retrieve Web Client ID: $e');
        webClientId = null;
      }
      
      // If we couldn't get it from method channel, use the hardcoded value as fallback
      if (webClientId == null || webClientId.isEmpty || webClientId == "YOUR_WEB_CLIENT_ID_HERE") {
        // Fallback to the actual Web Client ID (should match strings.xml)
        webClientId = "798964857312-a88e82joo62vcn8ls9ij9jmsehrehshh.apps.googleusercontent.com";
        debugPrint('🔑 [AuthProvider] Using fallback Web Client ID');
      }
      
      final GoogleSignIn googleSignIn = GoogleSignIn(
        scopes: ['email', 'profile'],
        serverClientId: webClientId, // Explicitly set Web Client ID for backend verification
      );
      
      debugPrint('🔵 [AuthProvider] Google Sign-In initialized with serverClientId: ${webClientId != null && webClientId.isNotEmpty ? webClientId.substring(0, webClientId.length > 30 ? 30 : webClientId.length) + "..." : "Not set"}');

      debugPrint('🔵 [AuthProvider] Requesting Google Sign-In...');
      // Sign in with Google
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        // User cancelled the sign-in
        debugPrint('ℹ️ [AuthProvider] User cancelled Google Sign-In');
        _isLoading = false;
        _error = null; // Don't show error for cancellation
        notifyListeners();
        return false;
      }

      debugPrint('✅ [AuthProvider] Google Sign-In successful');
      debugPrint('👤 [AuthProvider] User: ${googleUser.email} (${googleUser.displayName})');

      // Get authentication details
      debugPrint('🔑 [AuthProvider] Getting authentication tokens...');
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      if (googleAuth.idToken == null) {
        debugPrint('❌ [AuthProvider] Failed to get Google ID token');
        _isLoading = false;
        _error = 'Unable to verify your Google account. Please try again or use email sign-in.';
        notifyListeners();
        return false;
      }

      debugPrint('✅ [AuthProvider] Google ID token received');
      debugPrint('📤 [AuthProvider] Sending to backend...');

      // Send to backend
      final response = await _apiService.post(
        AppConfig.authGoogle,
        {
          'idToken': googleAuth.idToken,
          'accessToken': googleAuth.accessToken,
          'name': googleUser.displayName ?? '',
          'email': googleUser.email,
          'photoUrl': googleUser.photoUrl,
          if (tenantId != null) 'tenantId': tenantId,
          if (storeId != null) 'storeId': storeId,
        },
        requiresAuth: false,
        tenantId: tenantId,
        storeId: storeId,
      );

      debugPrint('✅ [AuthProvider] Backend response received: ${response['success']}');

      _isLoading = false;

      if (response['success'] == true) {
        _user = User.fromJson(response['user']);
        final token = response['accessToken'];
        final refreshToken = response['refreshToken'];
        
        debugPrint('✅ [AuthProvider] Google Sign-In complete for user: ${_user?.email}');
        debugPrint('🔑 [AuthProvider] Token received: ${token != null ? "Yes" : "No"}');
        
        if (token != null) {
          if (refreshToken != null) {
            await _apiService.saveTokens(token, refreshToken);
            debugPrint('✅ [AuthProvider] Tokens saved');
          } else {
            await _apiService.saveToken(token);
            debugPrint('✅ [AuthProvider] Access token saved');
          }
        }
        
        // Initialize push notifications after successful sign in
        try {
          await PushNotificationService().initialize();
          debugPrint('✅ [AuthProvider] Push notifications initialized');
        } catch (e) {
          debugPrint('⚠️ [AuthProvider] Failed to initialize push notifications: $e');
        }
        
        notifyListeners();
        return true;
      } else {
        final apiError = response['error'] ?? 'Google sign in failed';
        debugPrint('❌ [AuthProvider] Backend error: $apiError');
        _error = _getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AuthProvider] Google Sign-In exception: $e');
      debugPrint('📋 [AuthProvider] Exception type: ${e.runtimeType}');
      
      // Handle specific Google Sign-In errors
      String errorString = e.toString();
      String userMessage;
      
      if (errorString.contains('ApiException:10') || 
          errorString.contains('DEVELOPER_ERROR') ||
          errorString.contains('10:')) {
        debugPrint('❌ [AuthProvider] Google Sign-In configuration error detected');
        userMessage = 'Google Sign-In is not properly configured. Please contact support for assistance.';
      } else if (errorString.contains('sign_in_failed') || 
                 errorString.contains('sign_in_cancelled')) {
        debugPrint('❌ [AuthProvider] Google Sign-In cancelled or failed');
        userMessage = 'Google Sign-In was cancelled or failed. Please try again.';
      } else {
        // Use generic user-friendly error
        userMessage = _getUserFriendlyError(e);
      }
      
      _error = userMessage;
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateProfile({required String name, String? phone}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    debugPrint('✏️ [AuthProvider] Updating profile for: ${_user?.email}');
    
    try {
      final response = await _apiService.put(
        AppConfig.profile,
        {
          'name': name,
          if (phone != null) 'phone': phone,
        },
        requiresAuth: true,
      );

      debugPrint('✅ [AuthProvider] Profile update API response: ${response['success']}');

      _isLoading = false;

      if (response['success'] == true) {
        final userData = response['user'];
        if (userData != null) {
          _user = User.fromJson(userData);
          debugPrint('✅ [AuthProvider] Profile updated successfully');
          notifyListeners();
          return true;
        }
        debugPrint('❌ [AuthProvider] Profile update failed: No user data in response');
        _error = 'Failed to update profile. Please try again.';
        notifyListeners();
        return false;
      } else {
        final apiError = response['error'] ?? 'Failed to update profile';
        debugPrint('❌ [AuthProvider] Profile update failed: $apiError');
        _error = _getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AuthProvider] Profile update exception: $e');
      _error = _getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> changePassword({required String currentPassword, required String newPassword}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    debugPrint('🔒 [AuthProvider] Changing password for: ${_user?.email}');
    
    try {
      final response = await _apiService.post(
        '/mobile/auth/change-password',
        {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
        requiresAuth: true,
      );

      debugPrint('✅ [AuthProvider] Change password API response: ${response['success']}');

      _isLoading = false;

      if (response['success'] == true) {
        debugPrint('✅ [AuthProvider] Password changed successfully');
        notifyListeners();
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to change password';
        debugPrint('❌ [AuthProvider] Change password failed: $apiError');
        
        // Provide specific user-friendly messages for password errors
        String userMessage;
        if (apiError.toString().toLowerCase().contains('current password') ||
            apiError.toString().toLowerCase().contains('incorrect')) {
          userMessage = 'Current password is incorrect. Please try again.';
        } else if (apiError.toString().toLowerCase().contains('too short') ||
                   apiError.toString().toLowerCase().contains('minimum')) {
          userMessage = 'New password must be at least 6 characters long.';
        } else {
          userMessage = _getUserFriendlyError(apiError);
        }
        
        _error = userMessage;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AuthProvider] Change password exception: $e');
      _error = _getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }
}

