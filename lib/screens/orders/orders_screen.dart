import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/order_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/store_provider.dart';
import '../../models/order_model.dart';
import '../../utils/currency_utils.dart';
import '../../widgets/shimmer_widget.dart';
import '../../widgets/signed_image.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      if (authProvider.isAuthenticated) {
        final orderProvider = Provider.of<OrderProvider>(context, listen: false);
        final tenantId = storeProvider.selectedTenant?.id;
        final storeId = storeProvider.selectedStore?.id;
        orderProvider.loadOrders(tenantId: tenantId, storeId: storeId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final orderProvider = Provider.of<OrderProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final storeProvider = Provider.of<StoreProvider>(context);

    if (!authProvider.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Orders')),
        body: const Center(
          child: Text('Please sign in to view your orders'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F6),
      appBar: AppBar(
        title: const Text('My Orders'),
        elevation: 0,
      ),
      body: Container(
        color: const Color(0xFFF8F6F6),
        child: orderProvider.isLoading
          ? ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 5,
              itemBuilder: (context, index) => const ShimmerCard(height: 120),
            )
          : orderProvider.error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                      const SizedBox(height: 16),
                      Text(
                        orderProvider.error ?? 'Failed to load orders',
                        style: TextStyle(fontSize: 16, color: Colors.red[300]),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () {
                          final tenantId = storeProvider.selectedTenant?.id;
                          final storeId = storeProvider.selectedStore?.id;
                          orderProvider.loadOrders(tenantId: tenantId, storeId: storeId);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF6B35),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
          : orderProvider.orders.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      const Text(
                        'No orders yet',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          final tenantId = storeProvider.selectedTenant?.id;
                          final storeId = storeProvider.selectedStore?.id;
                          orderProvider.loadOrders(tenantId: tenantId, storeId: storeId);
                        },
                        child: const Text('Refresh'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () {
                    final tenantId = storeProvider.selectedTenant?.id;
                    final storeId = storeProvider.selectedStore?.id;
                    return orderProvider.loadOrders(tenantId: tenantId, storeId: storeId);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: orderProvider.orders.length + (orderProvider.hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == orderProvider.orders.length) {
                        // Load more button
                        return Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Center(
                            child: ElevatedButton(
                              onPressed: orderProvider.isLoading
                                  ? null
                                  : () {
                                      final tenantId = storeProvider.selectedTenant?.id;
                                      final storeId = storeProvider.selectedStore?.id;
                                      orderProvider.loadMoreOrders(
                                        tenantId: tenantId,
                                        storeId: storeId,
                                      );
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF6B35),
                                foregroundColor: Colors.white,
                              ),
                              child: orderProvider.isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : const Text('Load More'),
                            ),
                          ),
                        );
                      }
                      final order = orderProvider.orders[index];
                      return OrderCard(order: order, storeSettings: storeProvider.selectedStore?.settings);
                    },
                  ),
                ),
      ),
    );
  }
}

class OrderCard extends StatelessWidget {
  final Order order;
  final Map<String, dynamic>? storeSettings;

  const OrderCard({super.key, required this.order, this.storeSettings});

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
    final statusColor = _getStatusColor(order.status);
    final currencySymbol = CurrencyUtils.getCurrencySymbol(storeSettings);
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => OrderDetailScreen(orderId: order.id),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Product Image (from first item)
              if (order.items.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: order.items.first.product?.image != null && order.items.first.product!.image!.isNotEmpty
                      ? SignedImage(
                          imageUrl: order.items.first.product!.image,
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                          placeholder: Container(
                            width: 80,
                            height: 80,
                            color: Colors.grey.shade100,
                            child: const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            ),
                          ),
                          errorWidget: Container(
                            width: 80,
                            height: 80,
                            color: Colors.grey.shade100,
                            child: Icon(
                              Icons.restaurant,
                              color: Colors.grey.shade400,
                              size: 32,
                            ),
                          ),
                        )
                      : Container(
                          width: 80,
                          height: 80,
                          color: Colors.grey.shade100,
                          child: Icon(
                            Icons.restaurant,
                            color: Colors.grey.shade400,
                            size: 32,
                          ),
                        ),
                ),
                const SizedBox(width: 16),
              ],
              // Order Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row: Order Number and Status
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Order #${order.orderNumber}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 18,
                                  color: const Color(0xFF333333),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDateTime(order.createdAt),
                                style: GoogleFonts.plusJakartaSans(
                                  color: Colors.grey[600],
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                              color: statusColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Items List
                    ...order.items.take(2).map((item) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.productName,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                      color: const Color(0xFF333333),
                                    ),
                                  ),
                                  if (item.variantName.isNotEmpty && item.variantName != 'Default') ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      item.variantName,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            // Quantity and Price
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Qty: ${item.quantity}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${currencySymbol}${(item.price * item.quantity).toStringAsFixed(0)}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: const Color(0xFF333333),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    if (order.items.length > 2) ...[
                      const SizedBox(height: 4),
                      Text(
                        'and ${order.items.length - 2} more item${order.items.length - 2 > 1 ? 's' : ''}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          color: Colors.grey[600],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    // Divider
                    Divider(height: 1, color: Colors.grey.shade200),
                    const SizedBox(height: 12),
                    // Footer: Total and View Details
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${currencySymbol}${order.total.toStringAsFixed(0)}',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: const Color(0xFFFF6B35),
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => OrderDetailScreen(orderId: order.id),
                              ),
                            );
                          },
                          icon: const Icon(Icons.arrow_forward_ios, size: 16),
                          label: Text(
                            'View Details',
                            style: GoogleFonts.plusJakartaSans(),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFFF6B35),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    // Ensure the datetime is in local time
    final localDateTime = dateTime.isUtc ? dateTime.toLocal() : dateTime;
    final day = localDateTime.day.toString().padLeft(2, '0');
    final month = localDateTime.month.toString().padLeft(2, '0');
    final year = localDateTime.year;
    final hour = localDateTime.hour.toString().padLeft(2, '0');
    final minute = localDateTime.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }
}

