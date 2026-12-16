import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/store_provider.dart';
import '../../providers/order_provider.dart';
import '../../models/order_model.dart';
import '../../utils/app_config.dart';
import '../../widgets/delivery_tracking_banner.dart';
import '../../utils/currency_utils.dart';
import '../../widgets/signed_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../products/products_screen.dart';
import '../cart/cart_screen.dart';
import '../orders/orders_screen.dart';
import '../profile/profile_screen.dart';
import '../marketplace/marketplace_stores_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  String? _lastStoreId;
  String? _lastTenantId;

  List<Widget> _buildScreens(StoreProvider storeProvider, bool isMarketplaceMode) {
    // In marketplace mode, show marketplace if no store is selected
    if (isMarketplaceMode && storeProvider.selectedStore == null) {
      return [
        const MarketplaceStoresScreen(),
        const OrdersScreen(),
        const ProfileScreen(),
      ];
    }
    // Otherwise show normal screens (ProductsScreen for single store or when store is selected)
    return [
      const ProductsScreen(),
      const OrdersScreen(),
      const ProfileScreen(),
    ];
  }

  void _loadStoreData(StoreProvider storeProvider) {
    final tenantId = storeProvider.selectedTenant?.id;
    final storeId = storeProvider.selectedStore?.id;
    
    final productProvider = Provider.of<ProductProvider>(context, listen: false);
    
    // Only load store-specific data if a store is selected (not in marketplace mode)
    if (storeId != null) {
      // If store changed, clear store-specific data first
      // Check if this is a store change by comparing with previous store ID
      if (storeId != _lastStoreId) {
        productProvider.clearStoreData();
      }
      
      // Force reload when store changes
      final forceReload = storeId != _lastStoreId;
      productProvider.loadBanners(tenantId: tenantId, storeId: storeId, forceReload: forceReload);
      productProvider.loadCategories(tenantId: tenantId, storeId: storeId, forceReload: forceReload);
      productProvider.loadProducts(tenantId: tenantId, storeId: storeId);
      productProvider.loadDashboardCategories(tenantId: tenantId, storeId: storeId, forceReload: forceReload);
      
      // Reload cart for the selected store
      final cartProvider = Provider.of<CartProvider>(context, listen: false);
      cartProvider.loadCart(tenantId: tenantId, storeId: storeId);
    } else {
      // Marketplace mode - clear store-specific data but don't load anything
      productProvider.clearStoreData();
    }
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final wishlistProvider = Provider.of<WishlistProvider>(context, listen: false);
    final orderProvider = Provider.of<OrderProvider>(context, listen: false);
    if (authProvider.isAuthenticated) {
      // Wishlist and orders can work without storeId (tenant-level)
      wishlistProvider.loadWishlist(tenantId: tenantId, storeId: storeId);
      // Load orders to check for active deliveries (works without storeId)
      orderProvider.loadOrders(tenantId: tenantId, storeId: storeId);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      _loadStoreData(storeProvider);
    });
  }

  Order? _getActiveDelivery(OrderProvider orderProvider) {
    // Find orders that are not delivered or cancelled
    // Show banner for any order that's not completed
    final activeOrders = orderProvider.orders.where((order) {
      final status = order.status.toLowerCase().trim();
      // Exclude only delivered and cancelled orders
      return status != 'delivered' && status != 'cancelled';
    }).toList();
    
    // Return the most recent active order
    if (activeOrders.isNotEmpty) {
      activeOrders.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return activeOrders.first;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final orderProvider = Provider.of<OrderProvider>(context);
    final activeDelivery = _getActiveDelivery(orderProvider);
    final isMarketplaceMode = AppConfig.appFlavor == AppFlavor.marketplace;

    return Consumer<StoreProvider>(
      builder: (context, storeProvider, _) {
        final screens = _buildScreens(storeProvider, isMarketplaceMode);
        final currentStoreId = storeProvider.selectedStore?.id;
        final currentTenantId = storeProvider.selectedTenant?.id;
        
        // Only reload data when store or tenant actually changes
        if (currentStoreId != _lastStoreId || currentTenantId != _lastTenantId) {
          _lastStoreId = currentStoreId;
          _lastTenantId = currentTenantId;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _loadStoreData(storeProvider);
            }
          });
        }
        
        // Get store from selectedStore or from cart's currentStoreId
        final currentStore = storeProvider.selectedStore ?? 
                             storeProvider.getStoreById(cartProvider.currentStoreId);
        
        return Scaffold(
          body: screens[_currentIndex],
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Delivery Tracking Banner (if active delivery exists) - Above bottom nav
          if (activeDelivery != null)
            DeliveryTrackingBanner(order: activeDelivery),
          // Cart Summary Card (if cart has items) - Above bottom nav
          if (cartProvider.itemCount > 0 && currentStore != null && cartProvider.cart != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    spreadRadius: 0,
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Restaurant Image (circular) - smaller size
                  if (cartProvider.cart!.items.isNotEmpty && cartProvider.cart!.items.first.image != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SignedImage(
                        imageUrl: cartProvider.cart!.items.first.image,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorWidget: Container(
                          width: 48,
                          height: 48,
                          color: Colors.grey[200],
                          child: const Icon(Icons.restaurant, size: 24, color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.restaurant, size: 24, color: Colors.grey),
                    ),
                  const SizedBox(width: 12),
                  // Restaurant Name and View Full Menu
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          currentStore.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[900],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: () {
                            // Navigate to products screen (store screen) - switch to home tab
                            // Ensure store is selected first (should be if cart has items)
                            final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                            if (storeProvider.selectedStore == null && cartProvider.currentStoreId != null) {
                              // If no store selected but cart has storeId, select it
                              final store = storeProvider.getStoreById(cartProvider.currentStoreId);
                              if (store != null) {
                                storeProvider.selectStoreDirectly(store);
                              }
                            }
                            
                            // Always switch to products tab (index 0)
                            // This will work even if already on 0, as it ensures the tab is active
                            setState(() {
                              _currentIndex = 0;
                            });
                          },
                          child: Text(
                            'View Full Menu',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey[700],
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Checkout Button
            InkWell(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CartScreen()),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(12),
                ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                          Text(
                            '${cartProvider.itemCount} ${cartProvider.itemCount == 1 ? 'item' : 'items'} | ${CurrencyUtils.formatPrice(cartProvider.total, currentStore.settings)}',
                        style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                          fontWeight: FontWeight.w600,
                              color: Colors.white,
                      ),
                    ),
                          const SizedBox(height: 2),
                          Text(
                            'Checkout',
                        style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                          ),
                        ],
                      ),
                    ),
                    ),
                  ],
              ),
            ),
          BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFFF6B35),
        unselectedItemColor: Colors.grey,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
        ],
      ),
        );
      },
    );
  }
}

