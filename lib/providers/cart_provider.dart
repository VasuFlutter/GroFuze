import 'package:flutter/foundation.dart';
import '../models/cart_model.dart';
import '../models/order_model.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../utils/error_handler.dart';

class CartProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  Cart? _cart;
  Cart? _previousCart; // Track previous cart to detect threshold crossing
  bool _isLoading = false;
  String? _error;
  bool _shouldCelebrate = false; // Flag to trigger celebration animation
  String? _currentStoreId; // Track the store ID for the current cart

  Cart? get cart => _cart;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get itemCount => _cart?.itemCount ?? 0;
  String? get currentStoreId => _currentStoreId;
  double get subtotal => _cart?.subtotal ?? 0.0;
  double get deliveryFee => _cart?.deliveryFee ?? 0.0;
  double get deliveryFeeCustomerAmount => _cart?.deliveryFeeCustomerAmount ?? 0.0;
  double get deliveryFeeStoreAmount => _cart?.deliveryFeeStoreAmount ?? 0.0;
  double get deliveryFeePlatformAmount => _cart?.deliveryFeePlatformAmount ?? 0.0;
  double get tax => _cart?.tax ?? 0.0;
  double? get cgst => _cart?.cgst;
  double? get sgst => _cart?.sgst;
  double? get cgstRate => _cart?.cgstRate;
  double? get sgstRate => _cart?.sgstRate;
  double? get taxRate => _cart?.taxRate;
  bool get isIndia => _cart?.isIndia ?? false;
  double get total => _cart?.total ?? 0.0;
  List<FeeItem>? get fees => _cart?.fees;
  double? get totalFees => _cart?.totalFees;
  DeliveryFeeUpsell? get deliveryFeeUpsell => _cart?.deliveryFeeUpsell;
  double? get freeDeliveryThreshold => _cart?.freeDeliveryThreshold;
  Map<String, dynamic>? get storeSettings => _cart?.storeSettings;

  CartItem? getCartItem(String productId, String? variantName) {
    if (_cart == null) return null;
    try {
      return _cart!.items.firstWhere(
        (item) => item.productId == productId && 
                  (variantName == null || item.variantName == variantName),
      );
    } catch (e) {
      return null;
    }
  }

  Future<bool> updateCartItemQuantity(String productId, String? variantName, int quantity, {String? tenantId, String? storeId}) async {
    final cartItem = getCartItem(productId, variantName);
    if (cartItem == null) {
      // Item not in cart, add it
      return await addToCart(productId, variantName ?? '', quantity, tenantId: tenantId, storeId: storeId);
    }
    
    if (quantity <= 0) {
      // Remove item
      return await removeCartItem(cartItem.id, tenantId: tenantId, storeId: storeId);
    }
    
    // Update quantity
    return await updateCartItem(cartItem.id, quantity, tenantId: tenantId, storeId: storeId);
  }

  Future<void> loadCart({String? tenantId, String? storeId, bool showLoading = true}) async {
    if (showLoading) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    // If no store ID, clear cart (user is in marketplace mode)
    if (storeId == null) {
      _cart = Cart(
        customerId: '',
        items: [],
        subtotal: 0,
        deliveryFee: 0,
        deliveryFeePaymentModel: 'customer',
        deliveryFeeCustomerAmount: 0,
        deliveryFeeStoreAmount: 0,
        deliveryFeePlatformAmount: 0,
        tax: 0,
        total: 0,
        storeSettings: null,
      );
      _currentStoreId = null;
      if (showLoading) {
        _isLoading = false;
      }
      notifyListeners();
      return;
    }

    try {
      final response = await _apiService.get(
        AppConfig.cart,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );
      
      if (showLoading) {
        _isLoading = false;
      }

      Cart? newCart;
      if (response['success'] == true && response['cart'] != null) {
        newCart = Cart.fromJson(response['cart']);
        // Update current store ID when cart is loaded
        _currentStoreId = storeId;
      } else {
        newCart = Cart(
          customerId: '',
          items: [],
          subtotal: 0,
          deliveryFee: 0,
          deliveryFeePaymentModel: 'customer',
          deliveryFeeCustomerAmount: 0,
          deliveryFeeStoreAmount: 0,
          deliveryFeePlatformAmount: 0,
          tax: 0,
          total: 0,
          storeSettings: response['cart']?['storeSettings'] != null 
              ? Map<String, dynamic>.from(response['cart']['storeSettings']) 
              : null,
        );
        // If cart is empty, update store ID
        _currentStoreId = storeId;
      }
      
      // Check if we crossed a delivery fee threshold
      _checkDeliveryFeeThreshold(_cart, newCart);
      
      _previousCart = _cart;
      _cart = newCart;
      notifyListeners();
    } catch (e) {
      if (showLoading) {
        _isLoading = false;
      }
      debugPrint('❌ [CartProvider] Load cart exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
    }
  }
  
  // Check if cart value crossed a delivery fee threshold
  void _checkDeliveryFeeThreshold(Cart? oldCart, Cart? newCart) {
    if (oldCart == null || newCart == null || newCart.deliveryFeeUpsell == null) {
      _shouldCelebrate = false;
      return;
    }
    
    final oldSubtotal = oldCart.subtotal;
    final newSubtotal = newCart.subtotal;
    final threshold = newCart.deliveryFeeUpsell!.minOrderAmount;
    
    // Check if we crossed the threshold (was below, now at or above)
    if (oldSubtotal < threshold && newSubtotal >= threshold) {
      _shouldCelebrate = true;
    } else {
      _shouldCelebrate = false;
    }
  }
  
  // Get celebration flag and reset it
  bool getAndResetCelebration() {
    final shouldCelebrate = _shouldCelebrate;
    _shouldCelebrate = false;
    return shouldCelebrate;
  }

  // Check if adding to cart requires store switch
  bool requiresStoreSwitch(String? storeId) {
    if (_currentStoreId == null || storeId == null) return false;
    if (_cart == null || _cart!.items.isEmpty) return false;
    return _currentStoreId != storeId;
  }

  Future<bool> addToCart(String productId, String variantName, int quantity, {String? tenantId, String? storeId, bool clearCartFirst = false}) async {
    _isLoading = true;
    notifyListeners();

    try {
      // If clearing cart first (after store switch confirmation), clear it
      if (clearCartFirst && _currentStoreId != null && _currentStoreId != storeId) {
        final oldTenantId = tenantId; // Keep same tenant
        final oldStoreId = _currentStoreId;
        await clearCart(tenantId: oldTenantId, storeId: oldStoreId);
      }

      final response = await _apiService.post(
        AppConfig.cartItems,
        {
          'productId': productId,
          'variantName': variantName,
          'quantity': quantity,
        },
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true) {
        await loadCart(tenantId: tenantId, storeId: storeId);
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to add to cart';
        debugPrint('❌ [CartProvider] Add to cart failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [CartProvider] Add to cart exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateCartItem(String itemId, int quantity, {String? tenantId, String? storeId}) async {
    // Optimistically update the local cart state
    if (_cart != null) {
      final itemIndex = _cart!.items.indexWhere((item) => item.id == itemId);
      if (itemIndex != -1) {
        final updatedItems = List<CartItem>.from(_cart!.items);
        if (quantity <= 0) {
          updatedItems.removeAt(itemIndex);
        } else {
          final existingItem = updatedItems[itemIndex];
          updatedItems[itemIndex] = CartItem(
            id: existingItem.id,
            productId: existingItem.productId,
            productName: existingItem.productName,
            variantName: existingItem.variantName,
            price: existingItem.price,
            quantity: quantity,
            image: existingItem.image,
          );
        }
        // Create a temporary cart with updated items (totals will be recalculated by server)
        _cart = Cart(
          customerId: _cart!.customerId,
          items: updatedItems,
          subtotal: _cart!.subtotal, // Temporary, will be updated by server
          deliveryFee: _cart!.deliveryFee,
          deliveryFeePaymentModel: _cart!.deliveryFeePaymentModel,
          deliveryFeeCustomerAmount: _cart!.deliveryFeeCustomerAmount,
          deliveryFeeStoreAmount: _cart!.deliveryFeeStoreAmount,
          deliveryFeePlatformAmount: _cart!.deliveryFeePlatformAmount,
          tax: _cart!.tax,
          fees: _cart!.fees,
          totalFees: _cart!.totalFees,
          cgst: _cart!.cgst,
          sgst: _cart!.sgst,
          cgstRate: _cart!.cgstRate,
          sgstRate: _cart!.sgstRate,
          taxRate: _cart!.taxRate,
          freeDeliveryThreshold: _cart!.freeDeliveryThreshold,
          deliveryFeeUpsell: _cart!.deliveryFeeUpsell,
          total: _cart!.total, // Temporary, will be updated by server
          storeSettings: _cart!.storeSettings, // Preserve store settings
        );
        notifyListeners();
      }
    }

    try {
      final response = await _apiService.put(
        '${AppConfig.cartItems}/$itemId',
        {'quantity': quantity},
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      if (response['success'] == true) {
        // Reload cart from server to get accurate totals (without showing loading)
        await loadCart(tenantId: tenantId, storeId: storeId, showLoading: false);
        return true;
      } else {
        // Revert optimistic update on error
        await loadCart(tenantId: tenantId, storeId: storeId, showLoading: false);
        final apiError = response['error'] ?? 'Failed to update cart';
        debugPrint('❌ [CartProvider] Update cart item failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      // Revert optimistic update on error
      await loadCart(tenantId: tenantId, storeId: storeId, showLoading: false);
      debugPrint('❌ [CartProvider] Update cart item exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> removeCartItem(String itemId, {String? tenantId, String? storeId}) async {
    // Optimistically remove the item from local cart
    if (_cart != null) {
      final updatedItems = _cart!.items.where((item) => item.id != itemId).toList();
      _cart = Cart(
        customerId: _cart!.customerId,
        items: updatedItems,
        subtotal: _cart!.subtotal, // Temporary, will be updated by server
        deliveryFee: _cart!.deliveryFee,
        deliveryFeePaymentModel: _cart!.deliveryFeePaymentModel,
        deliveryFeeCustomerAmount: _cart!.deliveryFeeCustomerAmount,
        deliveryFeeStoreAmount: _cart!.deliveryFeeStoreAmount,
        deliveryFeePlatformAmount: _cart!.deliveryFeePlatformAmount,
        tax: _cart!.tax,
        fees: _cart!.fees,
        totalFees: _cart!.totalFees,
        cgst: _cart!.cgst,
        sgst: _cart!.sgst,
        cgstRate: _cart!.cgstRate,
        sgstRate: _cart!.sgstRate,
        taxRate: _cart!.taxRate,
        freeDeliveryThreshold: _cart!.freeDeliveryThreshold,
        deliveryFeeUpsell: _cart!.deliveryFeeUpsell,
        total: _cart!.total, // Temporary, will be updated by server
        storeSettings: _cart!.storeSettings, // Preserve store settings
      );
      notifyListeners();
    }

    try {
      final response = await _apiService.delete(
        '${AppConfig.cartItems}/$itemId',
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      if (response['success'] == true) {
        // Reload cart from server to get accurate totals (without showing loading)
        await loadCart(tenantId: tenantId, storeId: storeId, showLoading: false);
        return true;
      } else {
        // Revert optimistic update on error
        await loadCart(tenantId: tenantId, storeId: storeId, showLoading: false);
        final apiError = response['error'] ?? 'Failed to remove item';
        debugPrint('❌ [CartProvider] Remove cart item failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      // Revert optimistic update on error
      await loadCart(tenantId: tenantId, storeId: storeId, showLoading: false);
      debugPrint('❌ [CartProvider] Remove cart item exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> clearCart({String? tenantId, String? storeId}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _apiService.delete(
        AppConfig.cart,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true) {
        // Reset current store ID when cart is cleared
        _currentStoreId = null;
        await loadCart(tenantId: tenantId, storeId: storeId);
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to clear cart';
        debugPrint('❌ [CartProvider] Clear cart failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [CartProvider] Clear cart exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }
}

