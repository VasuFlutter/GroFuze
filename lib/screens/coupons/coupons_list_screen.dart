import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/coupon_provider.dart';
import '../../providers/cart_provider.dart';
import '../../widgets/shimmer_widget.dart';
import '../../models/coupon_model.dart';

class CouponsListScreen extends StatefulWidget {
  final double orderTotal;
  final Function(String code, double discount)? onCouponSelected;

  const CouponsListScreen({
    super.key,
    required this.orderTotal,
    this.onCouponSelected,
  });

  @override
  State<CouponsListScreen> createState() => _CouponsListScreenState();
}

class _CouponsListScreenState extends State<CouponsListScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final couponProvider = Provider.of<CouponProvider>(context, listen: false);
      couponProvider.loadAvailableCoupons(widget.orderTotal);
    });
  }

  @override
  Widget build(BuildContext context) {
    final couponProvider = Provider.of<CouponProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Available Coupons'),
      ),
      body: couponProvider.isLoading
          ? ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 5,
              itemBuilder: (context, index) => const ShimmerCard(height: 120),
            )
          : couponProvider.error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                      const SizedBox(height: 16),
                      Text(
                        couponProvider.error ?? 'Failed to load coupons',
                        style: TextStyle(fontSize: 16, color: Colors.red[300]),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => couponProvider.loadAvailableCoupons(widget.orderTotal),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF6B35),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
          : couponProvider.availableCoupons.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.local_offer_outlined, size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      const Text(
                        'No coupons available',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Check back later for exciting offers!',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => couponProvider.loadAvailableCoupons(widget.orderTotal),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: couponProvider.availableCoupons.length,
                    itemBuilder: (context, index) {
                      final coupon = couponProvider.availableCoupons[index];
                      return _CouponCard(
                        coupon: coupon,
                        orderTotal: widget.orderTotal,
                        onTap: () {
                          if (widget.onCouponSelected != null) {
                            // Calculate discount for this order total
                            double discount = 0;
                            if (coupon.type == 'percentage') {
                              discount = (widget.orderTotal * coupon.value) / 100;
                              if (coupon.maxDiscount != null && discount > coupon.maxDiscount!) {
                                discount = coupon.maxDiscount!;
                              }
                            } else {
                              discount = coupon.value;
                            }
                            widget.onCouponSelected!(coupon.code, discount);
                          }
                          Navigator.of(context).pop(coupon.code);
                        },
                      );
                    },
                  ),
                ),
    );
  }
}

class _CouponCard extends StatelessWidget {
  final Coupon coupon;
  final double orderTotal;
  final VoidCallback onTap;

  const _CouponCard({
    required this.coupon,
    required this.orderTotal,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Calculate discount for display
    double discount = 0;
    if (coupon.type == 'percentage') {
      discount = (orderTotal * coupon.value) / 100;
      if (coupon.maxDiscount != null && discount > coupon.maxDiscount!) {
        discount = coupon.maxDiscount!;
      }
    } else {
      discount = coupon.value;
    }

    final isApplicable = coupon.minOrderValue == null || orderTotal >= coupon.minOrderValue!;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: isApplicable ? onTap : null,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: isApplicable ? const Color(0xFFFF6B35) : Colors.grey[300]!,
              width: 2,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Coupon Icon
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: isApplicable
                        ? const Color(0xFFFF6B35).withOpacity(0.1)
                        : Colors.grey[200],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.local_offer,
                    color: isApplicable ? const Color(0xFFFF6B35) : Colors.grey[400],
                    size: 30,
                  ),
                ),
                const SizedBox(width: 16),
                // Coupon Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            coupon.code,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isApplicable ? const Color(0xFFFF6B35) : Colors.grey[600],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (coupon.type == 'percentage')
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.orange[100],
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${coupon.value.toStringAsFixed(0)}%',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange[900],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        coupon.description,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (coupon.minOrderValue != null && coupon.minOrderValue! > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Min. order: ₹${coupon.minOrderValue!.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                      if (coupon.expiresAt != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Expires: ${_formatDate(coupon.expiresAt!)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Discount Amount
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '₹${discount.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: isApplicable ? Colors.green[700] : Colors.grey[400],
                      ),
                    ),
                    Text(
                      'OFF',
                      style: TextStyle(
                        fontSize: 10,
                        color: isApplicable ? Colors.green[700] : Colors.grey[400],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (!isApplicable) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Not applicable',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.red[700],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return dateString;
    }
  }
}

