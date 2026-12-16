import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../providers/store_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import 'auth/login_screen.dart';
import 'home/home_screen.dart';

class TenantStoreSelectionScreen extends StatefulWidget {
  const TenantStoreSelectionScreen({super.key});

  @override
  State<TenantStoreSelectionScreen> createState() => _TenantStoreSelectionScreenState();
}

class _TenantStoreSelectionScreenState extends State<TenantStoreSelectionScreen> {
  bool _isLoading = true;
  bool _isLoadingMore = false;
  final TextEditingController _searchController = TextEditingController();
  List<StoreWithTenant> _stores = [];
  int _currentPage = 1;
  int _totalPages = 1;
  int _total = 0;
  String _currentSearch = '';
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStores();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged() {
    // Debounce search to avoid too many API calls
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      _currentSearch = _searchController.text.trim();
      _currentPage = 1;
      _loadStores(reset: true);
    });
  }

  Future<void> _loadStores({bool reset = false, bool loadMore = false}) async {
    if (loadMore && (_currentPage >= _totalPages || _isLoadingMore)) {
      return; // No more pages or already loading
    }

    final apiService = ApiService();
    
    if (reset) {
      setState(() {
        _isLoading = true;
        _stores = [];
      });
    } else if (loadMore) {
      setState(() {
        _isLoadingMore = true;
      });
    } else {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      // Build URL with search and pagination parameters
      final searchParam = _currentSearch.isNotEmpty 
          ? '&search=${Uri.encodeComponent(_currentSearch)}' 
          : '';
      final pageParam = loadMore ? _currentPage + 1 : _currentPage;
      final url = '${AppConfig.baseUrl}${AppConfig.stores}?page=$pageParam&limit=20$searchParam';
      
      final response = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
      );

      final storesResponse = jsonDecode(response.body) as Map<String, dynamic>;

      if (storesResponse['success'] == true && storesResponse['stores'] != null) {
        final storesList = (storesResponse['stores'] as List<dynamic>)
            .map((s) {
              final store = Store.fromJson(s);
              final tenantName = s['tenantName'] as String? ?? 'Unknown Tenant';
              return StoreWithTenant(store: store, tenantName: tenantName);
            })
            .toList();

        if (loadMore) {
          setState(() {
            _stores.addAll(storesList);
            _currentPage = pageParam;
            _isLoadingMore = false;
          });
        } else {
          setState(() {
            _stores = storesList;
            _currentPage = pageParam;
            _isLoading = false;
          });
        }

        // Update pagination info
        if (storesResponse['pagination'] != null) {
          final pagination = storesResponse['pagination'] as Map<String, dynamic>;
          setState(() {
            _totalPages = pagination['totalPages'] as int? ?? 1;
            _total = pagination['total'] as int? ?? 0;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _stores = [];
            _isLoading = false;
            _isLoadingMore = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading stores: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  String _formatAddress(Map<String, dynamic>? address) {
    if (address == null) return '';
    
    final parts = <String>[];
    if (address['street'] != null && address['street'].toString().isNotEmpty) {
      parts.add(address['street'].toString());
    }
    if (address['city'] != null && address['city'].toString().isNotEmpty) {
      parts.add(address['city'].toString());
    }
    if (address['state'] != null && address['state'].toString().isNotEmpty) {
      parts.add(address['state'].toString());
    }
    if (address['pincode'] != null && address['pincode'].toString().isNotEmpty) {
      parts.add(address['pincode'].toString());
    }
    
    return parts.join(', ');
  }

  Future<void> _onStoreSelected(StoreWithTenant storeWithTenant) async {
    final store = storeWithTenant.store;
    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final apiService = ApiService();
    
    if (store.tenantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Store tenant information is missing'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      // Save tenant and store IDs directly
      await apiService.saveTenantId(store.tenantId!);
      await apiService.saveStoreId(store.id);
      
      // Load tenants if not already loaded (needed for provider)
      if (storeProvider.tenants.isEmpty) {
        await storeProvider.loadTenants();
      }
      
      // Add tenant to provider's list if it doesn't exist (using info from stores API)
      final tenantExists = storeProvider.tenants.any((t) => t.id == store.tenantId);
      if (!tenantExists) {
        final tenant = Tenant(
          id: store.tenantId!,
          name: storeWithTenant.tenantName,
          status: 'active',
          storeCount: 0,
          plan: 'basic',
        );
        storeProvider.tenants.add(tenant);
      }
      
      // Select tenant in provider (now it exists in the list)
      await storeProvider.selectTenant(store.tenantId!, autoSelectStore: false);
      
      // Load stores for the tenant - this will populate the stores list
      await storeProvider.loadStores(tenantId: store.tenantId!, autoSelect: false);
      
      // Add the selected store to provider's list if it doesn't exist
      final storeExists = storeProvider.stores.any((s) => s.id == store.id);
      if (!storeExists) {
        storeProvider.stores.add(store);
      }
      
      // Select the store (now it exists in the list)
      await storeProvider.selectStore(store.id);
      
      if (mounted) {
        // Check if user is authenticated
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        await authProvider.loadUser();
        
        // Navigate to appropriate screen based on auth status
        if (authProvider.isAuthenticated) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          );
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Select Store'),
        backgroundColor: const Color(0xFFFF6B35),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6B35)),
              ),
            )
          : Column(
              children: [
                // Search Bar
                Container(
                  padding: const EdgeInsets.all(16.0),
                  color: Colors.white,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search stores by name, address, or tenant...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                              },
                            )
                          : null,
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
                        borderSide: const BorderSide(
                          color: Color(0xFFFF6B35),
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                  ),
                ),
                
                // Store List
                Expanded(
                  child: _stores.isEmpty && !_isLoading
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.store_outlined,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _currentSearch.isNotEmpty
                                    ? 'No stores found'
                                    : 'No stores available',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (_currentSearch.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Try a different search term',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          itemCount: _stores.length + (_isLoadingMore ? 1 : 0) + (_currentPage < _totalPages ? 1 : 0),
                          itemBuilder: (context, index) {
                            // Show loading indicator at the end if loading more
                            if (index == _stores.length && _isLoadingMore) {
                              return const Padding(
                                padding: EdgeInsets.all(16.0),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6B35)),
                                  ),
                                ),
                              );
                            }
                            
                            // Show load more button if there are more pages
                            if (index == _stores.length && _currentPage < _totalPages) {
                              return Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: ElevatedButton(
                                  onPressed: () => _loadStores(loadMore: true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF6B35),
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Load More'),
                                ),
                              );
                            }
                            
                            final storeWithTenant = _stores[index];
                            final store = storeWithTenant.store;
                            final tenantName = storeWithTenant.tenantName;
                            final address = _formatAddress(store.address);
                            final logoUrl = store.settings != null 
                                ? store.settings!['logo'] as String? 
                                : null;

                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: InkWell(
                                onTap: () => _onStoreSelected(storeWithTenant),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Store Image
                                      Container(
                                        width: 80,
                                        height: 80,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(8),
                                          color: Colors.grey.shade200,
                                        ),
                                        child: logoUrl != null && logoUrl.isNotEmpty
                                            ? ClipRRect(
                                                borderRadius: BorderRadius.circular(8),
                                                child: Image.network(
                                                  logoUrl,
                                                  width: 80,
                                                  height: 80,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (context, error, stackTrace) {
                                                    return Container(
                                                      color: Colors.grey.shade200,
                                                      child: const Icon(
                                                        Icons.store,
                                                        size: 40,
                                                        color: Colors.grey,
                                                      ),
                                                    );
                                                  },
                                                  loadingBuilder: (context, child, loadingProgress) {
                                                    if (loadingProgress == null) return child;
                                                    return Container(
                                                      color: Colors.grey.shade200,
                                                      child: const Icon(
                                                        Icons.store,
                                                        size: 40,
                                                        color: Colors.grey,
                                                      ),
                                                    );
                                                  },
                                                ),
                                              )
                                            : const Icon(
                                                Icons.store,
                                                size: 40,
                                                color: Colors.grey,
                                              ),
                                      ),
                                      const SizedBox(width: 16),
                                      
                                      // Store Details
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            // Store Name
                                            Text(
                                              store.name,
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF333333),
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 6),
                                            
                                            // Address
                                            if (address.isNotEmpty) ...[
                                              Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Icon(
                                                    Icons.location_on,
                                                    size: 16,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Expanded(
                                                    child: Text(
                                                      address,
                                                      style: TextStyle(
                                                        fontSize: 14,
                                                        color: Colors.grey.shade700,
                                                      ),
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                            ],
                                            
                                            // Tenant Name
                                            Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Icon(
                                                  Icons.business,
                                                  size: 16,
                                                  color: Colors.grey.shade600,
                                                ),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    tenantName,
                                                    style: TextStyle(
                                                      fontSize: 14,
                                                      color: Colors.grey.shade600,
                                                      fontWeight: FontWeight.w500,
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      
                                      // Chevron Icon
                                      const Icon(
                                        Icons.chevron_right,
                                        color: Color(0xFFFF6B35),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

// Helper class to combine Store with Tenant Name
class StoreWithTenant {
  final Store store;
  final String tenantName;

  StoreWithTenant({
    required this.store,
    required this.tenantName,
  });
}
