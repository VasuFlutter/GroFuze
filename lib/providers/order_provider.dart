import 'package:flutter/foundation.dart';
import '../models/order_model.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../utils/error_handler.dart';

class OrderProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<Order> _orders = [];
  Order? _selectedOrder;
  bool _isLoading = false;
  String? _error;
  
  // Pagination state
  int _currentPage = 1;
  int _totalPages = 1;
  int _totalOrders = 0;
  bool _hasMore = true;

  List<Order> get orders => _orders;
  Order? get selectedOrder => _selectedOrder;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int get currentPage => _currentPage;
  int get totalPages => _totalPages;
  int get totalOrders => _totalOrders;
  bool get hasMore => _hasMore;

  Future<void> loadOrders({
    String? status,
    String? tenantId,
    String? storeId,
    int page = 1,
    int limit = 20,
    bool loadMore = false,
  }) async {
    if (loadMore && !_hasMore) return;
    
    _isLoading = true;
    _error = null;
    if (!loadMore) {
      _orders = [];
      _currentPage = 1;
    }
    notifyListeners();

    try {
      String endpoint = AppConfig.orders;
      final queryParams = <String>[];
      
      if (status != null) {
        queryParams.add('status=$status');
      }
      queryParams.add('page=$page');
      queryParams.add('limit=$limit');
      
      if (queryParams.isNotEmpty) {
        endpoint += '?${queryParams.join('&')}';
      }

      final response = await _apiService.get(
        endpoint,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );
      _isLoading = false;

      if (response['success'] == true) {
        if (response['orders'] != null) {
          try {
            final newOrders = (response['orders'] as List<dynamic>)
                .map((o) => Order.fromJson(o))
                .toList();
            
            if (loadMore) {
              _orders.addAll(newOrders);
            } else {
              _orders = newOrders;
            }
            
            // Update pagination info
            if (response['pagination'] != null) {
              _currentPage = response['pagination']['page'] ?? page;
              _totalPages = response['pagination']['totalPages'] ?? 1;
              _totalOrders = response['pagination']['total'] ?? 0;
              _hasMore = _currentPage < _totalPages;
            }
            
            _error = null;
          } catch (e) {
            debugPrint('❌ [OrderProvider] Parse orders exception: $e');
            _error = ErrorHandler.getUserFriendlyError(e);
            if (!loadMore) {
              _orders = [];
            }
          }
        } else {
          // No orders field, might be empty
          if (!loadMore) {
            _orders = [];
          }
          _error = null;
        }
      } else {
        final apiError = response['error'] ?? 'Failed to load orders';
        debugPrint('❌ [OrderProvider] Load orders failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        if (!loadMore) {
          _orders = [];
        }
      }
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [OrderProvider] Load orders exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      if (!loadMore) {
        _orders = [];
      }
      notifyListeners();
    }
  }

  Future<void> loadMoreOrders({
    String? status,
    String? tenantId,
    String? storeId,
    int limit = 20,
  }) async {
    if (!_hasMore || _isLoading) return;
    await loadOrders(
      status: status,
      tenantId: tenantId,
      storeId: storeId,
      page: _currentPage + 1,
      limit: limit,
      loadMore: true,
    );
  }

  Future<Map<String, dynamic>> createOrder({
    required String deliveryAddressId,
    String paymentMethod = 'cash',
    String? paymentGateway,
    String? couponCode,
    String? specialInstructions,
    String? scheduledDeliveryTime,
    String? scheduledTimeSlotId,
    String? tenantId,
    String? storeId,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final data = {
        'deliveryAddressId': deliveryAddressId,
        'paymentMethod': paymentMethod,
        if (paymentGateway != null) 'paymentGateway': paymentGateway,
        if (couponCode != null) 'couponCode': couponCode,
        if (specialInstructions != null) 'specialInstructions': specialInstructions,
        if (scheduledDeliveryTime != null) 'scheduledDeliveryTime': scheduledDeliveryTime,
        if (scheduledTimeSlotId != null) 'scheduledTimeSlotId': scheduledTimeSlotId,
      };

      final response = await _apiService.post(
        AppConfig.orders,
        data,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true) {
        await loadOrders(tenantId: tenantId, storeId: storeId);
        return response;
      } else {
        final apiError = response['error'] ?? 'Failed to create order';
        debugPrint('❌ [OrderProvider] Create order failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return response;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [OrderProvider] Create order exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return {'success': false, 'error': ErrorHandler.getUserFriendlyError(e)};
    }
  }

  /// Verify payment with backend
  Future<Map<String, dynamic>> verifyPayment({
    required String paymentIntentId,
    required String razorpayPaymentId,
    required String razorpayOrderId,
    required String razorpaySignature,
    String? tenantId,
    String? storeId,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _apiService.post(
        AppConfig.paymentVerify,
        {
          'paymentIntentId': paymentIntentId,
          'gateway': 'razorpay',
          'razorpayPaymentId': razorpayPaymentId,
          'razorpayOrderId': razorpayOrderId,
          'razorpaySignature': razorpaySignature,
        },
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true) {
        await loadOrders(tenantId: tenantId, storeId: storeId);
      }

      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [OrderProvider] Verify payment exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return {'success': false, 'error': ErrorHandler.getUserFriendlyError(e)};
    }
  }

  Future<Order?> loadOrder(String orderId, {String? tenantId, String? storeId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _apiService.get(
        '${AppConfig.orders}/$orderId',
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true && response['order'] != null) {
        try {
          final order = Order.fromJson(response['order']);
          _selectedOrder = order;
          
          // Update or add to orders list if not already present
          final index = _orders.indexWhere((o) => o.id == orderId);
          if (index >= 0) {
            _orders[index] = order;
          } else {
            _orders.insert(0, order);
          }
          
          _error = null;
          notifyListeners();
          return order;
        } catch (e) {
          debugPrint('❌ [OrderProvider] Parse order exception: $e');
          _error = ErrorHandler.getUserFriendlyError(e);
          notifyListeners();
          return null;
        }
      } else {
        final apiError = response['error'] ?? 'Order not found';
        debugPrint('❌ [OrderProvider] Load order failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return null;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [OrderProvider] Load order exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return null;
    }
  }

  Future<bool> cancelOrder(String orderId, {String? tenantId, String? storeId}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _apiService.post(
        '${AppConfig.orders}/$orderId/cancel',
        {},
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true) {
        await loadOrders(tenantId: tenantId, storeId: storeId);
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to cancel order';
        debugPrint('❌ [OrderProvider] Cancel order failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [OrderProvider] Cancel order exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }
}
