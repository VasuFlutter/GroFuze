import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/cart_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/store_provider.dart';
import '../../utils/currency_utils.dart';
import '../../widgets/shimmer_widget.dart';
import '../../widgets/signed_image.dart';
import '../checkout/checkout_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  DateTime? _lastLoadTime;
  static const _reloadInterval = Duration(seconds: 1); // Prevent reloading too frequently

  @override
  void initState() {
    super.initState();
    // Fetch latest cart when screen is first displayed
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadLatestCart();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload cart when screen becomes visible (e.g., navigating back to this screen)
    // Defer the call to avoid calling setState/notifyListeners during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent) {
      _loadLatestCart();
    }
      }
    });
  }

  void _loadLatestCart() {
    // Prevent reloading too frequently
    final now = DateTime.now();
    if (_lastLoadTime != null && now.difference(_lastLoadTime!) < _reloadInterval) {
      return;
    }
    _lastLoadTime = now;

    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context, listen: false);

    if (!authProvider.isAuthenticated) {
      return;
    }

    final tenantId = storeProvider.selectedTenant?.id;
    final storeId = storeProvider.selectedStore?.id ?? cartProvider.currentStoreId;

    if (storeId != null && tenantId != null) {
      // Always fetch latest cart from server to ensure it's up-to-date
      cartProvider.loadCart(
        tenantId: tenantId,
        storeId: storeId,
        showLoading: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);

    if (!authProvider.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cart')),
        body: const Center(
          child: Text('Please sign in to view your cart'),
        ),
      );
    }

    final storeProvider = Provider.of<StoreProvider>(context);
    // Get store from selectedStore or from cart's currentStoreId
    final currentStore = storeProvider.selectedStore ?? 
                         storeProvider.getStoreById(cartProvider.currentStoreId);
    final currencySymbol = CurrencyUtils.getCurrencySymbol(currentStore?.settings);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F6),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Shopping Cart',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
              ),
            ),
            if (currentStore != null)
              Text(
                'Ordering from: ${currentStore.name}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                  color: Colors.white70,
                ),
              ),
          ],
        ),
        elevation: 0,
      ),
      body: cartProvider.isLoading
          ? ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 3,
              itemBuilder: (context, index) => const ShimmerCard(height: 100),
            )
          : cartProvider.cart == null || cartProvider.cart!.items.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.shopping_cart_outlined,
                        size: 80,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Your cart is empty',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add items to your cart to get started',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: cartProvider.cart!.items.length,
                        itemBuilder: (context, index) {
                          final item = cartProvider.cart!.items[index];
                          return CartItemCard(item: item);
                        },
                      ),
                    ),
                    // Bottom section with item count, total, and checkout button
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.1),
                            spreadRadius: 1,
                            blurRadius: 10,
                            offset: const Offset(0, -3),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Row 1: Item count and total
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '${cartProvider.itemCount} ${cartProvider.itemCount == 1 ? 'item' : 'items'}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey[700],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                child: Container(
                                  width: 1,
                                  height: 20,
                                  color: Colors.grey[300],
                                ),
                              ),
                              Text(
                                '${currencySymbol}${cartProvider.cart?.total.toStringAsFixed(0) ?? '0'}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFFF6B35),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Row 2: Checkout Button
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const CheckoutScreen(),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF6B35),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 18),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                              ),
                              child: Text(
                                'Checkout',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

class CartItemCard extends StatelessWidget {
  final dynamic item;

  const CartItemCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    final storeProvider = Provider.of<StoreProvider>(context);
    // Get store from selectedStore or from cart's currentStoreId
    final currentStore = storeProvider.selectedStore ?? 
                         storeProvider.getStoreById(cartProvider.currentStoreId);
    final currencySymbol = CurrencyUtils.getCurrencySymbol(currentStore?.settings);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            // Image
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: item.image != null
                  ? SignedImage(
                      imageUrl: item.image,
                      width: 90,
                      height: 90,
                      fit: BoxFit.cover,
                      errorWidget: Container(
                        width: 90,
                        height: 90,
                        color: Colors.grey[100],
                        child: Icon(
                          Icons.restaurant,
                          color: Colors.grey[400],
                          size: 32,
                        ),
                      ),
                    )
                  : Container(
                      width: 90,
                      height: 90,
                      color: Colors.grey[100],
                      child: Icon(
                        Icons.restaurant,
                        color: Colors.grey[400],
                        size: 32,
                      ),
                    ),
            ),
            const SizedBox(width: 16),
            // Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product name row with delete button
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.productName,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: const Color(0xFF333333),
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Delete button after product name
                      IconButton(
                        icon: Icon(
                          Icons.delete_outline,
                          color: Colors.red[400],
                          size: 22,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        onPressed: () async {
                          final cartProvider = Provider.of<CartProvider>(context, listen: false);
                          final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                          final tenantId = storeProvider.selectedTenant?.id;
                          final storeId = storeProvider.selectedStore?.id ?? cartProvider.currentStoreId;
                          await cartProvider.removeCartItem(
                            item.id,
                            tenantId: tenantId,
                            storeId: storeId,
                          );
                          // Reload cart after removal to ensure latest data
                          if (tenantId != null && storeId != null) {
                            cartProvider.loadCart(
                              tenantId: tenantId,
                              storeId: storeId,
                              showLoading: false,
                            );
                          }
                        },
                      ),
                    ],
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
                  const SizedBox(height: 12),
                  // Price row with quantity controls on the right
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Price - full width available, no trimming
                      Text(
                        '${currencySymbol}${item.subtotal.toStringAsFixed(0)}',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Quantity Controls on the right
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove, size: 18),
                              color: Colors.grey[700],
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(),
                              onPressed: () async {
                                if (item.quantity > 1) {
                                  final cartProvider = Provider.of<CartProvider>(context, listen: false);
                                  final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                                  final tenantId = storeProvider.selectedTenant?.id;
                                  final storeId = storeProvider.selectedStore?.id ?? cartProvider.currentStoreId;
                                  await cartProvider.updateCartItem(
                                    item.id,
                                    item.quantity - 1,
                                    tenantId: tenantId,
                                    storeId: storeId,
                                  );
                                  // Reload cart after update to ensure latest data
                                  if (tenantId != null && storeId != null) {
                                    cartProvider.loadCart(
                                      tenantId: tenantId,
                                      storeId: storeId,
                                      showLoading: false,
                                    );
                                  }
                                }
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                '${item.quantity}',
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add, size: 18),
                              color: Colors.grey[700],
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(),
                              onPressed: () async {
                                final cartProvider = Provider.of<CartProvider>(context, listen: false);
                                final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                                final tenantId = storeProvider.selectedTenant?.id;
                                final storeId = storeProvider.selectedStore?.id ?? cartProvider.currentStoreId;
                                await cartProvider.updateCartItem(
                                  item.id,
                                  item.quantity + 1,
                                  tenantId: tenantId,
                                  storeId: storeId,
                                );
                                // Reload cart after update to ensure latest data
                                if (tenantId != null && storeId != null) {
                                  cartProvider.loadCart(
                                    tenantId: tenantId,
                                    storeId: storeId,
                                    showLoading: false,
                                  );
                                }
                              },
                            ),
                          ],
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
    );
  }
}

