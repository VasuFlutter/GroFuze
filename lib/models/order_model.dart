import 'product_model.dart';

class Order {
  final String id;
  final String orderNumber;
  final String customerId;
  final String? storeId;
  final String? storeName;
  final List<OrderItem> items;
  final double subtotal;
  final double deliveryFee;
  final String? deliveryFeePaymentModel; // 'customer', 'store', 'split', 'platform'
  final double? deliveryFeeCustomerAmount; // Amount customer pays (for split)
  final double? deliveryFeeStoreAmount; // Amount store pays (for split)
  final double discount;
  final double tax; // Total tax (for backward compatibility)
  final List<FeeItem>? fees; // Flexible fees array (taxes, platform fees, charges, etc.)
  final double? totalFees; // Sum of all fees
  final double? cgst; // CGST amount (only for India)
  final double? sgst; // SGST amount (only for India)
  final double? cgstRate; // CGST rate (only for India)
  final double? sgstRate; // SGST rate (only for India)
  final bool? isIndia; // Flag to indicate if India
  final double total;
  final DeliveryAddress? deliveryAddress;
  final String paymentMethod;
  final String? paymentGateway;
  final String paymentStatus;
  final String status;
  final String? specialInstructions;
  final String? notes;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? estimatedDeliveryTime;
  final bool? hasFeedback;
  final String? deliveryOtp; // 4-digit PIN for delivery verification
  final DriverInfo? driver; // Driver information if assigned
  // Scheduled delivery fields
  final bool? isScheduled;
  final DateTime? scheduledDeliveryTime;
  final String? scheduledTimeSlotId;
  final String? scheduledStatus; // 'pending', 'vendor_notified', 'vendor_confirmed', 'vendor_rejected', 'cancelled'

  Order({
    required this.id,
    required this.orderNumber,
    required this.customerId,
    this.storeId,
    this.storeName,
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    this.deliveryFeePaymentModel,
    this.deliveryFeeCustomerAmount,
    this.deliveryFeeStoreAmount,
    required this.discount,
    required this.tax,
    this.fees,
    this.totalFees,
    this.cgst,
    this.sgst,
    this.cgstRate,
    this.sgstRate,
    this.isIndia,
    required this.total,
    this.deliveryAddress,
    required this.paymentMethod,
    this.paymentGateway,
    required this.paymentStatus,
    required this.status,
    this.specialInstructions,
    this.notes,
    required this.createdAt,
    this.updatedAt,
      this.estimatedDeliveryTime,
      this.hasFeedback,
      this.deliveryOtp,
      this.driver,
      this.isScheduled,
      this.scheduledDeliveryTime,
      this.scheduledTimeSlotId,
      this.scheduledStatus,
    });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] ?? '',
      orderNumber: json['orderNumber'] ?? '',
      customerId: json['customerId'] ?? '',
      storeId: json['storeId'],
      storeName: json['storeName'],
      items: (json['items'] as List<dynamic>?)
          ?.map((item) => OrderItem.fromJson(item))
          .toList() ?? [],
      subtotal: (json['subtotal'] ?? 0).toDouble(),
      deliveryFee: (json['deliveryFee'] ?? 0).toDouble(),
      deliveryFeePaymentModel: json['deliveryFeePaymentModel'] ?? json['delivery_fee_payment_model'],
      deliveryFeeCustomerAmount: json['deliveryFeeCustomerAmount'] != null ? (json['deliveryFeeCustomerAmount'] as num).toDouble() : (json['delivery_fee_customer_amount'] != null ? (json['delivery_fee_customer_amount'] as num).toDouble() : null),
      deliveryFeeStoreAmount: json['deliveryFeeStoreAmount'] != null ? (json['deliveryFeeStoreAmount'] as num).toDouble() : (json['delivery_fee_store_amount'] != null ? (json['delivery_fee_store_amount'] as num).toDouble() : null),
      discount: (json['discount'] ?? 0).toDouble(),
      tax: (json['tax'] ?? 0).toDouble(),
      fees: json['fees'] != null && json['fees'] is List
          ? (json['fees'] as List).map((fee) => FeeItem.fromJson(fee)).toList()
          : null,
      totalFees: json['totalFees'] != null ? (json['totalFees'] as num).toDouble() : null,
      cgst: json['cgst'] != null ? (json['cgst'] as num).toDouble() : null,
      sgst: json['sgst'] != null ? (json['sgst'] as num).toDouble() : null,
      cgstRate: json['cgstRate'] != null ? (json['cgstRate'] as num).toDouble() : null,
      sgstRate: json['sgstRate'] != null ? (json['sgstRate'] as num).toDouble() : null,
      isIndia: json['isIndia'] as bool?,
      total: (json['total'] ?? 0).toDouble(),
      deliveryAddress: json['deliveryAddress'] != null 
          ? DeliveryAddress.fromJson(json['deliveryAddress']) 
          : null,
      paymentMethod: json['paymentMethod'] ?? 'cash',
      paymentGateway: json['paymentGateway'],
      paymentStatus: json['paymentStatus'] ?? 'pending',
      status: json['status'] ?? 'pending',
      specialInstructions: json['specialInstructions'],
      notes: json['notes'],
      createdAt: DateTime.parse(json['createdAt'] ?? DateTime.now().toIso8601String()).toLocal(),
      updatedAt: json['updatedAt'] != null 
          ? DateTime.parse(json['updatedAt']).toLocal() 
          : null,
      estimatedDeliveryTime: json['estimatedDeliveryTime'] != null
          ? DateTime.parse(json['estimatedDeliveryTime']).toLocal()
          : null,
      hasFeedback: json['hasFeedback'] as bool?,
      deliveryOtp: json['deliveryOtp'] ?? json['delivery_otp'],
      driver: json['driver'] != null ? DriverInfo.fromJson(json['driver']) : null,
      isScheduled: json['isScheduled'] ?? json['is_scheduled'] as bool?,
      scheduledDeliveryTime: json['scheduledDeliveryTime'] != null
          ? DateTime.parse(json['scheduledDeliveryTime']).toLocal()
          : (json['scheduled_delivery_time'] != null
              ? DateTime.parse(json['scheduled_delivery_time']).toLocal()
              : null),
      scheduledTimeSlotId: json['scheduledTimeSlotId'] ?? json['scheduled_time_slot_id'],
      scheduledStatus: json['scheduledStatus'] ?? json['scheduled_status'],
    );
  }

  String get statusDisplay {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'preparing':
        return 'Preparing';
      case 'on-the-way':
        return 'On the Way';
      case 'out_for_delivery':
        return 'Out for delivery';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }
}

class OrderItem {
  final String productId;
  final String productName;
  final String variantName;
  final double price;
  final int quantity;
  final Product? product; // Full product information

  OrderItem({
    required this.productId,
    required this.productName,
    required this.variantName,
    required this.price,
    required this.quantity,
    this.product,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    Product? product;
    if (json['product'] != null) {
      try {
        // Create a Product from the order item's product data
        // Handle missing fields gracefully
        final productJson = json['product'] as Map<String, dynamic>;
        product = Product(
          id: productJson['id'] ?? '',
          name: productJson['name'] ?? '',
          description: productJson['description'],
          image: productJson['image'],
          categoryId: productJson['categoryId'] ?? '',
          categoryName: productJson['categoryName'],
          subCategoryId: productJson['subCategoryId'],
          subCategoryName: productJson['subCategoryName'],
          active: productJson['active'] ?? true,
          variants: (productJson['variants'] as List<dynamic>?)
              ?.map((v) => ProductVariant.fromJson(v))
              .toList() ?? [],
          attributes: (productJson['attributes'] as List<dynamic>?)
              ?.map((a) => ProductAttribute.fromJson(a))
              .toList() ?? [],
          averageRating: productJson['averageRating']?.toDouble(),
          totalReviews: productJson['totalReviews'],
          createdAt: productJson['createdAt'] != null
              ? DateTime.parse(productJson['createdAt'])
              : DateTime.now(),
        );
      } catch (e) {
        // If parsing fails, product will remain null
        print('Error parsing product in order item: $e');
        product = null;
      }
    }
    
    return OrderItem(
      productId: json['productId'] ?? '',
      productName: json['productName'] ?? json['name'] ?? '',
      variantName: json['variantName'] ?? json['variant'] ?? 'Default',
      price: (json['price'] ?? 0).toDouble(),
      quantity: json['quantity'] ?? 1,
      product: product,
    );
  }
}

class DeliveryAddress {
  final String id;
  final String label;
  final String address;
  final String city;
  final String zipCode;
  final bool isDefault;
  final double? latitude;
  final double? longitude;

  DeliveryAddress({
    required this.id,
    required this.label,
    required this.address,
    required this.city,
    required this.zipCode,
    this.isDefault = false,
    this.latitude,
    this.longitude,
  });

  factory DeliveryAddress.fromJson(Map<String, dynamic> json) {
    return DeliveryAddress(
      id: json['id'] ?? '',
      label: json['label'] ?? '',
      address: json['address'] ?? '',
      city: json['city'] ?? '',
      zipCode: json['zipCode'] ?? '',
      isDefault: json['isDefault'] ?? false,
      latitude: json['latitude'] != null ? (json['latitude'] as num).toDouble() : null,
      longitude: json['longitude'] != null ? (json['longitude'] as num).toDouble() : null,
    );
  }

  String get fullAddress => '$address, $city - $zipCode';
}

class FeeItem {
  final String name;
  final double amount;
  final String? type; // 'tax', 'charge', 'fee', 'other'
  final String? feeType; // 'percentage' or 'fixed'
  final double? rate; // Percentage rate if feeType is 'percentage'
  final String? id;
  final int? order;

  FeeItem({
    required this.name,
    required this.amount,
    this.type,
    this.feeType,
    this.rate,
    this.id,
    this.order,
  });

  factory FeeItem.fromJson(Map<String, dynamic> json) {
    return FeeItem(
      name: json['name'] ?? 'Fee',
      amount: (json['amount'] ?? 0).toDouble(),
      type: json['type'],
      feeType: json['feeType'],
      rate: json['rate'] != null ? (json['rate'] as num).toDouble() : null,
      id: json['id'],
      order: json['order'],
    );
  }
}

class DriverInfo {
  final String id;
  final String name;
  final String? phone;
  final String? vehicleNumber;
  final String? vehicleType;
  final String? profileImageUrl;
  final String? assignmentStatus;
  final double? currentLatitude;
  final double? currentLongitude;
  final String? lastLocationUpdate;

  DriverInfo({
    required this.id,
    required this.name,
    this.phone,
    this.vehicleNumber,
    this.vehicleType,
    this.profileImageUrl,
    this.assignmentStatus,
    this.currentLatitude,
    this.currentLongitude,
    this.lastLocationUpdate,
  });

  factory DriverInfo.fromJson(Map<String, dynamic> json) {
    return DriverInfo(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      phone: json['phone'],
      vehicleNumber: json['vehicleNumber'] ?? json['vehicle_number'],
      vehicleType: json['vehicleType'] ?? json['vehicle_type'],
      profileImageUrl: json['profileImageUrl'] ?? json['profile_image_url'],
      assignmentStatus: json['assignmentStatus'] ?? json['assignment_status'],
      currentLatitude: json['currentLatitude'] != null ? (json['currentLatitude'] as num).toDouble() : (json['current_latitude'] != null ? (json['current_latitude'] as num).toDouble() : null),
      currentLongitude: json['currentLongitude'] != null ? (json['currentLongitude'] as num).toDouble() : (json['current_longitude'] != null ? (json['current_longitude'] as num).toDouble() : null),
      lastLocationUpdate: json['lastLocationUpdate'] ?? json['last_location_update'],
    );
  }
}

