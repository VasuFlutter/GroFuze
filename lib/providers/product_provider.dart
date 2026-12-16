import 'package:flutter/foundation.dart';
import '../models/product_model.dart';
import '../models/banner_model.dart';
import '../models/dashboard_category_model.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../utils/error_handler.dart';

class ProductProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<Product> _products = [];
  List<Category> _categories = [];
  List<Banner> _banners = [];
  List<DashboardCategory> _dashboardCategories = [];
  Map<String, List<Product>> _dashboardCategoryProducts = {};
  Product? _selectedProduct;
  bool _isLoading = false;
  bool _bannersLoading = false;
  bool _dashboardCategoriesLoading = false;
  String? _error;
  String? _selectedCategoryId;
  String? _selectedDashboardCategoryId;
  
  // Search state
  String? _searchQuery;
  List<Product> _searchResults = [];
  bool _isSearching = false;
  int _searchPage = 1;
  int _searchTotalPages = 1;
  bool _hasMoreSearchResults = true;

  List<Product> get products => _products;
  List<Category> get categories => _categories;
  List<Banner> get banners => _banners;
  List<DashboardCategory> get dashboardCategories => _dashboardCategories;
  Map<String, List<Product>> get dashboardCategoryProducts => _dashboardCategoryProducts;
  Product? get selectedProduct => _selectedProduct;
  bool get isLoading => _isLoading;
  bool get bannersLoading => _bannersLoading;
  bool get dashboardCategoriesLoading => _dashboardCategoriesLoading;
  String? get error => _error;
  String? get selectedCategoryId => _selectedCategoryId;
  String? get selectedDashboardCategoryId => _selectedDashboardCategoryId;

  List<Product> get filteredProducts {
    if (_selectedCategoryId == null) {
      return _products;
    }
    return _products.where((p) => p.categoryId == _selectedCategoryId).toList();
  }
  
  String? get searchQuery => _searchQuery;
  List<Product> get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  bool get hasMoreSearchResults => _hasMoreSearchResults;

  // Track current store ID to detect store changes
  String? _currentStoreId;
  
  // Clear store-specific data when switching stores
  void clearStoreData() {
    _categories = [];
    _products = [];
    _banners = [];
    _dashboardCategories = [];
    _dashboardCategoryProducts.clear();
    _selectedCategoryId = null;
    _selectedDashboardCategoryId = null;
    _currentStoreId = null;
    notifyListeners();
  }

  Future<void> loadCategories({String? tenantId, String? storeId, bool forceReload = false}) async {
    // If store changed, clear and reload
    if (_currentStoreId != null && _currentStoreId != storeId) {
      forceReload = true;
    }
    
    // Only load if categories are empty or force reload is requested
    if (!forceReload && _categories.isNotEmpty) {
      return;
    }
    
    try {
      final response = await _apiService.get(
        AppConfig.categories,
        tenantId: tenantId,
        storeId: storeId,
      );
      if (response['success'] == true && response['categories'] != null) {
        _categories = (response['categories'] as List<dynamic>)
            .map((c) => Category.fromJson(c))
            .toList();
        _currentStoreId = storeId; // Update current store ID
        notifyListeners();
      }
    } catch (e) {
      debugPrint('❌ [ProductProvider] Load categories exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
    }
  }

  Future<void> loadProducts({String? categoryId, String? search, String? tenantId, String? storeId, int page = 1, int limit = 20}) async {
    // If store changed and not searching, clear products
    if (search == null && _currentStoreId != null && _currentStoreId != storeId) {
      _products = [];
    }
    
    // Only show loading if we don't have products already (first load)
    if (_products.isEmpty && search == null) {
      _isLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      String endpoint = AppConfig.products;
      final params = <String>[];
      if (categoryId != null) params.add('categoryId=$categoryId');
      if (search != null && search.isNotEmpty) params.add('search=${Uri.encodeComponent(search)}');
      params.add('page=$page');
      params.add('limit=$limit');
      if (params.isNotEmpty) {
        endpoint += '?${params.join('&')}';
      }

      final response = await _apiService.get(
        endpoint,
        tenantId: tenantId,
        storeId: storeId,
      );
      _isLoading = false;

      if (response['success'] == true && response['products'] != null) {
        final newProducts = (response['products'] as List<dynamic>)
            .map((p) => Product.fromJson(p))
            .toList();
        
        if (search != null && search.isNotEmpty) {
          // For search, replace results
          _searchResults = newProducts;
          if (response['pagination'] != null) {
            _searchPage = response['pagination']['page'] ?? page;
            _searchTotalPages = response['pagination']['totalPages'] ?? 1;
            _hasMoreSearchResults = _searchPage < _searchTotalPages;
          }
        } else {
          // For regular load, replace products
          _products = newProducts;
          // Update current store ID when products are loaded
          if (storeId != null) {
            _currentStoreId = storeId;
          }
        }
      } else {
        final apiError = response['error'] ?? 'Failed to load products';
        debugPrint('❌ [ProductProvider] Load products failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
      }
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [ProductProvider] Load products exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
    }
  }
  
  Future<void> searchProducts(String query, {String? tenantId, String? storeId, bool loadMore = false}) async {
    if (query.isEmpty) {
      _searchQuery = null;
      _searchResults = [];
      _isSearching = false;
      _searchPage = 1;
      notifyListeners();
      return;
    }
    
    if (loadMore && !_hasMoreSearchResults) return;
    
    _isSearching = true;
    _error = null;
    if (!loadMore) {
      _searchResults = [];
      _searchPage = 1;
    }
    _searchQuery = query;
    notifyListeners();

    try {
      final page = loadMore ? _searchPage + 1 : 1;
      String endpoint = AppConfig.products;
      final params = <String>[
        'search=${Uri.encodeComponent(query)}',
        'page=$page',
        'limit=20',
      ];
      endpoint += '?${params.join('&')}';

      final response = await _apiService.get(
        endpoint,
        tenantId: tenantId,
        storeId: storeId,
      );
      _isSearching = false;

      if (response['success'] == true && response['products'] != null) {
        final newProducts = (response['products'] as List<dynamic>)
            .map((p) => Product.fromJson(p))
            .toList();
        
        if (loadMore) {
          _searchResults.addAll(newProducts);
        } else {
          _searchResults = newProducts;
        }
        
        if (response['pagination'] != null) {
          _searchPage = response['pagination']['page'] ?? page;
          _searchTotalPages = response['pagination']['totalPages'] ?? 1;
          _hasMoreSearchResults = _searchPage < _searchTotalPages;
        }
      } else {
        final apiError = response['error'] ?? 'Failed to search products';
        debugPrint('❌ [ProductProvider] Search products failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        if (!loadMore) {
          _searchResults = [];
        }
      }
      notifyListeners();
    } catch (e) {
      _isSearching = false;
      debugPrint('❌ [ProductProvider] Search products exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      if (!loadMore) {
        _searchResults = [];
      }
      notifyListeners();
    }
  }
  
  void clearSearch() {
    _searchQuery = null;
    _searchResults = [];
    _isSearching = false;
    _searchPage = 1;
    _searchTotalPages = 1;
    _hasMoreSearchResults = true;
    notifyListeners();
  }

  Future<void> loadProductDetail(String productId, {String? tenantId, String? storeId}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _apiService.get(
        '${AppConfig.productDetail}/$productId',
        tenantId: tenantId,
        storeId: storeId,
      );
      _isLoading = false;

      if (response['success'] == true && response['product'] != null) {
        _selectedProduct = Product.fromJson(response['product']);
      } else {
        final apiError = response['error'] ?? 'Product not found';
        debugPrint('❌ [ProductProvider] Load product detail failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
      }
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [ProductProvider] Load product detail exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
    }
  }

  Future<void> setSelectedCategory(String? categoryId, {String? tenantId, String? storeId}) async {
    _selectedCategoryId = categoryId;
    notifyListeners();
    
    // Reload products with the selected category filter
    await loadProducts(
      categoryId: categoryId,
      tenantId: tenantId,
      storeId: storeId,
    );
  }

  Future<void> loadBanners({String? tenantId, String? storeId, bool forceReload = false}) async {
    // If store changed, force reload
    if (_currentStoreId != null && _currentStoreId != storeId) {
      forceReload = true;
    }
    
    // Only show loading if we don't have banners already or force reload
    if (forceReload || _banners.isEmpty) {
      _bannersLoading = true;
      notifyListeners();
    }

    try {
      final response = await _apiService.get(
        AppConfig.banners,
        requiresAuth: false,
        tenantId: tenantId,
        storeId: storeId,
      );
      _bannersLoading = false;

      if (response['success'] == true && response['banners'] != null) {
        _banners = (response['banners'] as List<dynamic>)
            .map((b) => Banner.fromJson(b))
            .toList();
      } else {
        final apiError = response['error'] ?? 'Failed to load banners';
        debugPrint('❌ [ProductProvider] Load banners failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
      }
      notifyListeners();
    } catch (e) {
      _bannersLoading = false;
      debugPrint('❌ [ProductProvider] Load banners exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
    }
  }

  Future<void> loadDashboardCategories({String? tenantId, String? storeId, bool forceReload = false}) async {
    // If store changed, force reload
    if (_currentStoreId != null && _currentStoreId != storeId) {
      forceReload = true;
    }
    
    // Don't load if tenantId or storeId is missing
    if (tenantId == null || storeId == null) {
      print('ProductProvider: Cannot load dashboard categories - tenantId or storeId is null');
      return;
    }
    
    // Only show loading if we don't have dashboard categories already or force reload
    if (forceReload || _dashboardCategories.isEmpty) {
      _dashboardCategoriesLoading = true;
      _error = null;
      notifyListeners();
    }

    try {
      final response = await _apiService.get(
        AppConfig.dashboardCategories,
        requiresAuth: false,
        tenantId: tenantId,
        storeId: storeId,
      );
      _dashboardCategoriesLoading = false;

      if (response['success'] == true && response['categories'] != null) {
        _dashboardCategories = (response['categories'] as List<dynamic>)
            .map((c) => DashboardCategory.fromJson(c))
            .toList();
        
        print('ProductProvider: Loaded ${_dashboardCategories.length} dashboard categories');
        
        // Load products for each dashboard category
        _dashboardCategoryProducts.clear();
        for (var category in _dashboardCategories) {
          await loadDashboardCategoryProducts(category.id, tenantId: tenantId, storeId: storeId);
        }
      } else {
        final apiError = response['error'] ?? 'Failed to load dashboard categories';
        debugPrint('❌ [ProductProvider] Load dashboard categories failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
      }
      notifyListeners();
    } catch (e) {
      _dashboardCategoriesLoading = false;
      debugPrint('❌ [ProductProvider] Load dashboard categories exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
    }
  }

  Future<void> loadDashboardCategoryProducts(String categoryId, {String? tenantId, String? storeId}) async {
    // Don't load if tenantId or storeId is missing
    if (tenantId == null || storeId == null) {
      print('ProductProvider: Cannot load dashboard category products - tenantId or storeId is null');
      if (_dashboardCategoryProducts[categoryId] == null) {
        _dashboardCategoryProducts[categoryId] = [];
      }
      return;
    }
    
    try {
      final response = await _apiService.get(
        '${AppConfig.dashboardCategoryProducts}/$categoryId/products',
        requiresAuth: false,
        tenantId: tenantId,
        storeId: storeId,
      );

      if (response['success'] == true && response['products'] != null) {
        final products = (response['products'] as List<dynamic>)
            .map((p) => Product.fromJson(p))
            .toList();
        _dashboardCategoryProducts[categoryId] = products;
        print('ProductProvider: Loaded ${products.length} products for dashboard category $categoryId');
        notifyListeners();
      } else {
        print('ProductProvider: Failed to load products for category $categoryId: ${response['error']}');
        if (_dashboardCategoryProducts[categoryId] == null) {
          _dashboardCategoryProducts[categoryId] = [];
        }
      }
    } catch (e) {
      print('ProductProvider: Error loading products for category $categoryId: $e');
      // Silently fail for individual category products
      if (_dashboardCategoryProducts[categoryId] == null) {
        _dashboardCategoryProducts[categoryId] = [];
      }
    }
  }

  void setSelectedDashboardCategory(String? categoryId) {
    _selectedDashboardCategoryId = categoryId;
    notifyListeners();
  }
}

class Category {
  final String id;
  final String name;
  final String? description;
  final String? image;

  Category({
    required this.id,
    required this.name,
    this.description,
    this.image,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'],
      image: json['image'],
    );
  }
}

