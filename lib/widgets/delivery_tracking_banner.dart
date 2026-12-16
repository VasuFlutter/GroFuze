import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:async';
import '../models/order_model.dart';
import '../screens/orders/order_detail_screen.dart';

class DeliveryTrackingBanner extends StatefulWidget {
  final Order order;

  const DeliveryTrackingBanner({
    super.key,
    required this.order,
  });

  @override
  State<DeliveryTrackingBanner> createState() => _DeliveryTrackingBannerState();
}

class _DeliveryTrackingBannerState extends State<DeliveryTrackingBanner> {
  Timer? _timer;
  String _timeRemaining = '';

  @override
  void initState() {
    super.initState();
    _updateTimeRemaining();
    // Update every second
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _updateTimeRemaining();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateTimeRemaining() {
    if (widget.order.estimatedDeliveryTime == null) {
      setState(() {
        _timeRemaining = '';
      });
      return;
    }

    final now = DateTime.now();
    final estimatedTime = widget.order.estimatedDeliveryTime!;
    final difference = estimatedTime.difference(now);

    if (difference.isNegative) {
      setState(() {
        _timeRemaining = 'Delayed';
      });
    } else {
      final minutes = difference.inMinutes;
      final hours = difference.inHours;
      
      String timeText;
      if (hours > 0) {
        timeText = '${hours}h ${minutes % 60}m';
      } else {
        timeText = '${minutes}m';
      }

      setState(() {
        _timeRemaining = timeText;
      });
    }
  }

  String _getStatusText() {
    switch (widget.order.status) {
      case 'confirmed':
        return 'Order Confirmed';
      case 'preparing':
        return 'Preparing Your Order';
      case 'ready':
        return 'Order Ready';
      case 'on-the-way':
      case 'out_for_delivery':
        return 'On the Way';
      case 'picked_up':
        return 'Order Picked Up';
      default:
        return 'Order in Progress';
    }
  }

  Color _getStatusColor() {
    switch (widget.order.status) {
      case 'confirmed':
      case 'preparing':
        return const Color(0xFF2196F3); // Blue
      case 'ready':
      case 'on-the-way':
      case 'out_for_delivery':
      case 'picked_up':
        return const Color(0xFFFF6B35); // Orange
      default:
        return Colors.white; // White background for "in progress"
    }
  }

  Color _getTextColor() {
    // For white background (in progress), use blue text
    if (_getStatusColor() == Colors.white) {
      return const Color(0xFF2196F3); // Blue text
    }
    return Colors.white; // White text for colored backgrounds
  }

  Color _getIconBackgroundColor() {
    // For white background (in progress), use blue icon background
    if (_getStatusColor() == Colors.white) {
      return const Color(0xFF2196F3).withOpacity(0.1); // Light blue background
    }
    return Colors.white.withOpacity(0.2); // White with opacity for colored backgrounds
  }

  Color _getIconColor() {
    // For white background (in progress), use blue icon
    if (_getStatusColor() == Colors.white) {
      return const Color(0xFF2196F3); // Blue icon
    }
    return Colors.white; // White icon for colored backgrounds
  }

  Color _getTimeBadgeColor() {
    // If delayed, use light orange background
    if (_timeRemaining == 'Delayed') {
      return const Color(0xFFFF6B35).withOpacity(0.1); // Light orange background
    }
    // For white background (in progress), use blue time badge
    if (_getStatusColor() == Colors.white) {
      return const Color(0xFF2196F3).withOpacity(0.1); // Light blue background
    }
    return Colors.white.withOpacity(0.2); // White with opacity for colored backgrounds
  }

  Color _getTimeBadgeTextColor() {
    // If delayed, use orange color
    if (_timeRemaining == 'Delayed') {
      return const Color(0xFFFF6B35); // Orange for delayed
    }
    // For white background (in progress), use blue text
    if (_getStatusColor() == Colors.white) {
      return const Color(0xFF2196F3); // Blue text
    }
    return Colors.white; // White text for colored backgrounds
  }

  bool _shouldShowPin() {
    // Show PIN when driver is on the way and PIN exists
    final status = widget.order.status.toLowerCase();
    final isOnTheWay = status == 'on-the-way' || status == 'out_for_delivery' || status == 'picked_up';
    return isOnTheWay && widget.order.deliveryOtp != null && widget.order.deliveryOtp!.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor();
    final textColor = _getTextColor();
    final iconBgColor = _getIconBackgroundColor();
    final iconColor = _getIconColor();
    final timeBadgeColor = _getTimeBadgeColor();
    final timeBadgeTextColor = _getTimeBadgeTextColor();
    final hasDriver = widget.order.driver != null;
    final isWhiteBackground = statusColor == Colors.white;

    return Container(
      margin: const EdgeInsets.only(left: 16, right: 16, top: 8, bottom: 0),
      decoration: BoxDecoration(
        color: statusColor,
        borderRadius: BorderRadius.circular(12),
        border: isWhiteBackground ? Border.all(color: Colors.grey.shade300, width: 1) : null,
        boxShadow: [
          BoxShadow(
            color: isWhiteBackground 
                ? Colors.black.withOpacity(0.1)
                : statusColor.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => OrderDetailScreen(orderId: widget.order.id),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Status Icon
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    widget.order.status == 'on-the-way' || widget.order.status == 'out_for_delivery' || widget.order.status == 'picked_up'
                        ? Icons.delivery_dining
                        : Icons.restaurant,
                    color: iconColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                // Order Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              _getStatusText(),
                              style: GoogleFonts.plusJakartaSans(
                                color: textColor,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          // Show delivery PIN when driver is on the way - on the right side
                          if (_shouldShowPin()) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 14,
                                    color: const Color(0xFF2196F3), // Blue icon for PIN
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'PIN: ${widget.order.deliveryOtp ?? 'N/A'}',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: const Color(0xFF2196F3), // Blue text for PIN
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            'Order #${widget.order.orderNumber}',
                            style: GoogleFonts.plusJakartaSans(
                              color: isWhiteBackground 
                                  ? Colors.grey.shade700
                                  : Colors.white.withOpacity(0.9),
                              fontSize: 12,
                            ),
                          ),
                          if (_timeRemaining.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: timeBadgeColor,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.access_time,
                                    color: _timeRemaining == 'Delayed' 
                                        ? const Color(0xFFFF6B35) 
                                        : timeBadgeTextColor,
                                    size: 12,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _timeRemaining,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: timeBadgeTextColor,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (hasDriver) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.person,
                              color: isWhiteBackground 
                                  ? Colors.grey.shade600
                                  : Colors.white.withOpacity(0.9),
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              widget.order.driver!.name,
                              style: GoogleFonts.plusJakartaSans(
                                color: isWhiteBackground 
                                    ? Colors.grey.shade700
                                    : Colors.white.withOpacity(0.9),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (widget.order.driver!.vehicleNumber != null && widget.order.driver!.vehicleNumber!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Icon(
                                Icons.directions_car,
                                color: isWhiteBackground 
                                    ? Colors.grey.shade600
                                    : Colors.white.withOpacity(0.9),
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                widget.order.driver!.vehicleNumber!,
                                style: GoogleFonts.plusJakartaSans(
                                  color: isWhiteBackground 
                                      ? Colors.grey.shade700
                                      : Colors.white.withOpacity(0.9),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // Arrow Icon
                Icon(
                  Icons.arrow_forward_ios,
                  color: isWhiteBackground 
                      ? Colors.grey.shade600
                      : Colors.white.withOpacity(0.9),
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

