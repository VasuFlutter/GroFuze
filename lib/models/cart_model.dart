import 'order_model.dart';

class Cart {
  final String customerId;
  final List<CartItem> items;
  final double subtotal;
  final double deliveryFee;
  final String deliveryFeePaymentModel;
  final double deliveryFeeCustomerAmount;
  final double deliveryFeeStoreAmount;
  final double deliveryFeePlatformAmount;
  final double tax;
  final List<FeeItem>? fees; // Flexible fees array
  final double? totalFees; // Sum of all fees
  final double? cgst;
  final double? sgst;
  final double? cgstRate;
  final double? sgstRate;
  final double? taxRate;
  final double? freeDeliveryThreshold; // Minimum order amount for free delivery
  final DeliveryFeeUpsell? deliveryFeeUpsell; // Upselling recommendation for delivery fee
  final double total;
  final bool converted;
  final String? orderId;
  final Map<String, dynamic>? storeSettings; // Store settings including payment methods

  Cart({
    required this.customerId,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    required this.deliveryFeePaymentModel,
    required this.deliveryFeeCustomerAmount,
    required this.deliveryFeeStoreAmount,
    required this.deliveryFeePlatformAmount,
    required this.tax,
    this.fees,
    this.totalFees,
    this.cgst,
    this.sgst,
    this.cgstRate,
    this.sgstRate,
    this.taxRate,
    this.freeDeliveryThreshold,
    this.deliveryFeeUpsell,
    required this.total,
    this.converted = false,
    this.orderId,
    this.storeSettings,
  });

  factory Cart.fromJson(Map<String, dynamic> json) {
    return Cart(
      customerId: json['customerId'] ?? '',
      items: (json['items'] as List<dynamic>?)
          ?.map((item) => CartItem.fromJson(item))
          .toList() ?? [],
      subtotal: (json['subtotal'] ?? 0).toDouble(),
      deliveryFee: (json['deliveryFee'] ?? 0).toDouble(),
      deliveryFeePaymentModel: json['deliveryFeePaymentModel'] ?? 'customer',
      deliveryFeeCustomerAmount: (json['deliveryFeeCustomerAmount'] ?? 0).toDouble(),
      deliveryFeeStoreAmount: (json['deliveryFeeStoreAmount'] ?? 0).toDouble(),
      deliveryFeePlatformAmount: (json['deliveryFeePlatformAmount'] ?? 0).toDouble(),
      tax: (json['tax'] ?? 0).toDouble(),
      fees: json['fees'] != null && json['fees'] is List
          ? (json['fees'] as List).map((fee) => FeeItem.fromJson(fee)).toList()
          : null,
      totalFees: json['totalFees'] != null ? (json['totalFees'] as num).toDouble() : null,
      cgst: json['cgst'] != null ? (json['cgst'] as num).toDouble() : null,
      sgst: json['sgst'] != null ? (json['sgst'] as num).toDouble() : null,
      cgstRate: json['cgstRate'] != null ? (json['cgstRate'] as num).toDouble() : null,
      sgstRate: json['sgstRate'] != null ? (json['sgstRate'] as num).toDouble() : null,
      taxRate: json['taxRate'] != null ? (json['taxRate'] as num).toDouble() : null,
      freeDeliveryThreshold: json['freeDeliveryThreshold'] != null ? (json['freeDeliveryThreshold'] as num).toDouble() : null,
      deliveryFeeUpsell: json['deliveryFeeUpsell'] != null ? DeliveryFeeUpsell.fromJson(json['deliveryFeeUpsell']) : null,
      total: (json['total'] ?? 0).toDouble(),
      converted: json['converted'] ?? false,
      orderId: json['orderId'],
      storeSettings: json['storeSettings'] != null ? Map<String, dynamic>.from(json['storeSettings']) : null,
    );
  }

  int get itemCount => items.fold(0, (sum, item) => sum + item.quantity);
  
  bool get isIndia => cgst != null && sgst != null;
}

class CartItem {
  final String id;
  final String productId;
  final String productName;
  final String variantName;
  final double price;
  final int quantity;
  final String? image;

  CartItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.variantName,
    required this.price,
    required this.quantity,
    this.image,
  });

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      id: json['id'] ?? '',
      productId: json['productId'] ?? '',
      productName: json['productName'] ?? '',
      variantName: json['variantName'] ?? '',
      price: (json['price'] ?? 0).toDouble(),
      quantity: json['quantity'] ?? 1,
      image: json['image'],
    );
  }

  double get subtotal => price * quantity;
}

class DeliveryFeeUpsell {
  final double minOrderAmount;
  final double deliveryFee;
  final double amountNeeded;
  final String message;

  DeliveryFeeUpsell({
    required this.minOrderAmount,
    required this.deliveryFee,
    required this.amountNeeded,
    required this.message,
  });

  factory DeliveryFeeUpsell.fromJson(Map<String, dynamic> json) {
    return DeliveryFeeUpsell(
      minOrderAmount: (json['minOrderAmount'] ?? 0).toDouble(),
      deliveryFee: (json['deliveryFee'] ?? 0).toDouble(),
      amountNeeded: (json['amountNeeded'] ?? 0).toDouble(),
      message: json['message'] ?? '',
    );
  }
}

