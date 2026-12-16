import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_config.dart';
import '../../widgets/shimmer_widget.dart';
import '../../widgets/signed_image.dart';
import '../../models/product_model.dart';
import '../../models/review_model.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _userReviews = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUserReviews();
  }

  Future<void> _loadUserReviews() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (!authProvider.isAuthenticated) {
        setState(() {
          _isLoading = false;
          _error = 'Please sign in to view your reviews';
        });
        return;
      }

      final productProvider = Provider.of<ProductProvider>(context, listen: false);
      await productProvider.loadProducts();

      final userId = authProvider.user!.id;
      final userReviews = <Map<String, dynamic>>[];

      // Fetch reviews for each product and filter by user
      for (final product in productProvider.products) {
        try {
          final response = await _apiService.get(
            '${AppConfig.productDetail}/${product.id}/reviews',
            requiresAuth: false,
          );

          if (response['success'] == true && response['reviews'] != null) {
            final reviews = (response['reviews'] as List<dynamic>)
                .map((r) => Review.fromJson(r))
                .where((r) => r.userId == userId)
                .toList();

            if (reviews.isNotEmpty) {
              userReviews.add({
                'product': product,
                'reviews': reviews,
              });
            }
          }
        } catch (e) {
          // Continue to next product if review fetch fails
        }
      }

      setState(() {
        _userReviews = userReviews;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Reviews'),
      ),
      body: _isLoading
          ? ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 3,
              itemBuilder: (context, index) => const ShimmerCard(height: 120),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        style: TextStyle(fontSize: 16, color: Colors.red[300]),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadUserReviews,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF6B35),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
          : _userReviews.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.star_outline, size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      const Text(
                        'No reviews yet',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Your product reviews will appear here',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadUserReviews,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _userReviews.length,
                    itemBuilder: (context, index) {
                      final item = _userReviews[index];
                      return _ProductReviewCard(
                        product: item['product'] as Product,
                        reviews: item['reviews'] as List<Review>,
                      );
                    },
                  ),
                ),
    );
  }
}

class _ProductReviewCard extends StatelessWidget {
  final Product product;
  final List<Review> reviews;

  const _ProductReviewCard({
    required this.product,
    required this.reviews,
  });

  @override
  Widget build(BuildContext context) {
    if (reviews.isEmpty) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: product.image != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SignedImage(
                  imageUrl: product.image!,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorWidget: const Icon(Icons.fastfood),
                ),
              )
            : const Icon(Icons.fastfood),
        title: Text(
          product.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Row(
          children: [
            const Icon(Icons.star, color: Colors.amber, size: 16),
            const SizedBox(width: 4),
            Text(
              product.averageRating?.toStringAsFixed(1) ?? '0.0',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 8),
            Text(
              '(${product.totalReviews ?? 0} reviews)',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ],
        ),
        children: [
          ...reviews.map((review) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ...List.generate(5, (index) {
                          return Icon(
                            index < review.rating ? Icons.star : Icons.star_border,
                            color: Colors.amber,
                            size: 16,
                          );
                        }),
                        const Spacer(),
                        Text(
                          review.createdAt != null
                              ? _formatDate(review.createdAt!)
                              : '',
                          style: TextStyle(color: Colors.grey[600], fontSize: 12),
                        ),
                      ],
                    ),
                    if (review.comment != null && review.comment!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        review.comment!,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                    const Divider(),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return '';
    }
  }
}

