import 'package:razorpay_flutter/razorpay_flutter.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';

class RazorpayService {
  final ApiService _apiService = ApiService();
  Razorpay? _razorpay;

  /// Initialize Razorpay with key
  void initialize(String keyId) {
    _razorpay = Razorpay();
    _razorpay!.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay!.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay!.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  /// Open Razorpay checkout
  Future<void> openCheckout({
    required String keyId,
    required String orderId,
    required int amount,
    required String name,
    required String description,
    String? prefillEmail,
    String? prefillContact,
    Function(Map<String, dynamic>)? onSuccess,
    Function(String)? onError,
  }) async {
    if (_razorpay == null) {
      initialize(keyId);
    }

    final options = {
      'key': keyId,
      'amount': amount, // Amount in paisa
      'name': name,
      'description': description,
      'order_id': orderId,
      'prefill': {
        if (prefillEmail != null) 'email': prefillEmail,
        if (prefillContact != null) 'contact': prefillContact,
      },
      'external': {
        'wallets': ['paytm']
      }
    };

    try {
      _razorpay!.open(options);
      _onSuccessCallback = onSuccess;
      _onErrorCallback = onError;
    } catch (e) {
      onError?.call('Failed to open Razorpay: ${e.toString()}');
    }
  }

  Function(Map<String, dynamic>)? _onSuccessCallback;
  Function(String)? _onErrorCallback;

  void _handlePaymentSuccess(PaymentSuccessResponse response) {
    _onSuccessCallback?.call({
      'payment_id': response.paymentId,
      'order_id': response.orderId,
      'signature': response.signature,
    });
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    _onErrorCallback?.call(response.message ?? 'Payment failed');
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    // Handle external wallet selection
    _onErrorCallback?.call('External wallet selected: ${response.walletName}');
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

      return response;
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Dispose Razorpay instance
  void dispose() {
    _razorpay?.clear();
    _razorpay = null;
  }
}

