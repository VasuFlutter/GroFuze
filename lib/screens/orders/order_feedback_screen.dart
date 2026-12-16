import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/order_model.dart';
import '../../services/api_service.dart';
import '../../utils/app_config.dart';

class OrderFeedbackScreen extends StatefulWidget {
  final Order order;

  const OrderFeedbackScreen({super.key, required this.order});

  @override
  State<OrderFeedbackScreen> createState() => _OrderFeedbackScreenState();
}

class _OrderFeedbackScreenState extends State<OrderFeedbackScreen> {
  final ApiService _apiService = ApiService();
  final Map<String, int> _productRatings = {}; // productId -> rating (1-5)
  final Map<String, TextEditingController> _productCommentControllers = {};
  
  // Order feedback ratings (delivery, packaging, overall, customer_service)
  final Map<String, int> _orderFeedbackRatings = {};
  final Map<String, TextEditingController> _orderFeedbackCommentControllers = {};
  
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Initialize product ratings to 5 (default) and comment controllers
    for (final item in widget.order.items) {
      _productRatings[item.productId] = 5;
      _productCommentControllers[item.productId] = TextEditingController();
    }
    
    // Initialize order feedback ratings
    _orderFeedbackRatings['delivery'] = 5;
    _orderFeedbackRatings['packaging'] = 5;
    _orderFeedbackRatings['overall'] = 5;
    _orderFeedbackRatings['customer_service'] = 5;
    
    _orderFeedbackCommentControllers['delivery'] = TextEditingController();
    _orderFeedbackCommentControllers['packaging'] = TextEditingController();
    _orderFeedbackCommentControllers['overall'] = TextEditingController();
    _orderFeedbackCommentControllers['customer_service'] = TextEditingController();
  }

  @override
  void dispose() {
    for (final controller in _productCommentControllers.values) {
      controller.dispose();
    }
    for (final controller in _orderFeedbackCommentControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submitFeedback() async {
    // Validate product ratings
    if (_productRatings.length != widget.order.items.length) {
      setState(() {
        _error = 'Please rate all products';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      // Prepare product reviews
      final productReviews = widget.order.items.map((item) {
        return {
          'productId': item.productId,
          'rating': _productRatings[item.productId] ?? 5,
          'comment': _productCommentControllers[item.productId]?.text.trim() ?? '',
        };
      }).toList();

      // Prepare order feedback
      final orderFeedback = [
        {
          'feedbackType': 'delivery',
          'rating': _orderFeedbackRatings['delivery'] ?? 5,
          'comment': _orderFeedbackCommentControllers['delivery']?.text.trim() ?? '',
        },
        {
          'feedbackType': 'packaging',
          'rating': _orderFeedbackRatings['packaging'] ?? 5,
          'comment': _orderFeedbackCommentControllers['packaging']?.text.trim() ?? '',
        },
        {
          'feedbackType': 'overall',
          'rating': _orderFeedbackRatings['overall'] ?? 5,
          'comment': _orderFeedbackCommentControllers['overall']?.text.trim() ?? '',
        },
        {
          'feedbackType': 'customer_service',
          'rating': _orderFeedbackRatings['customer_service'] ?? 5,
          'comment': _orderFeedbackCommentControllers['customer_service']?.text.trim() ?? '',
        },
      ];

      final response = await _apiService.post(
        '${AppConfig.orderFeedback}/${widget.order.id}/feedback',
        {
          'productReviews': productReviews,
          'orderFeedback': orderFeedback,
        },
        requiresAuth: true,
      );

      if (mounted) {
        if (response['success'] == true) {
          // Show success message and pop back
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Thank you for your feedback!',
                style: GoogleFonts.plusJakartaSans(),
              ),
              backgroundColor: Colors.green,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          );
          Navigator.of(context).pop(true); // Return true to indicate success
        } else {
          setState(() {
            _error = response['error'] ?? 'Failed to submit feedback';
            _isSubmitting = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _isSubmitting = false;
        });
      }
    }
  }

  Widget _buildProductRating(String productId, String productName) {
    final currentRating = _productRatings[productId] ?? 5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          productName,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF333333),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: List.generate(5, (index) {
            final starRating = index + 1;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _productRatings[productId] = starRating;
                });
              },
              child: Icon(
                starRating <= currentRating ? Icons.star : Icons.star_border,
                color: starRating <= currentRating ? Colors.amber : Colors.grey.shade300,
                size: 32,
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _productCommentControllers[productId],
          decoration: InputDecoration(
            hintText: 'Add a comment (optional)',
            hintStyle: GoogleFonts.plusJakartaSans(),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFFF6B35), width: 2),
            ),
            filled: true,
            fillColor: Colors.grey.shade50,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          style: GoogleFonts.plusJakartaSans(),
          maxLines: 3,
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildOrderFeedbackSection(String feedbackType, String title, String description, IconData icon) {
    final currentRating = _orderFeedbackRatings[feedbackType] ?? 5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: const Color(0xFFFF6B35), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF333333),
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: List.generate(5, (index) {
            final starRating = index + 1;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _orderFeedbackRatings[feedbackType] = starRating;
                });
              },
              child: Icon(
                starRating <= currentRating ? Icons.star : Icons.star_border,
                color: starRating <= currentRating ? Colors.amber : Colors.grey.shade300,
                size: 32,
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _orderFeedbackCommentControllers[feedbackType],
          decoration: InputDecoration(
            hintText: 'Add a comment (optional)',
            hintStyle: GoogleFonts.plusJakartaSans(),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFFF6B35), width: 2),
            ),
            filled: true,
            fillColor: Colors.grey.shade50,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          style: GoogleFonts.plusJakartaSans(),
          maxLines: 3,
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F6),
      appBar: AppBar(
        title: Text(
          'Rate Your Order',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF333333),
      ),
      body: Column(
        children: [
          // Header Section
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.shade200,
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.star,
                    color: Color(0xFFFF6B35),
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Order #${widget.order.orderNumber}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF333333),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Help us improve by sharing your experience',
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
          ),
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.red.shade700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  // Product Reviews Section
                  Text(
                    'Product Reviews',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF333333),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...widget.order.items.map((item) {
                    return _buildProductRating(
                      item.productId,
                      item.productName,
                    );
                  }).toList(),
                  const Divider(height: 32),
                  // Order Feedback Section
                  Text(
                    'Order Experience',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF333333),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildOrderFeedbackSection(
                    'delivery',
                    'Delivery Experience',
                    'How was the delivery service?',
                    Icons.local_shipping,
                  ),
                  _buildOrderFeedbackSection(
                    'packaging',
                    'Packaging',
                    'How was the packaging quality?',
                    Icons.inventory_2,
                  ),
                  _buildOrderFeedbackSection(
                    'customer_service',
                    'Customer Service',
                    'How was the customer service?',
                    Icons.support_agent,
                  ),
                  _buildOrderFeedbackSection(
                    'overall',
                    'Overall Experience',
                    'How would you rate your overall experience?',
                    Icons.star_outline,
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          // Footer with Submit Button
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.shade200,
                  blurRadius: 4,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitFeedback,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(
                          'Submit Feedback',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

