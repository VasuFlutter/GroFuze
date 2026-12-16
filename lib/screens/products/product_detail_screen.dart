import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../providers/store_provider.dart';
import '../../services/api_service.dart';
import '../../utils/app_config.dart';
import '../../widgets/shimmer_widget.dart';
import '../../widgets/signed_image.dart';
import '../../models/product_model.dart';
import '../../models/review_model.dart';

class ProductDetailScreen extends StatefulWidget {
  final String productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  String? _selectedVariant;
  int _quantity = 1;
  final ApiService _apiService = ApiService();
  List<Review> _reviews = [];
  bool _reviewsLoading = false;
  String? _reviewsError;
  bool _isAddingToCart = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<ProductProvider>(context, listen: false);
      provider.loadProductDetail(widget.productId);
      _loadReviews();
      
      // Check if product is in wishlist
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final wishlistProvider = Provider.of<WishlistProvider>(context, listen: false);
      final cartProvider = Provider.of<CartProvider>(context, listen: false);
      final tenantId = storeProvider.selectedTenant?.id;
      final storeId = storeProvider.selectedStore?.id;
      
      if (authProvider.isAuthenticated) {
        wishlistProvider.checkInWishlist(widget.productId, tenantId: tenantId, storeId: storeId);
        
        // Check if product is already in cart and set initial quantity
        final product = provider.selectedProduct;
        if (product != null && product.variants.isNotEmpty) {
          final variantName = product.variants.first.name;
          final cartItem = cartProvider.getCartItem(widget.productId, variantName);
          if (cartItem != null) {
            setState(() {
              _quantity = cartItem.quantity;
              _selectedVariant = cartItem.variantName;
            });
          }
        }
      }
    });
  }

  Future<void> _loadReviews() async {
    setState(() {
      _reviewsLoading = true;
      _reviewsError = null;
    });

    try {
      final response = await _apiService.get(
        '${AppConfig.productDetail}/${widget.productId}/reviews',
        requiresAuth: false,
      );

      if (response['success'] == true && response['reviews'] != null) {
        setState(() {
          _reviews = (response['reviews'] as List<dynamic>)
              .map((r) => Review.fromJson(r))
              .toList();
          _reviewsLoading = false;
        });
      } else {
        setState(() {
          _reviewsError = response['error'] ?? 'Failed to load reviews';
          _reviewsLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _reviewsError = e.toString();
        _reviewsLoading = false;
      });
    }
  }

  Future<void> _addToCart({bool increment = false}) async {
    if (_selectedVariant == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a variant')),
      );
      return;
    }

    if (_isAddingToCart) return; // Prevent multiple simultaneous calls

    setState(() {
      _isAddingToCart = true;
    });

    try {
      final cartProvider = Provider.of<CartProvider>(context, listen: false);
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      final tenantId = storeProvider.selectedTenant?.id;
      final storeId = storeProvider.selectedStore?.id;
      
      // Ensure cart is loaded before checking
      if (cartProvider.cart == null) {
        await cartProvider.loadCart(tenantId: tenantId, storeId: storeId);
      }
      
      // Check if store switch is needed
      if (cartProvider.requiresStoreSwitch(storeId)) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Switch Store?'),
            content: Text(
              'Your cart contains items from another store. Adding this item will clear your current cart and switch to ${storeProvider.selectedStore?.name ?? 'this store'}.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Switch Store'),
              ),
            ],
          ),
        );
        
        if (confirmed != true) {
          if (mounted) {
            setState(() {
              _isAddingToCart = false;
            });
          }
          return;
        }
      }
      
      // Check if item is already in cart
      final cartItem = cartProvider.getCartItem(widget.productId, _selectedVariant);
      
      // Determine the quantity to use
      int quantityToAdd;
      if (increment) {
        // If incrementing, add 1 to current cart quantity (or use 1 if not in cart)
        quantityToAdd = (cartItem?.quantity ?? 0) + 1;
      } else {
        // Otherwise use the local _quantity state
        quantityToAdd = _quantity;
      }
      
      // If store switch is needed, use addToCart with clearCartFirst
      bool success;
      if (cartProvider.requiresStoreSwitch(storeId)) {
        success = await cartProvider.addToCart(
          widget.productId,
          _selectedVariant!,
          quantityToAdd,
          tenantId: tenantId,
          storeId: storeId,
          clearCartFirst: true,
        );
      } else {
        // Always use updateCartItemQuantity - it handles both add and update cases
        success = await cartProvider.updateCartItemQuantity(
          widget.productId,
          _selectedVariant,
          quantityToAdd,
          tenantId: tenantId,
          storeId: storeId,
        );
      }

      if (mounted) {
        if (success) {
          // Reload cart to get updated quantity
          await cartProvider.loadCart(tenantId: tenantId, storeId: storeId);
          
          // Update local quantity to match cart
          final updatedCartItem = cartProvider.getCartItem(widget.productId, _selectedVariant);
          if (updatedCartItem != null) {
            setState(() {
              _quantity = updatedCartItem.quantity;
            });
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(cartItem != null ? 'Cart updated' : 'Added to cart'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 1),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(cartProvider.error ?? 'Failed to update cart'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAddingToCart = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final product = productProvider.selectedProduct;

    if (product == null && productProvider.isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Product')),
        body: SingleChildScrollView(
          child: Column(
            children: [
              ShimmerWidget(
                width: double.infinity,
                height: 200,
                shape: const RoundedRectangleBorder(),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    ShimmerWidget(width: double.infinity, height: 24),
                    const SizedBox(height: 8),
                    ShimmerWidget(width: double.infinity, height: 16),
                    const SizedBox(height: 24),
                    ShimmerWidget(width: double.infinity, height: 40),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Product')),
        body: const Center(child: Text('Product not found')),
      );
    }

    // Ensure selected variant exists in the product's variants
    if (product.variants.isNotEmpty) {
      if (_selectedVariant == null) {
        _selectedVariant = product.variants.first.name;
      } else {
        // Validate that selected variant still exists
        final variantExists = product.variants.any((v) => v.name == _selectedVariant);
        if (!variantExists) {
          _selectedVariant = product.variants.first.name;
        }
      }
    }

    final wishlistProvider = Provider.of<WishlistProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final cartProvider = Provider.of<CartProvider>(context);
    final storeProvider = Provider.of<StoreProvider>(context);
    final tenantId = storeProvider.selectedTenant?.id;
    final storeId = storeProvider.selectedStore?.id;
    final isInWishlist = authProvider.isAuthenticated && wishlistProvider.isInWishlist(product.id);
    
    // Get current cart quantity for selected variant
    final cartItem = cartProvider.getCartItem(product.id, _selectedVariant);
    final cartQuantity = cartItem?.quantity ?? 0;
    
    // Sync local quantity with cart if item is in cart
    if (cartQuantity > 0 && _quantity != cartQuantity) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _quantity = cartQuantity;
          });
        }
      });
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Collapsible App Bar with Image
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            floating: false,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                product.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
              background: product.image != null
                  ? SignedImage(
                      imageUrl: product.image!,
                      fit: BoxFit.cover,
                      errorWidget: Container(
                        color: Colors.grey[200],
                        child: const Icon(Icons.restaurant, size: 64),
                      ),
                    )
                  : Container(
                      color: Colors.grey[200],
                      child: const Icon(Icons.restaurant, size: 64),
                    ),
            ),
            actions: [
              if (authProvider.isAuthenticated)
                IconButton(
                  icon: Icon(
                    isInWishlist ? Icons.favorite : Icons.favorite_border,
                    color: isInWishlist ? Colors.red : Colors.white,
                  ),
                  onPressed: () async {
                    final success = await wishlistProvider.toggleWishlist(
                      product.id,
                      tenantId: tenantId,
                      storeId: storeId,
                    );
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            success
                                ? (isInWishlist ? 'Removed from wishlist' : 'Added to wishlist')
                                : 'Failed to update wishlist',
                          ),
                          backgroundColor: success ? Colors.green : Colors.red,
                          duration: const Duration(seconds: 1),
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
          // Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Rating
                  if (product.averageRating != null)
                    Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber),
                        const SizedBox(width: 4),
                        Text(
                          '${product.averageRating!.toStringAsFixed(1)} (${product.totalReviews ?? 0} reviews)',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ],
                    ),
                  // Price
                  const SizedBox(height: 12),
                  if (product.variants.isNotEmpty)
                    Text(
                      _selectedVariant != null
                          ? '₹${product.variants.firstWhere(
                              (v) => v.name == _selectedVariant,
                              orElse: () => product.variants.first,
                            ).price.toStringAsFixed(0)}'
                          : '₹${product.variants.map((v) => v.price).reduce((a, b) => a < b ? a : b).toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFF6B35),
                      ),
                    ),
                  if (product.description != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      product.description!,
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                  // Product Attributes - Grouped by name
                  if (product.attributes.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    ..._buildGroupedAttributes(product.attributes),
                  ],
                  const SizedBox(height: 24),
                  // Variant Selection
                  if (product.variants.length > 1) ...[
                    const Text(
                      'Select Size',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: product.variants.map((variant) {
                        final isSelected = _selectedVariant == variant.name;
                        return ChoiceChip(
                          label: Text('${variant.name} - ₹${variant.price.toStringAsFixed(0)}'),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              _selectedVariant = variant.name;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                  ],
                  // Quantity
                  const Text(
                    'Quantity',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () {
                          if (_quantity > 1) {
                            setState(() {
                              _quantity--;
                            });
                          }
                        },
                      ),
                      Text(
                        '$_quantity',
                        style: const TextStyle(fontSize: 18),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: () {
                          setState(() {
                            _quantity++;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Total Price
                  if (_selectedVariant != null)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '₹${(product.variants.firstWhere(
                              (v) => v.name == _selectedVariant,
                              orElse: () => product.variants.first,
                            ).price * _quantity).toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFFF6B35),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 32),
                  // Reviews Section
                  const Divider(),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text(
                        'Reviews',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      if (product.averageRating != null)
                        Row(
                          children: [
                            const Icon(Icons.star, color: Colors.amber, size: 20),
                            const SizedBox(width: 4),
                            Text(
                              '${product.averageRating!.toStringAsFixed(1)}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (product.totalReviews != null && product.totalReviews! > 0)
                              Text(
                                ' (${product.totalReviews})',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildReviewsSection(),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Consumer<CartProvider>(
        builder: (context, cartProvider, _) {
          final currentCartItem = cartProvider.getCartItem(product.id, _selectedVariant);
          final currentCartQuantity = currentCartItem?.quantity ?? 0;
          final isLoading = _isAddingToCart || cartProvider.isLoading;
          
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: currentCartQuantity > 0
                  ? Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isLoading ? null : () async {
                              setState(() {
                                _isAddingToCart = true;
                              });
                              try {
                                final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                                final tenantId = storeProvider.selectedTenant?.id;
                                final storeId = storeProvider.selectedStore?.id;
                                await cartProvider.updateCartItemQuantity(
                                  widget.productId,
                                  _selectedVariant,
                                  currentCartQuantity - 1,
                                  tenantId: tenantId,
                                  storeId: storeId,
                                );
                                await cartProvider.loadCart(tenantId: tenantId, storeId: storeId);
                                final updatedCartItem = cartProvider.getCartItem(widget.productId, _selectedVariant);
                                if (mounted) {
                                  setState(() {
                                    if (updatedCartItem != null) {
                                      _quantity = updatedCartItem.quantity;
                                    } else {
                                      _quantity = 1;
                                    }
                                  });
                                }
                              } finally {
                                if (mounted) {
                                  setState(() {
                                    _isAddingToCart = false;
                                  });
                                }
                              }
                            },
                            icon: isLoading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.black87),
                                    ),
                                  )
                                : const Icon(Icons.remove),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey.shade200,
                              foregroundColor: Colors.black87,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            label: const Text('Remove'),
                          ),
                        ),
                        Container(
                          width: 60,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6B35)),
                                  ),
                                )
                              : Text(
                                  '$currentCartQuantity',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: isLoading ? null : () => _addToCart(increment: true),
                            icon: isLoading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Icon(Icons.add),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF6B35),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            label: const Text('Add More'),
                          ),
                        ),
                      ],
                    )
                  : ElevatedButton(
                      onPressed: isLoading ? null : () => _addToCart(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text(
                              'Add to Cart',
                              style: TextStyle(fontSize: 18),
                            ),
                    ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildReviewsSection() {
    if (_reviewsLoading) {
      return Column(
        children: List.generate(
          3,
          (index) => const ShimmerCard(height: 100),
        ),
      );
    }

    if (_reviewsError != null) {
      return Column(
        children: [
          Icon(Icons.error_outline, size: 48, color: Colors.red[300]),
          const SizedBox(height: 8),
          Text(
            _reviewsError!,
            style: TextStyle(fontSize: 14, color: Colors.red[300]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _loadReviews,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry'),
          ),
        ],
      );
    }

    if (_reviews.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            const Icon(Icons.star_outline, size: 48, color: Colors.grey),
            const SizedBox(height: 8),
            const Text(
              'No reviews yet',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            const Text(
              'Be the first to review this product!',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return Column(
      children: _reviews.map((review) {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Star Rating
                    ...List.generate(5, (i) {
                      return Icon(
                        i < review.rating ? Icons.star : Icons.star_border,
                        color: Colors.amber,
                        size: 20,
                      );
                    }),
                    const Spacer(),
                    // Date
                    Text(
                      _formatDate(review.createdAt),
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                if (review.comment != null && review.comment!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    review.comment!,
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  List<Widget> _buildGroupedAttributes(List<ProductAttribute> attributes) {
    // Group attributes by name
    final Map<String, List<ProductAttribute>> grouped = {};
    for (var attribute in attributes) {
      if (!grouped.containsKey(attribute.name)) {
        grouped[attribute.name] = [];
      }
      grouped[attribute.name]!.add(attribute);
    }

    // Build widgets for each group
    final List<Widget> widgets = [];
    grouped.forEach((attributeName, attributeList) {
      widgets.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Attribute name as title
            Text(
              attributeName,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            // Attribute values
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: attributeList.map((attribute) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.grey[300]!,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (attribute.icon != null && attribute.icon!.isNotEmpty) ...[
                        // Try to display icon if it's a URL or emoji
                        attribute.icon!.startsWith('http')
                            ? SignedImage(
                                imageUrl: attribute.icon!,
                                width: 16,
                                height: 16,
                                errorWidget: const SizedBox.shrink(),
                              )
                            : Text(
                                attribute.icon!,
                                style: const TextStyle(fontSize: 16),
                              ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        attribute.value,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],
        ),
      );
    });

    return widgets;
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        if (difference.inHours == 0) {
          return '${difference.inMinutes} minutes ago';
        }
        return '${difference.inHours} hours ago';
      } else if (difference.inDays < 7) {
        return '${difference.inDays} days ago';
      } else {
        return '${date.day}/${date.month}/${date.year}';
      }
    } catch (e) {
      return '';
    }
  }
}

