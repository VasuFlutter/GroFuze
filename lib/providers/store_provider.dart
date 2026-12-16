import 'package:flutter/foundation.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../utils/error_handler.dart';

class Store {
  final String id;
  final String? tenantId;
  final String name;
  final Map<String, dynamic>? address;
  final Map<String, dynamic>? contact;
  final Map<String, dynamic>? settings;
  final String status;
  final bool isDefault;

  Store({
    required this.id,
    this.tenantId,
    required this.name,
    this.address,
    this.contact,
    this.settings,
    required this.status,
    required this.isDefault,
  });

  factory Store.fromJson(Map<String, dynamic> json) {
    return Store(
      id: json['id'] ?? '',
      tenantId: json['tenantId'],
      name: json['name'] ?? '',
      address: json['address'],
      contact: json['contact'],
      settings: json['settings'],
      status: json['status'] ?? 'active',
      isDefault: json['isDefault'] ?? false,
    );
  }
}

class Tenant {
  final String id;
  final String name;
  final String? subdomain;
  final String status;
  final Map<String, dynamic>? branding;
  final Map<String, dynamic>? payment;
  final Map<String, dynamic>? features;
  final Map<String, dynamic>? limits;
  final int storeCount;
  final String plan;

  Tenant({
    required this.id,
    required this.name,
    this.subdomain,
    required this.status,
    this.branding,
    this.payment,
    this.features,
    this.limits,
    required this.storeCount,
    required this.plan,
  });

  factory Tenant.fromJson(Map<String, dynamic> json) {
    return Tenant(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      subdomain: json['subdomain'],
      status: json['status'] ?? 'active',
      branding: json['branding'],
      payment: json['payment'],
      features: json['features'],
      limits: json['limits'],
      storeCount: json['storeCount'] ?? 0,
      plan: json['plan'] ?? 'basic',
    );
  }
}

class StoreProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<Tenant> _tenants = [];
  List<Store> _stores = [];
  Tenant? _selectedTenant;
  Store? _selectedStore;
  bool _isLoading = false;
  String? _error;

  List<Tenant> get tenants => _tenants;
  List<Store> get stores => _stores;
  Tenant? get selectedTenant => _selectedTenant;
  Store? get selectedStore => _selectedStore;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadTenants() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _apiService.get(AppConfig.tenants);
      _isLoading = false;

      if (response['success'] == true && response['tenants'] != null) {
        final tenantsList = (response['tenants'] as List<dynamic>)
            .map((t) => Tenant.fromJson(t))
            .toList();
        
        // Remove duplicates by tenant ID
        final uniqueTenants = <String, Tenant>{};
        for (var tenant in tenantsList) {
          uniqueTenants[tenant.id] = tenant;
        }
        _tenants = uniqueTenants.values.toList();
        
        // Don't auto-select tenant here to avoid recursion in initialize()
      } else {
        final apiError = response['error'] ?? 'Failed to load tenants';
        debugPrint('❌ [StoreProvider] Load tenants failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        _tenants = []; // Clear tenants on error
      }
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [StoreProvider] Load tenants exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      _tenants = []; // Clear tenants on error
      notifyListeners();
    }
  }

  Future<void> loadStores({String? tenantId, bool autoSelect = true}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final effectiveTenantId = tenantId ?? _selectedTenant?.id;
      if (effectiveTenantId == null) {
        _isLoading = false;
        _stores = [];
        notifyListeners();
        return;
      }

      // Pass tenantId explicitly to override any stored value
      final response = await _apiService.get(
        AppConfig.stores,
        tenantId: effectiveTenantId,
        storeId: null, // Explicitly set to null to prevent using stored storeId
      );
      _isLoading = false;

      if (response['success'] == true && response['stores'] != null) {
        // Clear existing stores first
        _stores = [];
        
        final storesList = (response['stores'] as List<dynamic>)
            .map((s) => Store.fromJson(s))
            .toList();
        
        // Remove duplicates by store ID
        final uniqueStores = <String, Store>{};
        for (var store in storesList) {
          if (store.id.isNotEmpty) {
            uniqueStores[store.id] = store;
          }
        }
        _stores = uniqueStores.values.toList();
        
        // Auto-select first store if none selected and autoSelect is true
        if (autoSelect && _selectedStore == null && _stores.isNotEmpty) {
          // Don't call selectStore here to avoid recursion, just set it directly
          _selectedStore = _stores.first;
          await _apiService.saveStoreId(_stores.first.id);
        }
      } else {
        final apiError = response['error'] ?? 'Failed to load stores';
        debugPrint('❌ [StoreProvider] Load stores failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        _stores = []; // Clear stores on error
      }
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [StoreProvider] Load stores exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      _stores = []; // Clear stores on error
      notifyListeners();
    }
  }

  Future<void> selectTenant(String tenantId, {bool autoSelectStore = false}) async {
    // Clear stores first to prevent duplicates
    _stores = [];
    _selectedStore = null;
    
    // Find tenant or create a placeholder if not found
    Tenant? tenant = _tenants.firstWhere(
      (t) => t.id == tenantId,
      orElse: () => Tenant(
        id: tenantId,
        name: 'Unknown Tenant',
        status: 'active',
        storeCount: 0,
        plan: 'basic',
      ),
    );
    
    _selectedTenant = tenant;
    await _apiService.saveTenantId(tenantId);
    
    // Load stores for this tenant (without auto-selecting store)
    await loadStores(tenantId: tenantId, autoSelect: autoSelectStore);
    
    notifyListeners();
  }

  // Get store by ID (searches in loaded stores)
  Store? getStoreById(String? storeId) {
    if (storeId == null) return null;
    try {
      return _stores.firstWhere((s) => s.id == storeId);
    } catch (e) {
      return null;
    }
  }

  Future<void> selectStore(String storeId) async {
    // Find store or throw error if not found
    final store = _stores.firstWhere(
      (s) => s.id == storeId,
      orElse: () => throw Exception('Store with ID $storeId not found in loaded stores'),
    );
    
    _selectedStore = store;
    await _apiService.saveStoreId(storeId);
    
    // Also save tenantId from the store if available
    if (store.tenantId != null) {
      await _apiService.saveTenantId(store.tenantId!);
      // Update selected tenant if needed
      if (_selectedTenant?.id != store.tenantId) {
        final tenant = _tenants.firstWhere(
          (t) => t.id == store.tenantId,
          orElse: () => Tenant(
            id: store.tenantId!,
            name: 'Unknown Tenant',
            status: 'active',
            storeCount: 0,
            plan: 'basic',
          ),
        );
        _selectedTenant = tenant;
      }
    }
    
    notifyListeners();
  }

  Future<void> selectStoreDirectly(Store store) async {
    // Add store to list if not already present
    if (!_stores.any((s) => s.id == store.id)) {
      _stores.add(store);
    }
    
    _selectedStore = store;
    await _apiService.saveStoreId(store.id);
    
    // Also save tenantId from the store if available
    if (store.tenantId != null) {
      await _apiService.saveTenantId(store.tenantId!);
      // Update selected tenant if needed
      if (_selectedTenant?.id != store.tenantId) {
        // Check if tenant exists in list
        Tenant? tenant = _tenants.firstWhere(
          (t) => t.id == store.tenantId,
          orElse: () => Tenant(
            id: store.tenantId!,
            name: 'Unknown Tenant',
            status: 'active',
            storeCount: 0,
            plan: 'basic',
          ),
        );
        // Add tenant to list if not present
        if (!_tenants.any((t) => t.id == tenant.id)) {
          _tenants.add(tenant);
        }
        _selectedTenant = tenant;
      }
    }
    
    notifyListeners();
  }

  Future<void> clearStoreSelection() async {
    _selectedStore = null;
    await _apiService.saveStoreId(null);
    notifyListeners();
  }

  Future<void> initialize() async {
    // Load saved tenant/store from storage
    final savedTenantId = await _apiService.getTenantId();
    final savedStoreId = await _apiService.getStoreId();
    
    // Clear existing selections
    _stores = [];
    _selectedStore = null;
    _selectedTenant = null;
    
    // Load tenants first (without auto-selecting)
    await loadTenants();
    
    // If we have a saved tenant, select it
    if (savedTenantId != null && _tenants.isNotEmpty) {
      try {
        final tenantExists = _tenants.any((t) => t.id == savedTenantId);
        if (tenantExists) {
          // Select tenant without auto-selecting store
          _selectedTenant = _tenants.firstWhere((t) => t.id == savedTenantId);
          await _apiService.saveTenantId(savedTenantId);
          
          // Load stores for this tenant without auto-selecting
          await loadStores(tenantId: savedTenantId, autoSelect: false);
          
          // If we have a saved store, try to select it
          if (savedStoreId != null && _stores.isNotEmpty) {
            try {
              final storeExists = _stores.any((s) => s.id == savedStoreId);
              if (storeExists) {
                await selectStore(savedStoreId);
              } else if (_stores.isNotEmpty) {
                // Saved store doesn't exist, select first available
                await selectStore(_stores.first.id);
              }
            } catch (e) {
              // Store not found, select first available
              if (_stores.isNotEmpty) {
                await selectStore(_stores.first.id);
              }
            }
          } else if (_stores.isNotEmpty) {
            // No saved store, select first available
            await selectStore(_stores.first.id);
          }
        }
      } catch (e) {
        // Tenant not found, continue with default
        if (_tenants.isNotEmpty) {
          await selectTenant(_tenants.first.id);
        }
      }
    } else if (_tenants.isNotEmpty) {
      // No saved tenant, select first available
      await selectTenant(_tenants.first.id);
    }
  }
}

