import 'package:flutter/foundation.dart';
import '../models/product_model.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../utils/error_handler.dart';
import 'auth_provider.dart';

class WishlistProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  AuthProvider? _authProvider;
  
  List<Product> _wishlistItems = [];
  Set<String> _wishlistProductIds = {};
  bool _isLoading = false;
  String? _error;

  WishlistProvider(AuthProvider? authProvider) : _authProvider = authProvider;
  
  void setAuthProvider(AuthProvider authProvider) {
    _authProvider = authProvider;
  }

  List<Product> get wishlistItems => _wishlistItems;
  Set<String> get wishlistProductIds => _wishlistProductIds;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get itemCount => _wishlistItems.length;

  bool isInWishlist(String productId) {
    return _wishlistProductIds.contains(productId);
  }

  Future<void> loadWishlist({String? tenantId, String? storeId}) async {
    if (_authProvider == null || !_authProvider!.isAuthenticated) {
      _wishlistItems = [];
      _wishlistProductIds = {};
      notifyListeners();
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _apiService.get(
        AppConfig.wishlist,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true && response['products'] != null) {
        _wishlistItems = (response['products'] as List<dynamic>)
            .map((p) => Product.fromJson(p))
            .toList();
        _wishlistProductIds = _wishlistItems.map((p) => p.id).toSet();
        _error = null;
      } else {
        final apiError = response['error'] ?? 'Failed to load wishlist';
        debugPrint('❌ [WishlistProvider] Load wishlist failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        _wishlistItems = [];
        _wishlistProductIds = {};
      }
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [WishlistProvider] Load wishlist exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      _wishlistItems = [];
      _wishlistProductIds = {};
      notifyListeners();
    }
  }

  Future<bool> addToWishlist(String productId, {String? tenantId, String? storeId}) async {
    if (_authProvider == null || !_authProvider!.isAuthenticated) {
      _error = 'Please login to add items to wishlist';
      notifyListeners();
      return false;
    }

    try {
      final response = await _apiService.post(
        AppConfig.wishlist,
        {'productId': productId},
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      if (response['success'] == true) {
        // Reload wishlist to get updated list
        await loadWishlist(tenantId: tenantId, storeId: storeId);
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to add to wishlist';
        debugPrint('❌ [WishlistProvider] Add to wishlist failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('❌ [WishlistProvider] Add to wishlist exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeFromWishlist(String productId, {String? tenantId, String? storeId}) async {
    if (_authProvider == null || !_authProvider!.isAuthenticated) {
      return false;
    }

    try {
      final response = await _apiService.delete(
        '${AppConfig.wishlist}/$productId',
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      if (response['success'] == true) {
        // Remove from local list immediately for better UX
        _wishlistItems.removeWhere((p) => p.id == productId);
        _wishlistProductIds.remove(productId);
        notifyListeners();
        
        // Reload to ensure sync
        await loadWishlist(tenantId: tenantId, storeId: storeId);
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to remove from wishlist';
        debugPrint('❌ [WishlistProvider] Remove from wishlist failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('❌ [WishlistProvider] Remove from wishlist exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleWishlist(String productId, {String? tenantId, String? storeId}) async {
    if (isInWishlist(productId)) {
      return await removeFromWishlist(productId, tenantId: tenantId, storeId: storeId);
    } else {
      return await addToWishlist(productId, tenantId: tenantId, storeId: storeId);
    }
  }

  Future<bool> checkInWishlist(String productId, {String? tenantId, String? storeId}) async {
    if (_authProvider == null || !_authProvider!.isAuthenticated) {
      return false;
    }

    try {
      final response = await _apiService.get(
        '${AppConfig.wishlist}/check/$productId',
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      if (response['success'] == true) {
        final inWishlist = response['inWishlist'] ?? false;
        if (inWishlist) {
          _wishlistProductIds.add(productId);
        } else {
          _wishlistProductIds.remove(productId);
        }
        notifyListeners();
        return inWishlist;
      }
      return false;
    } catch (e) {
      return false;
    }
  }
}

