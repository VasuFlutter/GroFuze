import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/order_provider.dart';
import '../../providers/store_provider.dart';
import '../../utils/currency_utils.dart';
import '../../utils/app_config.dart';
import '../../widgets/signed_image.dart';
import '../../models/order_model.dart';
import 'order_feedback_screen.dart';
import 'package:intl/intl.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;

  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Order? _order;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // Load the specific order
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadOrder();
    });
  }

  Future<void> _loadOrder() async {
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    if (storeProvider.selectedStore == null && storeProvider.tenants.isEmpty) {
      await storeProvider.initialize();
    }
    
    final orderProvider = Provider.of<OrderProvider>(context, listen: false);
    final tenantId = storeProvider.selectedTenant?.id;
    final storeId = storeProvider.selectedStore?.id;
    
    setState(() {
      _isLoading = true;
    });
    
    final order = await orderProvider.loadOrder(
      widget.orderId,
      tenantId: tenantId,
      storeId: storeId,
    );
    
    setState(() {
      _order = order;
      _isLoading = false;
    });
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'delivered':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      case 'on-the-way':
      case 'out_for_delivery':
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final storeProvider = Provider.of<StoreProvider>(context, listen: true);
    
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8F6F6),
        appBar: AppBar(
          title: Text(
            'Order Details',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.bold,
            ),
          ),
          elevation: 0,
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }
    
    if (_order == null) {
    return Scaffold(
        backgroundColor: const Color(0xFFF8F6F6),
      appBar: AppBar(
          title: Text(
            'Order Details',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.bold,
            ),
          ),
          elevation: 0,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              Text(
                'Order not found',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: Text(
                  'Go Back',
                  style: GoogleFonts.plusJakartaSans(),
                ),
              ),
            ],
          ),
        ),
      );
    }
    
    final order = _order!;
    
    // Debug: Print order details to help diagnose
    debugPrint('Order Details - ID: ${order.id}, Status: ${order.status}');
    debugPrint('Order Details - Delivery Address: ${order.deliveryAddress?.label}, Lat: ${order.deliveryAddress?.latitude}, Lon: ${order.deliveryAddress?.longitude}');
    debugPrint('Order Details - Driver: ${order.driver?.name}, Driver Lat: ${order.driver?.currentLatitude}, Driver Lon: ${order.driver?.currentLongitude}');
    
    final statusColor = _getStatusColor(order.status);
    final currencySymbol = CurrencyUtils.getCurrencySymbol(storeProvider.selectedStore?.settings);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F6),
      appBar: AppBar(
        title: Text(
          'Order #${order.orderNumber}',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Status Card
            Card(
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: statusColor.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Text(
                      order.statusDisplay,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                        fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Payment Method and Status
                    Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.payment,
                              size: 16,
                              color: Colors.grey[600],
                            ),
                            const SizedBox(width: 6),
                    Text(
                              order.paymentMethod == 'cash_on_delivery' 
                                ? 'Cash on Delivery' 
                                : order.paymentMethod == 'razorpay' 
                                  ? 'Razorpay' 
                                  : order.paymentMethod == 'stripe'
                                    ? 'Stripe'
                                    : 'Payment',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                    ),
                  ],
                ),
                        const SizedBox(height: 6),
                        // Payment Status Badge (especially important for COD)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: order.paymentStatus == 'paid' 
                              ? Colors.green.withOpacity(0.15)
                              : order.paymentStatus == 'pending'
                                ? Colors.orange.withOpacity(0.15)
                                : Colors.red.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: order.paymentStatus == 'paid'
                                ? Colors.green.withOpacity(0.3)
                                : order.paymentStatus == 'pending'
                                  ? Colors.orange.withOpacity(0.3)
                                  : Colors.red.withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (order.paymentStatus == 'paid')
                                const Icon(Icons.check_circle, size: 14, color: Colors.green),
                              if (order.paymentStatus == 'pending')
                                const Icon(Icons.pending, size: 14, color: Colors.orange),
                              if (order.paymentStatus == 'failed')
                                const Icon(Icons.error, size: 14, color: Colors.red),
                              const SizedBox(width: 4),
                    Text(
                                order.paymentStatus == 'paid' 
                                  ? 'Paid'
                                  : order.paymentStatus == 'pending'
                                    ? 'Pending'
                                    : order.paymentStatus == 'failed'
                                      ? 'Failed'
                                      : order.paymentStatus.toUpperCase(),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: order.paymentStatus == 'paid'
                                    ? Colors.green[700]
                                    : order.paymentStatus == 'pending'
                                      ? Colors.orange[700]
                                      : Colors.red[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Scheduled Delivery Information
            if (order.isScheduled == true && order.scheduledDeliveryTime != null) ...[
              const SizedBox(height: 24),
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.calendar_today,
                              color: Colors.blue,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Scheduled Delivery',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF333333),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  order.scheduledDeliveryTime != null
                                      ? DateFormat('EEEE, MMMM d, y • h:mm a').format(order.scheduledDeliveryTime!)
                                      : 'Not scheduled',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (order.scheduledStatus != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: order.scheduledStatus == 'vendor_confirmed'
                                ? Colors.green.withOpacity(0.15)
                                : order.scheduledStatus == 'vendor_rejected'
                                    ? Colors.red.withOpacity(0.15)
                                    : order.scheduledStatus == 'vendor_notified'
                                        ? Colors.orange.withOpacity(0.15)
                                        : Colors.grey.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: order.scheduledStatus == 'vendor_confirmed'
                                  ? Colors.green.withOpacity(0.3)
                                  : order.scheduledStatus == 'vendor_rejected'
                                      ? Colors.red.withOpacity(0.3)
                                      : order.scheduledStatus == 'vendor_notified'
                                          ? Colors.orange.withOpacity(0.3)
                                          : Colors.grey.withOpacity(0.3),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                order.scheduledStatus == 'vendor_confirmed'
                                    ? Icons.check_circle
                                    : order.scheduledStatus == 'vendor_rejected'
                                        ? Icons.cancel
                                        : Icons.access_time,
                                size: 14,
                                color: order.scheduledStatus == 'vendor_confirmed'
                                    ? Colors.green[700]
                                    : order.scheduledStatus == 'vendor_rejected'
                                        ? Colors.red[700]
                                        : Colors.orange[700],
                              ),
                              const SizedBox(width: 4),
                              Text(
                                order.scheduledStatus == 'vendor_notified'
                                    ? 'Waiting for vendor confirmation'
                                    : order.scheduledStatus == 'vendor_confirmed'
                                        ? 'Confirmed by vendor'
                                        : order.scheduledStatus == 'vendor_rejected'
                                            ? 'Rejected by vendor'
                                            : 'Pending',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: order.scheduledStatus == 'vendor_confirmed'
                                      ? Colors.green[700]
                                      : order.scheduledStatus == 'vendor_rejected'
                                          ? Colors.red[700]
                                          : Colors.orange[700],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            // Store/Restaurant Name
            if (order.storeName != null && order.storeName!.isNotEmpty) ...[
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.store,
                          color: Color(0xFFFF6B35),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ordered From',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              order.storeName!,
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: const Color(0xFF333333),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
            // Order Items
            Text(
              'Order Items',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF333333),
              ),
            ),
            const SizedBox(height: 12),
            // Single card with all items
            Card(
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  ...order.items.asMap().entries.map((entry) {
                    final index = entry.key;
                    final item = entry.value;
                    final isLast = index == order.items.length - 1;
                    
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              // Product image
                              Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: item.product?.image != null && item.product!.image!.isNotEmpty
                                    ? SignedImage(
                                        imageUrl: item.product!.image,
                                        width: 60,
                                        height: 60,
                                        fit: BoxFit.cover,
                                        placeholder: Container(
                                          color: Colors.grey.shade100,
                                          child: const Center(
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        ),
                                        errorWidget: Container(
                                          color: Colors.grey.shade100,
                                          child: Icon(
                                            Icons.restaurant,
                                            color: Colors.grey.shade400,
                                            size: 24,
                                          ),
                                        ),
                                      )
                                    : Icon(
                                        Icons.restaurant,
                                        color: Colors.grey.shade400,
                                        size: 24,
                                      ),
                              ),
                              const SizedBox(width: 12),
                              // Item details
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.productName,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                        color: const Color(0xFF333333),
                                      ),
                                    ),
                                    if (item.variantName.isNotEmpty && item.variantName != 'Default') ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        item.variantName,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 4),
                                    Text(
                                      'Qty: ${item.quantity}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              // Price
                              Text(
                                '${currencySymbol}${(item.price * item.quantity).toStringAsFixed(0)}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: const Color(0xFF333333),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Divider between items (not after last item)
                        if (!isLast)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade200,
                            indent: 16,
                            endIndent: 16,
                          ),
                      ],
                    );
                  }).toList(),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Delivery PIN (if available and order is not delivered/cancelled)
            if (order.deliveryOtp != null && 
                order.deliveryOtp!.isNotEmpty && 
                order.status != 'delivered' && 
                order.status != 'cancelled') ...[
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6B35).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.lock,
                              color: Color(0xFFFF6B35),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Delivery PIN',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Show this PIN to the driver when your order arrives',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
            const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35).withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFFF6B35).withOpacity(0.2),
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            order.deliveryOtp!,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 8,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
            // Map Section with Driver Location and Delivery Address
            // Show map if delivery address exists (even without coordinates, we'll show placeholder)
            if (order.deliveryAddress != null) ...[
              Text(
                'Location',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    // Map Preview
                    Container(
                      height: 256,
                      width: double.infinity,
                      child: Stack(
                        children: [
                          // Static Map
                          _buildMapView(order),
                          // Address Labels Overlay
                          Positioned(
                            top: 12,
                            left: 12,
                            right: 12,
                            child: Column(
                              children: [
                                // Driver Location Label
                                if (order.driver != null && 
                                    order.driver!.currentLatitude != null && 
                                    order.driver!.currentLongitude != null) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2196F3),
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.2),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.delivery_dining, color: Colors.white, size: 16),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            'Driver: ${order.driver!.name}',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                ),
              ),
              const SizedBox(height: 8),
                                ],
                                // Delivery Address Label
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade600,
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.2),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.location_on, color: Colors.white, size: 16),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          order.deliveryAddress!.label,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Delivery Address Details
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6B35).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.location_on,
                              color: Color(0xFFFF6B35),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.deliveryAddress!.label,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: const Color(0xFF333333),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  order.deliveryAddress!.fullAddress,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    color: Colors.grey[700],
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (order.deliveryAddress != null) ...[
              // Fallback: Show address without map if no coordinates
              Text(
                'Delivery Address',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.location_on,
                          color: Color(0xFFFF6B35),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        order.deliveryAddress!.label,
                              style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                                color: const Color(0xFF333333),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              order.deliveryAddress!.fullAddress,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                color: Colors.grey[700],
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            // Order Summary
            Row(
              children: [
                Text(
              'Order Summary',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                fontWeight: FontWeight.bold,
                    color: const Color(0xFF333333),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _showTaxDetailsDialog(context, order, currencySymbol),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.info_outline,
                      size: 18,
                      color: Color(0xFFFF6B35),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    // Subtotal with larger font size
                    _buildSubtotalRow(
                      'Subtotal',
                      '${currencySymbol}${order.subtotal.toStringAsFixed(2)}',
                    ),
                    // Delivery Fee - show based on who pays
                    if (order.deliveryFee > 0) ...[
                      const SizedBox(height: 12),
                      _buildDeliveryFeeRow(order, currencySymbol),
                    ],
                    // Show fees from flexible fee system (if available) - smaller font size
                    if (order.fees != null && order.fees!.isNotEmpty) ...[
                      // Display all fees from the fees array (including zero amounts for completeness)
                      ...order.fees!.map((fee) {
                        // Build fee label with percentage if available
                        String feeLabel = fee.name;
                        if (fee.feeType == 'percentage' && fee.rate != null) {
                          feeLabel = '${fee.name} (${fee.rate!.toStringAsFixed(2)}%)';
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: _buildFeeRow(
                            feeLabel,
                            '${currencySymbol}${fee.amount.toStringAsFixed(2)}',
                          ),
                        );
                      }),
                    ] else if (order.tax > 0 || (order.isIndia == true && (order.cgstRate != null && order.cgstRate! > 0 || order.sgstRate != null && order.sgstRate! > 0))) ...[
                      // Fallback: Show legacy tax structure (backward compatibility) - smaller font size
                      if (order.isIndia == true && (order.cgst != null || order.sgst != null || (order.cgstRate != null && order.cgstRate! > 0) || (order.sgstRate != null && order.sgstRate! > 0))) ...[
                        // India: Show CGST and SGST separately
                        if (order.cgstRate != null && order.cgstRate! > 0) ...[
                          const SizedBox(height: 12),
                          _buildFeeRow(
                            'CGST (${order.cgstRate!.toStringAsFixed(2)}%)',
                            '${currencySymbol}${(order.cgst ?? 0.0).toStringAsFixed(2)}',
                          ),
                        ],
                        if (order.sgstRate != null && order.sgstRate! > 0) ...[
                          const SizedBox(height: 12),
                          _buildFeeRow(
                            'SGST (${order.sgstRate!.toStringAsFixed(2)}%)',
                            '${currencySymbol}${(order.sgst ?? 0.0).toStringAsFixed(2)}',
                          ),
                        ],
                      ] else ...[
                        // Other countries: Show single tax
                        if (order.tax > 0) ...[
                          const SizedBox(height: 12),
                          _buildFeeRow(
                            'Tax',
                            '${currencySymbol}${order.tax.toStringAsFixed(2)}',
                          ),
                        ],
                      ],
                    ],
                    if (order.discount > 0) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Discount',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              color: Colors.grey[700],
                            ),
                          ),
                          Text(
                            '-${currencySymbol}${order.discount.toStringAsFixed(2)}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Divider(height: 1, color: Colors.grey.shade200),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF333333),
                          ),
                        ),
                        Text(
                          '${currencySymbol}${order.total.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFF6B35),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Feedback Section (only for delivered orders)
            if (order.status == 'delivered') ...[
              const SizedBox(height: 24),
              Card(
                elevation: 2,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6B35).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.star,
                              color: Color(0xFFFF6B35),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.hasFeedback == true ? 'Feedback Submitted' : 'Rate Your Order',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF333333),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  order.hasFeedback == true
                                      ? 'Thank you for your feedback!'
                                      : 'Share your experience and help us improve',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (order.hasFeedback != true) ...[
              const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final result = await Navigator.of(context).push<bool>(
                                MaterialPageRoute(
                                  builder: (context) => OrderFeedbackScreen(order: order),
                                ),
                              );
                              if (result == true && mounted) {
                                // Reload orders to update hasFeedback status
                                final orderProvider = Provider.of<OrderProvider>(context, listen: false);
                                final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                                final tenantId = storeProvider.selectedTenant?.id;
                                final storeId = storeProvider.selectedStore?.id;
                                await orderProvider.loadOrders(tenantId: tenantId, storeId: storeId);
                                // Refresh the screen
                                setState(() {});
                              }
                            },
                            icon: const Icon(Icons.star_outline),
                            label: Text(
                              'Give Feedback',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF6B35),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            // Cancel order button (only for pending orders, not confirmed)
            if (order.status == 'pending') ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        title: Text(
                          'Cancel Order',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        content: Text(
                          'Are you sure you want to cancel this order?',
                          style: GoogleFonts.plusJakartaSans(),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: Text(
                              'No',
                              style: GoogleFonts.plusJakartaSans(),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red,
                            ),
                            child: Text(
                              'Yes',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );

                    if (confirmed == true && context.mounted) {
                      final orderProvider = Provider.of<OrderProvider>(context, listen: false);
                      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                      final tenantId = storeProvider.selectedTenant?.id;
                      final storeId = storeProvider.selectedStore?.id;
                      final success = await orderProvider.cancelOrder(
                        order.id,
                        tenantId: tenantId,
                        storeId: storeId,
                      );
                      if (context.mounted) {
                        if (success) {
                          Navigator.pop(context);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                orderProvider.error ?? 'Failed to cancel order',
                                style: GoogleFonts.plusJakartaSans(),
                              ),
                              backgroundColor: Colors.red,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          );
                        }
                      }
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    side: const BorderSide(color: Colors.red, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Cancel Order',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, TextStyle style) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: style.copyWith(
            fontSize: 15,
            color: Colors.grey[700],
          ),
        ),
        Text(
          value,
          style: style.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF333333),
          ),
        ),
      ],
    );
  }

  Widget _buildDeliveryFeeRow(Order order, String currencySymbol) {
    final paymentModel = order.deliveryFeePaymentModel ?? 'customer';
    final isPaidByStoreOrPlatform = paymentModel == 'store' || paymentModel == 'platform';
    
    if (isPaidByStoreOrPlatform) {
      // Show strikethrough original fee and display 0 in green
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Delivery Fee',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 15,
              color: Colors.grey[700],
            ),
          ),
          Row(
            children: [
              // Strikethrough original fee
              Text(
                '${currencySymbol}${order.deliveryFee.toStringAsFixed(2)}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[500],
                  decoration: TextDecoration.lineThrough,
                ),
              ),
              const SizedBox(width: 8),
              // Show 0 in green
              Text(
                '${currencySymbol}0.00',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.green,
                ),
              ),
            ],
          ),
        ],
      );
    } else {
      // Customer pays - show normally
      return _buildSummaryRow(
        'Delivery Fee',
        '${currencySymbol}${order.deliveryFee.toStringAsFixed(2)}',
        GoogleFonts.plusJakartaSans(),
      );
    }
  }

  // Subtotal row with larger font size
  Widget _buildSubtotalRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF333333),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF333333),
          ),
        ),
      ],
    );
  }

  // Fee row with smaller font size
  Widget _buildFeeRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            color: Colors.grey[600],
          ),
        ),
        Text(
          value,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.grey[700],
          ),
        ),
      ],
    );
  }

  void _showTaxDetailsDialog(BuildContext context, Order order, String currencySymbol) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Tax & Fee Details',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF333333),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                  color: Colors.grey[600],
                ),
              ],
            ),
            const SizedBox(height: 20),
            // Details
            if (order.fees != null && order.fees!.isNotEmpty) ...[
              // Show fees from flexible fee system (including all fees, not just > 0)
              ...order.fees!.map((fee) {
                // Build fee label with percentage if available
                String feeLabel = fee.name;
                if (fee.feeType == 'percentage' && fee.rate != null) {
                  feeLabel = '${fee.name} (${fee.rate!.toStringAsFixed(2)}%)';
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              feeLabel,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF333333),
                              ),
                            ),
                            if (fee.type != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                fee.type!.toUpperCase(),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Text(
                        '${currencySymbol}${fee.amount.toStringAsFixed(2)}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              if (order.totalFees != null && order.totalFees! > 0) ...[
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Fees',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF333333),
                      ),
                    ),
                    Text(
                      '${currencySymbol}${order.totalFees!.toStringAsFixed(2)}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFF6B35),
                      ),
                    ),
                  ],
                ),
              ],
            ] else ...[
              // Fallback: Show legacy tax structure
              if (order.isIndia == true && (order.cgst != null || order.sgst != null)) ...[
                if (order.cgst != null && order.cgst! > 0) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CGST (Central GST)',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF333333),
                              ),
                            ),
                            if (order.cgstRate != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Rate: ${order.cgstRate!.toStringAsFixed(2)}%',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          '${currencySymbol}${order.cgst!.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFF6B35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (order.sgst != null && order.sgst! > 0) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SGST (State GST)',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF333333),
                              ),
                            ),
                            if (order.sgstRate != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Rate: ${order.sgstRate!.toStringAsFixed(2)}%',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          '${currencySymbol}${order.sgst!.toStringAsFixed(2)}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFF6B35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if ((order.cgst ?? 0) + (order.sgst ?? 0) > 0) ...[
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Tax (CGST + SGST)',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF333333),
                        ),
                      ),
                      Text(
                        '${currencySymbol}${((order.cgst ?? 0) + (order.sgst ?? 0)).toStringAsFixed(2)}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                    ],
                  ),
                ],
              ] else if (order.tax > 0) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Tax',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF333333),
                        ),
                      ),
                      Text(
                        '${currencySymbol}${order.tax.toStringAsFixed(2)}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'No taxes or fees applied',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 20),
            // Close button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Close',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom),
          ],
        ),
      ),
    );
  }

  Widget _buildMapView(Order order) {
    final deliveryLat = order.deliveryAddress?.latitude;
    final deliveryLon = order.deliveryAddress?.longitude;
    final driverLat = order.driver?.currentLatitude;
    final driverLon = order.driver?.currentLongitude;

    // Debug: Print coordinates to help diagnose
    debugPrint('Map View - Delivery: ($deliveryLat, $deliveryLon), Driver: ($driverLat, $driverLon)');

    // If no delivery coordinates, show placeholder
    if (deliveryLat == null || deliveryLon == null) {
      debugPrint('Map View - No delivery coordinates, showing placeholder');
      return _buildMapPlaceholder();
    }

    // Determine center and zoom based on available locations
    double centerLat = deliveryLat;
    double centerLon = deliveryLon;
    int zoom = 18;

    // If both driver and delivery locations are available, calculate center and adjust zoom
    if (driverLat != null && driverLon != null) {
      centerLat = (deliveryLat + driverLat) / 2;
      centerLon = (deliveryLon + driverLon) / 2;
      
      // Calculate distance to determine zoom level
      final distance = _calculateDistance(
        driverLat,
        driverLon,
        deliveryLat,
        deliveryLon,
      );
      
      // Adjust zoom based on distance (closer = higher zoom, but ensure markers are visible)
      if (distance < 100) {
        zoom = 19; // Very close, use high zoom
      } else if (distance < 500) {
        zoom = 18; // Close, use medium-high zoom
      } else if (distance < 2000) {
        zoom = 17; // Medium distance
      } else {
        zoom = 16; // Far, use lower zoom to show both
      }
    }

    // Build markers
    String markers = '';
    if (driverLat != null && driverLon != null) {
      // Blue marker for driver location with "D" label (Driver)
      markers = '&markers=color:0x2196F3|label:D|$driverLat,$driverLon';
    }
    // Red marker for delivery address with "A" label (Address)
    markers += '&markers=color:red|label:A|$deliveryLat,$deliveryLon';

    final mapUrl = 'https://maps.googleapis.com/maps/api/staticmap?'
        'center=$centerLat,$centerLon'
        '&zoom=$zoom'
        '&size=600x256'
        '&maptype=roadmap'
        '$markers'
        '&key=${AppConfig.MAP_API_KEY}';

    return CachedNetworkImage(
      imageUrl: mapUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      placeholder: (context, url) => Container(
        color: Colors.grey.shade200,
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(const Color(0xFFFF6B35)),
          ),
        ),
      ),
      errorWidget: (context, url, error) => _buildMapPlaceholder(),
    );
  }

  // Calculate distance between two coordinates in meters (Haversine formula)
  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371000; // Earth radius in meters
    final double dLat = (lat2 - lat1) * (math.pi / 180);
    final double dLon = (lon2 - lon1) * (math.pi / 180);
    
    final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * (math.pi / 180)) * math.cos(lat2 * (math.pi / 180)) *
        math.sin(dLon / 2) * math.sin(dLon / 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    
    return earthRadius * c;
  }

  Widget _buildMapPlaceholder() {
    return Container(
      color: Colors.grey.shade200,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.map, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 8),
            Text(
              'Map unavailable',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}




