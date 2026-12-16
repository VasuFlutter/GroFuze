import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/wishlist_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/store_provider.dart';
import '../../providers/notification_provider.dart';
import '../../models/product_model.dart';
import '../../models/banner_model.dart';
import '../../models/dashboard_category_model.dart';
import '../../utils/currency_utils.dart';
import '../../utils/app_config.dart';
import '../../widgets/shimmer_widget.dart';
import '../../widgets/signed_image.dart';
import 'product_detail_screen.dart';
import '../cart/cart_screen.dart';
import '../notifications/notifications_screen.dart';
import '../search/search_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final PageController _bannerController = PageController();
  int _currentBannerIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      final tenantId = storeProvider.selectedTenant?.id;
      final storeId = storeProvider.selectedStore?.id;
      
      final productProvider = Provider.of<ProductProvider>(context, listen: false);
      productProvider.loadBanners(tenantId: tenantId, storeId: storeId);
      productProvider.loadCategories(tenantId: tenantId, storeId: storeId);
      productProvider.loadProducts(tenantId: tenantId, storeId: storeId);
      productProvider.loadDashboardCategories(tenantId: tenantId, storeId: storeId);
      
      // Load notifications if user is authenticated
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.isAuthenticated) {
        final notificationProvider = Provider.of<NotificationProvider>(context, listen: false);
        notificationProvider.loadNotifications(tenantId: tenantId, storeId: storeId);
      }
    });
  }

  @override
  void dispose() {
    _bannerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final cartProvider = Provider.of<CartProvider>(context);
    final storeProvider = Provider.of<StoreProvider>(context);
    final isMarketplaceMode = AppConfig.appFlavor == AppFlavor.marketplace;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F6),
      appBar: AppBar(
        title: Text(isMarketplaceMode && storeProvider.selectedStore != null
            ? storeProvider.selectedStore!.name
            : 'GroFuze'),
        leading: isMarketplaceMode && storeProvider.selectedStore != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back to Marketplace',
                onPressed: () async {
                  // Clear store selection and return to marketplace
                  await storeProvider.clearStoreSelection();
                  
                  // Clear store-specific data (don't try to load with null storeId)
                  final productProvider = Provider.of<ProductProvider>(context, listen: false);
                  productProvider.clearStoreData();
                  
                  // Don't clear cart - keep it so user can return to checkout
                  // Cart will only be cleared when switching to a different store (handled in addToCart)
                  
                  // The HomeScreen will automatically show marketplace when store is cleared
                  // No need to navigate - Consumer will rebuild
                },
              )
            : null,
        actions: [
          // Search Icon
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SearchScreen(),
                ),
              );
            },
            tooltip: 'Search products',
          ),
          // Notifications Icon
          Consumer<NotificationProvider>(
            builder: (context, notificationProvider, _) {
              return IconButton(
                icon: Stack(
                  children: [
                    const Icon(Icons.notifications_outlined),
                    if (notificationProvider.unreadCount > 0)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            notificationProvider.unreadCount > 9
                                ? '9+'
                                : '${notificationProvider.unreadCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  );
                },
              );
            },
          ),
          // Cart Icon
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.shopping_cart),
                if (cartProvider.itemCount > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        '${cartProvider.itemCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const CartScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          final storeProvider = Provider.of<StoreProvider>(context, listen: false);
          final tenantId = storeProvider.selectedTenant?.id;
          final storeId = storeProvider.selectedStore?.id;
          
          final productProvider = Provider.of<ProductProvider>(context, listen: false);
          await Future.wait([
            productProvider.loadBanners(tenantId: tenantId, storeId: storeId),
            productProvider.loadCategories(tenantId: tenantId, storeId: storeId),
            productProvider.loadProducts(
              categoryId: productProvider.selectedCategoryId,
              tenantId: tenantId,
              storeId: storeId,
            ),
            productProvider.loadDashboardCategories(tenantId: tenantId, storeId: storeId),
          ]);
        },
        child: Container(
          color: const Color(0xFFF8F6F6),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Banner Carousel
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: _buildBannerSection(productProvider),
                ),
                
                const SizedBox(height: 16),
              
              // Dashboard Categories Section
              if (productProvider.dashboardCategories.isNotEmpty)
                _buildDashboardCategoriesSection(productProvider),
              
              // Categories Grid
              _buildCategoriesSection(productProvider),
              
              const SizedBox(height: 16),
              
              // Category Filter Chips
              _buildCategoryFilter(productProvider),
              
              const SizedBox(height: 8),
              
              // Products Section Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Products',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (productProvider.selectedCategoryId != null)
                      TextButton(
                        onPressed: () async {
                          final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                          final tenantId = storeProvider.selectedTenant?.id;
                          final storeId = storeProvider.selectedStore?.id;
                          await productProvider.setSelectedCategory(
                            null,
                            tenantId: tenantId,
                            storeId: storeId,
                          );
                        },
                        child: const Text('Clear Filter'),
                      ),
                  ],
                ),
              ),
              
              const SizedBox(height: 8),
              
              // Products Grid
              _buildProductsGrid(productProvider),
            ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBannerSection(ProductProvider productProvider) {
    if (productProvider.bannersLoading) {
      return Container(
        height: 200,
        margin: const EdgeInsets.all(16),
        child: ShimmerWidget(
          width: double.infinity,
          height: 200,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }

    if (productProvider.banners.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: 200,
      child: Stack(
        children: [
          PageView.builder(
            controller: _bannerController,
            onPageChanged: (index) {
              setState(() {
                _currentBannerIndex = index;
              });
            },
            itemCount: productProvider.banners.length,
            itemBuilder: (context, index) {
              final banner = productProvider.banners[index];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      banner.image.isNotEmpty
                          ? SignedImage(
                              imageUrl: banner.image,
                              fit: BoxFit.cover,
                              errorWidget: Container(
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.image, size: 64),
                              ),
                            )
                          : Container(
                              color: Colors.grey[300],
                              child: const Icon(Icons.image, size: 64),
                            ),
                      // Gradient overlay
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withOpacity(0.5),
                            ],
                          ),
                        ),
                      ),
                      // Banner content
                      Positioned(
                        bottom: 16,
                        left: 16,
                        right: 16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              banner.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (banner.description != null && banner.description!.isNotEmpty)
                              Text(
                                banner.description!,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          // Page indicators
          if (productProvider.banners.length > 1)
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  productProvider.banners.length,
                  (index) => Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _currentBannerIndex == index
                          ? Colors.white
                          : Colors.white.withOpacity(0.5),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoriesSection(ProductProvider productProvider) {
    if (productProvider.categories.isEmpty && !productProvider.isLoading) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Categories',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 110,
          child: productProvider.categories.isEmpty
              ? ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: 4,
                  itemBuilder: (context, index) => Container(
                    width: 80,
                    margin: const EdgeInsets.only(right: 12),
                    child: ShimmerWidget(
                      width: 80,
                      height: 110,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: productProvider.categories.length,
                  itemBuilder: (context, index) {
                    final category = productProvider.categories[index];
                    final isSelected = productProvider.selectedCategoryId == category.id;
                    return GestureDetector(
                      onTap: () async {
                        final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                        final tenantId = storeProvider.selectedTenant?.id;
                        final storeId = storeProvider.selectedStore?.id;
                        await productProvider.setSelectedCategory(
                          isSelected ? null : category.id,
                          tenantId: tenantId,
                          storeId: storeId,
                        );
                      },
                      child: Container(
                        width: 80,
                        margin: const EdgeInsets.only(right: 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFFFF6B35)
                                    : Colors.grey[200],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFFFF6B35)
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                              child: category.image != null && category.image!.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: SignedImage(
                                        imageUrl: category.image!,
                                        fit: BoxFit.cover,
                                        errorWidget: Icon(
                                            Icons.category,
                                            color: isSelected ? Colors.white : Colors.grey[600],
                                            size: 32,
                                        ),
                                      ),
                                    )
                                  : Icon(
                                      Icons.category,
                                      color: isSelected ? Colors.white : Colors.grey[600],
                                      size: 32,
                                    ),
                            ),
                            const SizedBox(height: 4),
                            Flexible(
                              child: Text(
                                category.name,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                  color: isSelected
                                      ? const Color(0xFFFF6B35)
                                      : Colors.black87,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildDashboardCategoriesSection(ProductProvider productProvider) {
    if (productProvider.dashboardCategoriesLoading) {
      return Column(
        children: List.generate(2, (index) => Padding(
          padding: const EdgeInsets.only(bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    ShimmerWidget(width: 150, height: 24),
                    const Spacer(),
                    ShimmerWidget(width: 60, height: 20),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.68,
                  ),
                  itemCount: 4,
                  itemBuilder: (context, index) => Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ShimmerWidget(
                            width: double.infinity,
                            height: double.infinity,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShimmerWidget(width: double.infinity, height: 16),
                              const SizedBox(height: 4),
                              ShimmerWidget(width: 100, height: 12),
                              const SizedBox(height: 8),
                              ShimmerWidget(width: 80, height: 16),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        )),
      );
    }

    if (productProvider.dashboardCategories.isEmpty) {
      return const SizedBox.shrink();
    }

    // Sort categories by displayOrder
    final sortedCategories = List<DashboardCategory>.from(productProvider.dashboardCategories)
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sortedCategories.map((category) {
        final products = productProvider.dashboardCategoryProducts[category.id] ?? [];
        
        // Skip categories with no products
        if (products.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Category Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.name,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF333333),
                            ),
                          ),
                          if (category.description != null && category.description!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              category.description!,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${products.length} items',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFFF6B35),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Products Grid
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.68,
                  ),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    return ProductCard(product: products[index]);
                  },
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCategoryFilter(ProductProvider productProvider) {
    if (productProvider.categories.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: productProvider.categories.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: const Text('All'),
                selected: productProvider.selectedCategoryId == null,
                selectedColor: const Color(0xFFFF6B35).withOpacity(0.2),
                checkmarkColor: const Color(0xFFFF6B35),
                onSelected: (selected) async {
                  final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                  final tenantId = storeProvider.selectedTenant?.id;
                  final storeId = storeProvider.selectedStore?.id;
                  await productProvider.setSelectedCategory(
                    null,
                    tenantId: tenantId,
                    storeId: storeId,
                  );
                },
              ),
            );
          }
          final category = productProvider.categories[index - 1];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(category.name),
              selected: productProvider.selectedCategoryId == category.id,
              selectedColor: const Color(0xFFFF6B35).withOpacity(0.2),
              checkmarkColor: const Color(0xFFFF6B35),
              onSelected: (selected) async {
                final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                final tenantId = storeProvider.selectedTenant?.id;
                final storeId = storeProvider.selectedStore?.id;
                await productProvider.setSelectedCategory(
                  selected ? category.id : null,
                  tenantId: tenantId,
                  storeId: storeId,
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildProductsGrid(ProductProvider productProvider) {
    // Show filtered products (no search results here, search is in separate screen)
    final productsToShow = productProvider.filteredProducts;
    final isLoading = productProvider.isLoading;
    
    if (isLoading && productsToShow.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 0.75,
          ),
          itemCount: 6,
          itemBuilder: (context, index) => Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ShimmerWidget(
                    width: double.infinity,
                    height: double.infinity,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerWidget(width: double.infinity, height: 16),
                      const SizedBox(height: 4),
                      ShimmerWidget(width: 100, height: 12),
                      const SizedBox(height: 8),
                      ShimmerWidget(width: 80, height: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (productsToShow.isEmpty && !isLoading) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            const Icon(Icons.restaurant_menu, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              productProvider.searchQuery != null && productProvider.searchQuery!.isNotEmpty
                  ? 'No products found for "${productProvider.searchQuery}"'
                  : productProvider.error ?? 'No products found',
              style: const TextStyle(color: Colors.grey, fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.75,
        ),
        itemCount: productsToShow.length,
        itemBuilder: (context, index) {
          final product = productsToShow[index];
          return ProductCard(product: product);
        },
      ),
    );
  }
}

class ProductCard extends StatefulWidget {
  final Product product;

  const ProductCard({super.key, required this.product});

  @override
  State<ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<ProductCard> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final wishlistProvider = Provider.of<WishlistProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final cartProvider = Provider.of<CartProvider>(context);
    final storeProvider = Provider.of<StoreProvider>(context);
    final tenantId = storeProvider.selectedTenant?.id;
    final storeId = storeProvider.selectedStore?.id;
    final isInWishlist = authProvider.isAuthenticated && wishlistProvider.isInWishlist(product.id);
    final lowestPrice = product.variants.isNotEmpty
        ? product.variants.map((v) => v.price).reduce((a, b) => a < b ? a : b)
        : 0.0;
    final variantWithDiscount = product.variants.isNotEmpty
        ? product.variants.firstWhere(
            (v) => v.hasDiscount,
            orElse: () => product.variants.first,
          )
        : null;
    final variantName = product.variants.isNotEmpty ? product.variants[0].name : null;
    final cartItem = cartProvider.getCartItem(product.id, variantName);
    final quantity = cartItem?.quantity ?? 0;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200, width: 1),
      ),
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ProductDetailScreen(productId: product.id),
            ),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            // Image Section
                Expanded(
              flex: 3,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                    child: product.image != null
                        ? SignedImage(
                            imageUrl: product.image!,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            errorWidget: Container(
                              color: Colors.grey.shade100,
                              child: const Icon(Icons.restaurant, size: 48, color: Colors.grey),
                            ),
                          )
                        : Container(
                            color: Colors.grey.shade100,
                            child: const Icon(Icons.restaurant, size: 48, color: Colors.grey),
                          ),
                  ),
                  // Discount Badge
                  if (product.variants.isNotEmpty && product.variants.any((v) => v.hasDiscount))
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          '${product.variants.where((v) => v.hasDiscount).map((v) => v.discountPercent).reduce((a, b) => a > b ? a : b)}% OFF',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  // Rating Badge
                  if (product.averageRating != null)
                    Positioned(
                      top: 8,
                      right: authProvider.isAuthenticated ? 48 : 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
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
                            const Icon(Icons.star, size: 14, color: Colors.amber),
                            const SizedBox(width: 2),
                            Text(
                              product.averageRating!.toStringAsFixed(1),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Wishlist icon
                  if (authProvider.isAuthenticated)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () async {
                          final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                          final tenantId = storeProvider.selectedTenant?.id;
                          final storeId = storeProvider.selectedStore?.id;
                          final success = await wishlistProvider.toggleWishlist(
                            product.id,
                            tenantId: tenantId,
                            storeId: storeId,
                          );
                          if (context.mounted) {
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
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            isInWishlist ? Icons.favorite : Icons.favorite_border,
                            color: isInWishlist ? Colors.red : Colors.grey.shade700,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Content Section
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      flex: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        product.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF333333),
                              height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                          if (product.description != null && product.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          product.description!,
                          style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                                height: 1.3,
                          ),
                              maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                        ],
                      ),
                    ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                                    CurrencyUtils.formatPrice(lowestPrice, storeProvider.selectedStore?.settings),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFFF6B35),
                                      fontSize: 18,
                                    ),
                                  ),
                                  if (variantWithDiscount != null && variantWithDiscount.hasDiscount) ...[
                                    const SizedBox(width: 6),
                                Text(
                                      CurrencyUtils.formatPrice(variantWithDiscount.originalPrice!, storeProvider.selectedStore?.settings),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ],
                              ],
                            ),
                        ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Add to Cart Button
                        quantity > 0
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: () async {
                                      if (!authProvider.isAuthenticated) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Please login to add items to cart'),
                                            backgroundColor: Colors.orange,
                                          ),
                                        );
                                        return;
                                      }
                                      setState(() {
                                        _isLoading = true;
                                      });
                                      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                                      final tenantId = storeProvider.selectedTenant?.id;
                                      final storeId = storeProvider.selectedStore?.id;
                                      
                                      // Check if store switch is needed (shouldn't happen on decrement, but check anyway)
                                      if (cartProvider.requiresStoreSwitch(storeId)) {
                                        if (mounted) {
                                          setState(() {
                                            _isLoading = false;
                                          });
                                          final confirmed = await showDialog<bool>(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                              title: const Text('Switch Store?'),
                                              content: Text(
                                                'Your cart contains items from another store. Modifying this item will clear your current cart and switch to ${storeProvider.selectedStore?.name ?? 'this store'}.',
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
                                            return;
                                          }
                                          
                                          // User confirmed - clear cart and proceed
                                          await cartProvider.clearCart(
                                            tenantId: tenantId,
                                            storeId: cartProvider.currentStoreId,
                                          );
                                        } else {
                                          return;
                                        }
                                      }
                                      
                                      await cartProvider.updateCartItemQuantity(
                                        product.id,
                                        variantName,
                                        quantity - 1,
                                        tenantId: tenantId,
                                        storeId: storeId,
                                      );
                                      if (mounted) {
                                        setState(() {
                                          _isLoading = false;
                                        });
                                      }
                                    },
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF6B35),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFFFF6B35).withOpacity(0.3),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                ),
              ],
            ),
                                      child: const Icon(
                                        Icons.remove,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    child: _isLoading
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                const Color(0xFFFF6B35),
                                              ),
                                            ),
                                          )
                                        : Text(
                                            '$quantity',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF333333),
                                            ),
                                          ),
                                  ),
                                  GestureDetector(
                                    onTap: () async {
                                      if (!authProvider.isAuthenticated) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Please login to add items to cart'),
                                            backgroundColor: Colors.orange,
                                          ),
                                        );
                                        return;
                                      }
                                      setState(() {
                                        _isLoading = true;
                                      });
                    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                    final tenantId = storeProvider.selectedTenant?.id;
                    final storeId = storeProvider.selectedStore?.id;
                                      
                                      // Check if store switch is needed (shouldn't happen on increment, but check anyway)
                                      if (cartProvider.requiresStoreSwitch(storeId)) {
                                        final confirmed = await showDialog<bool>(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: const Text('Switch Store?'),
                                            content: Text(
                                              'Your cart contains items from another store. Modifying this item will clear your current cart and switch to ${storeProvider.selectedStore?.name ?? 'this store'}.',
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
                                              _isLoading = false;
                                            });
                                          }
                                          return;
                                        }
                                        
                                        // User confirmed - clear cart and proceed
                                        await cartProvider.clearCart(
                                          tenantId: tenantId,
                                          storeId: cartProvider.currentStoreId,
                                        );
                                      }
                                      
                                      await cartProvider.updateCartItemQuantity(
                      product.id,
                                        variantName,
                                        quantity + 1,
                      tenantId: tenantId,
                      storeId: storeId,
                    );
                                      if (mounted) {
                                        setState(() {
                                          _isLoading = false;
                                        });
                                      }
                                    },
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF6B35),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFFFF6B35).withOpacity(0.3),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                ),
              ],
            ),
                                      child: const Icon(
                                        Icons.add,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : GestureDetector(
                                onTap: () async {
                                  if (!authProvider.isAuthenticated) {
                      ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Please login to add items to cart'),
                                        backgroundColor: Colors.orange,
                                      ),
                                    );
                                    return;
                                  }
                                  
                                  // If product has multiple variants, show bottom sheet
                                  if (product.variants.length > 1) {
                                    _showVariantSelectionBottomSheet(
                                      context,
                                      product,
                                      cartProvider,
                                      storeProvider,
                                    );
                                  } else {
                                    // Single variant or no variants, add directly
                                    setState(() {
                                      _isLoading = true;
                                    });
                                    
                                    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                                    final tenantId = storeProvider.selectedTenant?.id;
                                    final storeId = storeProvider.selectedStore?.id;
                                    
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
                                            _isLoading = false;
                                          });
                                        }
                                        return;
                                      }
                                    }
                                    
                                    final selectedVariant = product.variants.isNotEmpty
                                        ? product.variants.first.name
                                        : '';
                                    
                                    await cartProvider.addToCart(
                      product.id,
                                      selectedVariant,
                                      1,
                      tenantId: tenantId,
                      storeId: storeId,
                      clearCartFirst: cartProvider.requiresStoreSwitch(storeId),
                    );
                                    
                                    if (mounted) {
                                      setState(() {
                                        _isLoading = false;
                                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                                          content: const Text('Added to cart'),
                                          backgroundColor: Colors.green,
                          duration: const Duration(seconds: 1),
                                          behavior: SnackBarBehavior.floating,
                                          margin: const EdgeInsets.all(16),
                                        ),
                                      );
                                    }
                                  }
                                },
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF6B35),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFFF6B35).withOpacity(0.3),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.add,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                ),
                              ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          ],
        ),
      ),
    );
  }

  void _showVariantSelectionBottomSheet(
    BuildContext context,
    Product product,
    CartProvider cartProvider,
    StoreProvider storeProvider,
  ) {
    String? selectedVariant = product.variants.isNotEmpty ? product.variants.first.name : null;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    if (product.image != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SignedImage(
                          imageUrl: product.image!,
                          width: 60,
                          height: 60,
                          fit: BoxFit.cover,
                          errorWidget: Container(
                            width: 60,
                            height: 60,
                            color: Colors.grey[200],
                            child: const Icon(Icons.restaurant, size: 30),
                          ),
                        ),
                      ),
                    if (product.image != null) const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF333333),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (product.description != null && product.description!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              product.description!,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Variant selection
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select Option',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF333333),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ...product.variants.map((variant) {
                      final isSelected = selectedVariant == variant.name;
                      return InkWell(
                        onTap: () {
                          setModalState(() {
                            selectedVariant = variant.name;
                          });
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFFFF6B35)
                                  : Colors.grey[300]!,
                              width: isSelected ? 2 : 1,
                            ),
                            borderRadius: BorderRadius.circular(12),
                            color: isSelected
                                ? const Color(0xFFFF6B35).withOpacity(0.05)
                                : Colors.white,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  variant.name,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: isSelected
                                        ? const Color(0xFFFF6B35)
                                        : const Color(0xFF333333),
                                  ),
                                ),
                              ),
                              Text(
                                CurrencyUtils.formatPrice(
                                  variant.price,
                                  storeProvider.selectedStore?.settings,
                                ),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected
                                      ? const Color(0xFFFF6B35)
                                      : const Color(0xFF333333),
                                ),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.check_circle,
                                  color: Color(0xFFFF6B35),
                                  size: 20,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              // Add to cart button
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: selectedVariant != null
                        ? () async {
                            Navigator.pop(context);
                            
                            setState(() {
                              _isLoading = true;
                            });
                            
                            final tenantId = storeProvider.selectedTenant?.id;
                            final storeId = storeProvider.selectedStore?.id;
                            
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
                                    _isLoading = false;
                                  });
                                }
                                return;
                              }
                            }
                            
                            await cartProvider.addToCart(
                              product.id,
                              selectedVariant!,
                              1,
                              tenantId: tenantId,
                              storeId: storeId,
                              clearCartFirst: cartProvider.requiresStoreSwitch(storeId),
                            );
                            
                            if (mounted) {
                              setState(() {
                                _isLoading = false;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('Added to cart'),
                                  backgroundColor: Colors.green,
                                  duration: const Duration(seconds: 1),
                                  behavior: SnackBarBehavior.floating,
                                  margin: const EdgeInsets.all(16),
                                ),
                              );
                            }
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Add to Cart',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
