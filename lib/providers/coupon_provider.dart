import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../models/coupon_model.dart';
import '../utils/error_handler.dart';

class CouponValidation {
  final String code;
  final String type;
  final double value;
  final double discount;

  CouponValidation({
    required this.code,
    required this.type,
    required this.value,
    required this.discount,
  });

  factory CouponValidation.fromJson(Map<String, dynamic> json) {
    return CouponValidation(
      code: json['code'] ?? '',
      type: json['type'] ?? 'fixed',
      value: (json['value'] ?? 0).toDouble(),
      discount: (json['discount'] ?? 0).toDouble(),
    );
  }
}

class CouponProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<Coupon> _availableCoupons = [];
  CouponValidation? _appliedCoupon;
  bool _isLoading = false;
  String? _error;

  List<Coupon> get availableCoupons => _availableCoupons;
  CouponValidation? get appliedCoupon => _appliedCoupon;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Get available coupons (public endpoint)
  Future<void> loadAvailableCoupons(double orderTotal, {String? tenantId, String? storeId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _apiService.get(
        '/mobile/coupons?orderTotal=$orderTotal',
        requiresAuth: false,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true && response['coupons'] != null) {
        _availableCoupons = (response['coupons'] as List<dynamic>)
            .map((c) => Coupon.fromJson(c))
            .toList();
        _error = null;
      } else {
        final apiError = response['error'] ?? 'Failed to load coupons';
        debugPrint('❌ [CouponProvider] Load coupons failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        _availableCoupons = [];
      }
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [CouponProvider] Load coupons exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      _availableCoupons = [];
      notifyListeners();
    }
  }

  Future<CouponValidation?> validateCoupon(String code, double orderTotal, {String? tenantId, String? storeId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _apiService.post(
        '/mobile/coupons/validate',
        {
          'code': code.toUpperCase(),
          'orderTotal': orderTotal,
        },
        requiresAuth: false,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true && response['coupon'] != null) {
        _appliedCoupon = CouponValidation.fromJson(response['coupon']);
        _error = null;
        notifyListeners();
        return _appliedCoupon;
      } else {
        final apiError = response['error'] ?? 'Invalid coupon code';
        debugPrint('❌ [CouponProvider] Validate coupon failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        _appliedCoupon = null;
        notifyListeners();
        return null;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [CouponProvider] Validate coupon exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      _appliedCoupon = null;
      notifyListeners();
      return null;
    }
  }

  void clearCoupon() {
    _appliedCoupon = null;
    _error = null;
    notifyListeners();
  }
}

