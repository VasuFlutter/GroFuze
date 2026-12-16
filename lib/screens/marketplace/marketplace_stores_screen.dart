import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shimmer/shimmer.dart';
import '../../providers/store_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/address_provider.dart';
import '../../models/address_model.dart';
import '../../services/api_service.dart';
import '../../services/location_service.dart';
import '../../services/mapbox_geocoding_service.dart';
import '../../utils/app_config.dart';
import '../../utils/location_cache.dart';
import '../../utils/error_handler.dart';
import '../home/home_screen.dart';
import '../auth/login_screen.dart';
import '../notifications/notifications_screen.dart';
import '../addresses/addresses_screen.dart';

class MarketplaceStoresScreen extends StatefulWidget {
  const MarketplaceStoresScreen({super.key});

  @override
  State<MarketplaceStoresScreen> createState() => _MarketplaceStoresScreenState();
}

class _MarketplaceStoresScreenState extends State<MarketplaceStoresScreen> {
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isSearching = false; // Track if we're searching (not initial load)
  final TextEditingController _searchController = TextEditingController();
  List<StoreWithTenant> _stores = [];
  int _currentPage = 1;
  int _totalPages = 1;
  int _total = 0;
  String _currentSearch = '';
  Timer? _searchDebounce;
  final LocationService _locationService = LocationService();
  double? _userLatitude;
  double? _userLongitude;
  bool _locationPermissionRequested = false;
  String? _locationError;
  Address? _selectedAddress;
  Address? _currentLocationAddress; // Temporary address from current location
  bool _loadingCurrentLocation = false;
  String? _selectedStoreType;
  bool _showFilters = false;
  Set<String> _favoriteStores = {}; // Track favorite stores

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _getUserLocation();
      _loadDefaultAddress();
    });
  }

  Future<void> _getUserLocation() async {
    if (_locationPermissionRequested) return;
    _locationPermissionRequested = true;

    // Check cache first
    final cachedLocation = await LocationCache.getCachedLocation();
    if (cachedLocation != null) {
      setState(() {
        _userLatitude = cachedLocation['latitude'];
        _userLongitude = cachedLocation['longitude'];
        _locationError = null;
      });
      _loadStores();
      return;
    }

    try {
      // Try to get current location
      final position = await _locationService.getCurrentLocation();
      setState(() {
        _userLatitude = position.latitude;
        _userLongitude = position.longitude;
        _locationError = null;
      });
      // Save to cache
      await LocationCache.saveLocation(position.latitude, position.longitude);
      // Load stores with location
      _loadStores();
    } catch (e) {
      // If location permission denied, try to use saved address
      setState(() {
        _locationError = e.toString();
      });
      
      // Try to get location from saved address
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.isAuthenticated) {
        try {
          final storeProvider = Provider.of<StoreProvider>(context, listen: false);
          final tenantId = storeProvider.selectedTenant?.id;
          final storeId = storeProvider.selectedStore?.id;
          
          final addressProvider = Provider.of<AddressProvider>(context, listen: false);
          await addressProvider.loadAddresses(tenantId: tenantId, storeId: storeId);
          
          final defaultAddress = addressProvider.addresses.firstWhere(
            (addr) => addr.isDefault,
            orElse: () => addressProvider.addresses.isNotEmpty 
                ? addressProvider.addresses.first 
                : Address(
                    id: '',
                    label: '',
                    address: '',
                    city: '',
                    zipCode: '',
                  ),
          );
          
          if (defaultAddress.latitude != null && defaultAddress.longitude != null) {
            setState(() {
              _userLatitude = defaultAddress.latitude;
              _userLongitude = defaultAddress.longitude;
              _selectedAddress = defaultAddress;
            });
            // Save to cache
            await LocationCache.saveLocation(defaultAddress.latitude!, defaultAddress.longitude!);
            await LocationCache.saveAddress({
              'id': defaultAddress.id,
              'label': defaultAddress.label,
              'address': defaultAddress.address,
              'city': defaultAddress.city,
              'zipCode': defaultAddress.zipCode,
              'latitude': defaultAddress.latitude,
              'longitude': defaultAddress.longitude,
              'isDefault': defaultAddress.isDefault,
            });
            _loadStores();
            return;
          }
        } catch (e) {
          print('Error loading address: $e');
        }
      }
      
      // If no location available, load stores without location
      _loadStores();
    }
  }

  Future<void> _loadDefaultAddress() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (authProvider.isAuthenticated) {
      // Check cache first
      final cachedAddress = await LocationCache.getCachedAddress();
      if (cachedAddress != null) {
        setState(() {
          _selectedAddress = Address(
            id: cachedAddress['id'] ?? '',
            label: cachedAddress['label'] ?? '',
            address: cachedAddress['address'] ?? '',
            city: cachedAddress['city'] ?? '',
            zipCode: cachedAddress['zipCode'] ?? '',
            latitude: cachedAddress['latitude'],
            longitude: cachedAddress['longitude'],
            isDefault: cachedAddress['isDefault'] ?? false,
          );
        });
        // Also update location if available
        if (cachedAddress['latitude'] != null && cachedAddress['longitude'] != null) {
          setState(() {
            _userLatitude = cachedAddress['latitude'];
            _userLongitude = cachedAddress['longitude'];
          });
        }
        return;
      }

      try {
        final storeProvider = Provider.of<StoreProvider>(context, listen: false);
        final tenantId = storeProvider.selectedTenant?.id;
        final storeId = storeProvider.selectedStore?.id;
        
        final addressProvider = Provider.of<AddressProvider>(context, listen: false);
        await addressProvider.loadAddresses(tenantId: tenantId, storeId: storeId);
        
        // Find default address
        final defaultAddress = addressProvider.addresses.firstWhere(
          (addr) => addr.isDefault,
          orElse: () => addressProvider.addresses.isNotEmpty 
              ? addressProvider.addresses.first 
              : Address(
                  id: '',
                  label: '',
                  address: '',
                  city: '',
                  zipCode: '',
                ),
        );
        
        if (defaultAddress.id.isNotEmpty) {
          setState(() {
            _selectedAddress = defaultAddress;
          });
          // Save to cache
          await LocationCache.saveAddress({
            'id': defaultAddress.id,
            'label': defaultAddress.label,
            'address': defaultAddress.address,
            'city': defaultAddress.city,
            'zipCode': defaultAddress.zipCode,
            'latitude': defaultAddress.latitude,
            'longitude': defaultAddress.longitude,
            'isDefault': defaultAddress.isDefault,
          });
          // Also save location if available
          if (defaultAddress.latitude != null && defaultAddress.longitude != null) {
            await LocationCache.saveLocation(defaultAddress.latitude!, defaultAddress.longitude!);
          }
        } else {
          // No saved addresses - get current location and create temporary address
          _loadCurrentLocationAddress();
        }
      } catch (e) {
        print('Error loading default address: $e');
        // If error loading addresses, try to get current location
        _loadCurrentLocationAddress();
      }
    } else {
      // Not authenticated - get current location
      _loadCurrentLocationAddress();
    }
  }
  
  Future<void> _loadCurrentLocationAddress() async {
    if (_loadingCurrentLocation) return;
    
    setState(() {
      _loadingCurrentLocation = true;
    });
    
    try {
      // Get current location
      final position = await _locationService.getCurrentLocation();
      
      // Reverse geocode to get address
      final place = await MapboxGeocodingService.reverseGeocode(
        position.latitude,
        position.longitude,
      );
      
      if (place != null && mounted) {
        // Extract address parts from fullAddress
        String addressLine = place.fullAddress.isNotEmpty 
            ? place.fullAddress 
            : (place.name.isNotEmpty ? place.name : '${place.latitude.toStringAsFixed(6)}, ${place.longitude.toStringAsFixed(6)}');
        
        // Try to extract city from fullAddress if city is not available
        String cityName = place.city ?? '';
        if (cityName.isEmpty && place.fullAddress.isNotEmpty) {
          final parts = place.fullAddress.split(',');
          if (parts.length > 1) {
            cityName = parts[parts.length - 2].trim();
          }
        }
        
        setState(() {
          _currentLocationAddress = Address(
            id: 'current_location', // Temporary ID
            label: 'Current Location',
            address: addressLine,
            city: cityName,
            zipCode: place.zipCode ?? '',
            isDefault: false,
            latitude: position.latitude,
            longitude: position.longitude,
          );
          _loadingCurrentLocation = false;
          
          // Also update user location for store loading
          _userLatitude = position.latitude;
          _userLongitude = position.longitude;
        });
        
        // Save location to cache
        await LocationCache.saveLocation(position.latitude, position.longitude);
        
        // Load stores with current location
        _loadStores();
      } else if (mounted) {
        setState(() {
          _loadingCurrentLocation = false;
        });
      }
    } catch (e) {
      debugPrint('❌ [MarketplaceStoresScreen] Failed to load current location: $e');
      if (mounted) {
        setState(() {
          _loadingCurrentLocation = false;
        });
      }
    }
  }

  void _onSearchChanged() {
    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
    
    // Show search indicator immediately
    if (_searchController.text != _currentSearch && _searchController.text.isNotEmpty) {
      setState(() {
        _isSearching = true;
      });
    }
    
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (_searchController.text != _currentSearch) {
        setState(() {
          _currentSearch = _searchController.text;
          _currentPage = 1;
          _isSearching = true;
        });
        _loadStores();
      } else if (_searchController.text.isEmpty && _currentSearch.isNotEmpty) {
        // Clear search
        setState(() {
          _currentSearch = '';
          _currentPage = 1;
          _isSearching = false;
        });
        _loadStores();
      } else {
        setState(() {
          _isSearching = false;
        });
      }
    });
  }

  Future<void> _loadStores({bool loadMore = false, bool reset = false}) async {
    if (reset) {
      setState(() {
        _isLoading = true;
        _currentPage = 1;
        _stores = [];
      });
    } else if (loadMore) {
      if (_currentPage >= _totalPages) return;
      setState(() {
        _isLoadingMore = true;
        _currentPage++;
      });
    } else {
      setState(() {
        _isLoading = true;
        _currentPage = 1;
      });
    }

    try {
      final apiService = ApiService();
      
      // Build query parameters
      final queryParams = <String, String>{
        'page': _currentPage.toString(),
        'limit': '20',
      };
      
      if (_userLatitude != null && _userLongitude != null) {
        queryParams['latitude'] = _userLatitude!.toString();
        queryParams['longitude'] = _userLongitude!.toString();
      }
      
      if (_currentSearch.isNotEmpty) {
        queryParams['search'] = _currentSearch;
      }
      
      // Add distance filter if "Under 3km" is selected
      if (_selectedStoreType == 'under_3km' && _userLatitude != null && _userLongitude != null) {
        queryParams['maxDistance'] = '3';
        queryParams['sortBy'] = 'distance';
        // Don't add storeType for distance filter
      } else {
        // Add store type filter only for actual store types (food, grocery, bakery)
        if (_selectedStoreType != null && _selectedStoreType!.isNotEmpty && _selectedStoreType != 'all') {
          queryParams['storeType'] = _selectedStoreType!;
        }
        queryParams['sortBy'] = 'relevance';
      }
      
      // Build endpoint with query parameters
      final queryString = Uri(queryParameters: queryParams).query;
      final endpoint = '/marketplace/stores?$queryString';
      
      print('🔍 Loading stores from: ${AppConfig.baseUrl}$endpoint'); // Debug log
      
      // Pass null for tenantId and storeId to prevent ApiService from adding them
      final response = await apiService.get(
        endpoint,
        requiresAuth: false,
        tenantId: null,
        storeId: null,
      );

      if (loadMore) {
        setState(() {
          _isLoadingMore = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }

      if (response['success'] == true && response['stores'] != null) {
        print('✅ Found ${response['stores'].length} stores'); // Debug log
        
        setState(() {
          _isSearching = false; // Clear search indicator
        });
        
        final storesList = (response['stores'] as List<dynamic>)
            .map((s) {
              final store = Store.fromJson(s);
              final tenantName = s['tenantName'] as String? ?? 'Unknown Tenant';
              final distance = s['distance'] != null ? (s['distance'] as num).toDouble() : null;
              final featuredProducts = s['featuredProducts'] as List<dynamic>? ?? [];
              final dashboardCategoryName = s['dashboardCategoryName'] as String?;
              final rating = s['rating'] as Map<String, dynamic>?;
              final averageRating = rating != null ? (rating['average'] as num?)?.toDouble() ?? 0.0 : 0.0;
              final totalReviews = rating != null ? (rating['totalReviews'] as int?) ?? 0 : 0;
              final storeType = s['storeType'] as String?;
              return StoreWithTenant(
                store: store, 
                tenantName: tenantName,
                distance: distance,
                featuredProducts: featuredProducts.map((p) => <String, dynamic>{
                  'id': p['id'],
                  'name': p['name'] ?? 'Product',
                  'image': p['image'],
                  'price': p['price'] ?? 0.0,
                }).toList(),
                dashboardCategoryName: dashboardCategoryName,
                averageRating: averageRating,
                totalReviews: totalReviews,
                storeType: storeType,
              );
            })
            .toList();

        setState(() {
          if (loadMore) {
            _stores.addAll(storesList);
          } else {
            _stores = storesList;
          }
          
          if (response['pagination'] != null) {
            _totalPages = response['pagination']['totalPages'] ?? 1;
            _total = response['pagination']['total'] ?? 0;
          }
        });
      } else {
        if (!loadMore) {
          setState(() {
            _stores = [];
          });
        }
        final apiError = response['error'] ?? 'Failed to load stores';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ErrorHandler.getUserFriendlyError(apiError)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (loadMore) {
        setState(() {
          _isLoadingMore = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
      
      if (!loadMore) {
        setState(() {
          _stores = [];
        });
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorHandler.getUserFriendlyError(e)),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _onStoreSelected(StoreWithTenant storeWithTenant) async {
    try {
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      
      // Simply switch stores - don't clear cart here
      // Cart will be cleared only when user tries to add/remove products from different store
      // Use selectStoreDirectly to handle marketplace stores that aren't in the provider's list
      await storeProvider.selectStoreDirectly(storeWithTenant.store);
      
      // Reload products for the selected store
      final tenantId = storeProvider.selectedTenant?.id;
      final storeId = storeProvider.selectedStore?.id;
      
      // The HomeScreen will automatically show ProductsScreen when store is selected via Consumer
      // No need to navigate - the Consumer in HomeScreen will rebuild
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error selecting store: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _formatAddress(Map<String, dynamic>? address) {
    if (address == null) return '';
    final parts = <String>[];
    if (address['street'] != null) parts.add(address['street']);
    if (address['city'] != null) parts.add(address['city']);
    if (address['state'] != null) parts.add(address['state']);
    if (address['zipCode'] != null) parts.add(address['zipCode']);
    return parts.join(', ');
  }

  String _formatDistance(double distanceKm) {
    if (distanceKm < 1) {
      return '${(distanceKm * 1000).round()}m';
    }
    return '${distanceKm.toStringAsFixed(1)}km';
  }

  String _getStoreTypeDisplay(String? storeType) {
    if (storeType == null) return '';
    switch (storeType.toLowerCase()) {
      case 'food':
        return 'Food';
      case 'grocery':
        return 'Groceries';
      case 'bakery':
        return 'Bakery';
      default:
        return storeType;
    }
  }

  String _getStoreTypeEmoji(String? storeType) {
    if (storeType == null) return '';
    switch (storeType.toLowerCase()) {
      case 'food':
        return '🍔';
      case 'grocery':
        return '🍎';
      case 'bakery':
        return '🥐';
      default:
        return '';
    }
  }

  void _toggleFavorite(String storeId) {
    setState(() {
      if (_favoriteStores.contains(storeId)) {
        _favoriteStores.remove(storeId);
      } else {
        _favoriteStores.add(storeId);
      }
    });
  }

  String _estimateDeliveryTime(double? distanceKm) {
    if (distanceKm == null) return '20-30 min';
    if (distanceKm < 1) return '10-15 min';
    if (distanceKm < 2) return '15-20 min';
    if (distanceKm < 3) return '20-30 min';
    return '30-45 min';
  }

  String _getCurrencySymbol(String? currencyCode) {
    if (currencyCode == null) return '₹'; // Default to INR
    switch (currencyCode.toUpperCase()) {
      case 'INR':
        return '₹';
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'JPY':
        return '¥';
      case 'AUD':
        return 'A\$';
      case 'CAD':
        return 'C\$';
      default:
        return currencyCode; // Return code if symbol not found
    }
  }

  Future<void> _showAddressSelector() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (!authProvider.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login to select an address'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
    final tenantId = storeProvider.selectedTenant?.id;
    final storeId = storeProvider.selectedStore?.id;
    
    final addressProvider = Provider.of<AddressProvider>(context, listen: false);
    
    // Load addresses if not already loaded
    if (addressProvider.addresses.isEmpty) {
      await addressProvider.loadAddresses(tenantId: tenantId, storeId: storeId);
    }

    // If no saved addresses but we have current location, navigate to addresses screen
    if (addressProvider.addresses.isEmpty && _currentLocationAddress != null) {
      Navigator.pop(context); // Close the bottom sheet if open
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const AddressesScreen(),
        ),
      );
      return;
    }
    
    if (addressProvider.addresses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No addresses found. Please add an address first.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final selectedAddress = await showModalBottomSheet<Address>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.grey.shade200),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Select Delivery Address',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF181311),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: addressProvider.addresses.length,
                itemBuilder: (context, index) {
                  final address = addressProvider.addresses[index];
                  final isSelected = _selectedAddress?.id == address.id;
                  
                  return InkWell(
                    onTap: () => Navigator.pop(context, address),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.orange.shade50 : Colors.white,
                        border: Border(
                          bottom: BorderSide(color: Colors.grey.shade200),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                            color: isSelected ? const Color(0xFFFF6B35) : Colors.grey,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (address.label.isNotEmpty)
                                  Text(
                                    address.label,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF181311),
                                    ),
                                  ),
                                if (address.label.isNotEmpty) const SizedBox(height: 4),
                                Text(
                                  address.fullAddress,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            const Icon(
                              Icons.check_circle,
                              color: Color(0xFFFF6B35),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );

    if (selectedAddress != null && selectedAddress.id != _selectedAddress?.id) {
      // Update selected address and location
      setState(() {
        _selectedAddress = selectedAddress;
        if (selectedAddress.latitude != null && selectedAddress.longitude != null) {
          _userLatitude = selectedAddress.latitude;
          _userLongitude = selectedAddress.longitude;
        }
      });
      
      // Save to cache
      if (selectedAddress.latitude != null && selectedAddress.longitude != null) {
        await LocationCache.saveLocation(selectedAddress.latitude!, selectedAddress.longitude!);
      }
      await LocationCache.saveAddress({
        'id': selectedAddress.id,
        'label': selectedAddress.label,
        'address': selectedAddress.address,
        'city': selectedAddress.city,
        'zipCode': selectedAddress.zipCode,
        'latitude': selectedAddress.latitude,
        'longitude': selectedAddress.longitude,
        'isDefault': selectedAddress.isDefault,
      });
      
      // Reload stores with new location
      _loadStores(reset: true);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final storeProvider = Provider.of<StoreProvider>(context);
    final selectedStore = storeProvider.selectedStore;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F2F0),
      body: SafeArea(
        top: true,
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // Top Header with Address Selector and Notifications
            SliverToBoxAdapter(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Address Selector
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              // TODO: Show address picker
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'DELIVERING TO',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFFF6B35),
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                InkWell(
                                  onTap: () {
                                    // If no saved addresses, navigate to addresses screen
                                    final authProvider = Provider.of<AuthProvider>(context, listen: false);
                                    if (authProvider.isAuthenticated) {
                                      final addressProvider = Provider.of<AddressProvider>(context, listen: false);
                                      if (addressProvider.addresses.isEmpty && _currentLocationAddress != null) {
                                        // Navigate to addresses screen to add address
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => const AddressesScreen(),
                                          ),
                                        );
                                      } else {
                                        // Show address selector
                                        _showAddressSelector();
                                      }
                                    } else {
                                      // Not authenticated - show address selector anyway (will prompt login)
                                      _showAddressSelector();
                                    }
                                  },
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _selectedAddress != null
                                              ? (_selectedAddress!.label.isNotEmpty 
                                                  ? '${_selectedAddress!.label} - ${_selectedAddress!.fullAddress}'
                                                  : _selectedAddress!.fullAddress)
                                              : _currentLocationAddress != null
                                                  ? (_currentLocationAddress!.label.isNotEmpty 
                                                      ? '${_currentLocationAddress!.label} - ${_currentLocationAddress!.fullAddress}'
                                                      : _currentLocationAddress!.fullAddress)
                                                  : _loadingCurrentLocation
                                                      ? 'Getting your location...'
                                                      : 'Select address',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: const Color(0xFF181311),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const Icon(
                                        Icons.expand_more,
                                        color: Color(0xFFFF6B35),
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Notifications Button
                        InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const NotificationsScreen(),
                              ),
                            );
                          },
                          child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.transparent,
                          ),
                          child: Stack(
                            children: [
                              const Icon(
                                Icons.notifications_outlined,
                                color: Color(0xFF181311),
                                size: 24,
                              ),
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF6B35),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                // Search Bar with Filter Button
                SliverToBoxAdapter(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F2F0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(left: 16),
                            child: Icon(
                              Icons.search,
                              color: Colors.grey,
                              size: 20,
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              decoration: InputDecoration(
                                hintText: 'Search food, groceries, etc...',
                                hintStyle: GoogleFonts.plusJakartaSans(
                                  fontSize: 16,
                                  color: Colors.grey.shade500,
                                ),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                                suffixIcon: _isSearching
                                    ? const Padding(
                                        padding: EdgeInsets.all(12.0),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6B35)),
                                          ),
                                        ),
                                      )
                                    : _searchController.text.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.clear, size: 20, color: Colors.grey),
                                            onPressed: () {
                                              _searchController.clear();
                                              setState(() {
                                                _isSearching = false;
                                                _currentSearch = '';
                                                _currentPage = 1;
                                              });
                                              _loadStores();
                                            },
                                          )
                                        : null,
                              ),
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFF181311),
                              ),
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.05),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.tune,
                              color: Color(0xFF181311),
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                
                // Filter Chips
                SliverToBoxAdapter(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    height: 64,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _buildFilterChip('All', 'all', Icons.apps),
                        const SizedBox(width: 12),
                        _buildFilterChip('Food', 'food', null, emoji: '🍔'),
                        const SizedBox(width: 12),
                        _buildFilterChip('Groceries', 'grocery', null, emoji: '🍎'),
                        const SizedBox(width: 12),
                        _buildFilterChip('Bakery', 'bakery', null, emoji: '🥐'),
                        const SizedBox(width: 12),
                        _buildFilterChip('Under 3km', 'under_3km', Icons.near_me),
                      ],
                    ),
                  ),
                ),
                
                // Section Header
                SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Popular Near You',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF181311),
                          ),
                        ),
                        TextButton(
                          onPressed: () {},
                          child: Text(
                            'See all',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                // Store Cards
                if (_isLoading && !_isSearching)
                  // Show shimmer placeholders on initial load
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildShimmerStoreCard(),
                      childCount: 5, // Show 5 shimmer cards
                    ),
                  )
                else if (_stores.isEmpty && !_isLoading && !_isSearching)
                  SliverFillRemaining(
                    child: Center(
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
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 18,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          if (_currentSearch.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Try a different search term',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else if (_isSearching && _stores.isEmpty)
                  // Show shimmer placeholders while searching
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildShimmerStoreCard(),
                      childCount: 3, // Show 3 shimmer cards while searching
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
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
                        return _buildStoreCard(storeWithTenant, selectedStore?.id == storeWithTenant.store.id);
                      },
                      childCount: _stores.length + (_isLoadingMore ? 1 : 0) + (_currentPage < _totalPages ? 1 : 0),
                    ),
                  ),
              ],
            ),
        ),
    );
  }

  Widget _buildFilterChip(String label, String value, IconData? icon, {String? emoji}) {
    final isSelected = _selectedStoreType == value || (value == 'all' && _selectedStoreType == null);
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedStoreType = value == 'all' ? null : value;
          _currentPage = 1;
        });
        _loadStores();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFF6B35) : Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: isSelected ? null : Border.all(color: Colors.grey.shade200, width: 1.5),
          boxShadow: isSelected ? [
            BoxShadow(
              color: const Color(0xFFFF6B35).withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ] : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (emoji != null)
              Text(
                emoji,
                style: const TextStyle(fontSize: 16),
              )
            else if (icon != null)
              Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : Colors.grey.shade600,
              ),
            if (emoji != null || icon != null) const SizedBox(width: 12),
            Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? Colors.white : const Color(0xFF181311),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoreCard(StoreWithTenant storeWithTenant, bool isSelected) {
    final store = storeWithTenant.store;
    // Use banner instead of logo for hero image
    final bannerUrl = store.settings != null 
        ? store.settings!['banner'] as String? 
        : null;
    // Fallback to logo if banner is not available
    final logoUrl = store.settings != null 
        ? store.settings!['logo'] as String? 
        : null;
    final imageUrl = bannerUrl ?? logoUrl;
    // Get currency symbol from store settings
    final currencyCode = store.settings != null 
        ? store.settings!['currency'] as String? 
        : 'INR';
    final currencySymbol = _getCurrencySymbol(currencyCode);
    // Get storeType from the raw JSON data if available, or from settings
    final storeType = storeWithTenant.storeType ?? '';
    final isFavorite = _favoriteStores.contains(store.id);
    final deliveryTime = _estimateDeliveryTime(storeWithTenant.distance);
    
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _onStoreSelected(storeWithTenant),
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero Image
            Stack(
              children: [
                Container(
                  height: 176,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade200,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                    border: Border.all(
                      color: Colors.grey.shade300,
                      width: 1,
                    ),
                  ),
                  child: imageUrl != null && imageUrl.isNotEmpty
                      ? ClipRRect(
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                          ),
                          child: Image.network(
                            imageUrl,
                            height: 176,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade200,
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                    width: 1,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.store,
                                  size: 64,
                                  color: Colors.grey,
                                ),
                              );
                            },
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            color: Colors.grey.shade200,
                            border: Border.all(
                              color: Colors.grey.shade300,
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.store,
                            size: 64,
                            color: Colors.grey,
                          ),
                        ),
                ),
                // Favorite Button
                Positioned(
                  top: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: () => _toggleFavorite(store.id),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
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
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                        color: isFavorite ? Colors.red : Colors.grey.shade600,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                // Delivery Time and Distance Badge
                if (storeWithTenant.distance != null)
                  Positioned(
                    bottom: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(8),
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
                          Text(
                            deliveryTime,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF181311),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '• ${_formatDistance(storeWithTenant.distance!)}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            
            // Card Body
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Store Info
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              store.name,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF181311),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_getStoreTypeDisplay(storeType)} • ${storeWithTenant.tenantName}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Rating Badge
                      if (storeWithTenant.averageRating > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                storeWithTenant.averageRating.toStringAsFixed(1),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade700,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.star,
                                size: 14,
                                color: Colors.green.shade700,
                              ),
                              if (storeWithTenant.totalReviews > 0) ...[
                                const SizedBox(width: 2),
                                Text(
                                  '(${storeWithTenant.totalReviews}+)',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10,
                                    color: Colors.green.shade700.withOpacity(0.8),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                  
                  // Product Strip Divider
                  if (storeWithTenant.featuredProducts.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Divider(
                      height: 1,
                      color: Colors.grey.shade200,
                    ),
                    const SizedBox(height: 12),
                    
                    // Category Name
                    if (storeWithTenant.dashboardCategoryName != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 12),
                        child: Text(
                          storeWithTenant.dashboardCategoryName!.toUpperCase(),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade400,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    
                    // Horizontal Product Strip
                    SizedBox(
                      height: 140,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: storeWithTenant.featuredProducts.length,
                        itemBuilder: (context, productIndex) {
                          final product = storeWithTenant.featuredProducts[productIndex];
                          return Container(
                            width: 84,
                            margin: EdgeInsets.only(right: productIndex < storeWithTenant.featuredProducts.length - 1 ? 12 : 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Product Image
                                Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: product['image'] != null && product['image'].toString().isNotEmpty
                                      ? ClipRRect(
                                          borderRadius: BorderRadius.circular(12),
                                          child: Image.network(
                                            product['image'].toString(),
                                            width: 64,
                                            height: 64,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) {
                                              return Container(
                                                color: Colors.grey.shade100,
                                                child: const Icon(
                                                  Icons.image,
                                                  size: 32,
                                                  color: Colors.grey,
                                                ),
                                              );
                                            },
                                          ),
                                        )
                                      : const Icon(
                                          Icons.image,
                                          size: 32,
                                          color: Colors.grey,
                                        ),
                                ),
                                const SizedBox(height: 6),
                                // Product Name
                                Text(
                                  product['name']?.toString() ?? 'Product',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF181311),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                // Product Price
                                Text(
                                  '$currencySymbol${(product['price'] as num?)?.toStringAsFixed(2) ?? '0.00'}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFFF6B35),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShimmerStoreCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero Image Shimmer
          Shimmer.fromColors(
            baseColor: Colors.grey.shade300,
            highlightColor: Colors.grey.shade100,
            child: Container(
              height: 176,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
            ),
          ),
          
          // Card Body Shimmer
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Store Info Shimmer
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Shimmer.fromColors(
                            baseColor: Colors.grey.shade300,
                            highlightColor: Colors.grey.shade100,
                            child: Container(
                              height: 20,
                              width: 150,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Shimmer.fromColors(
                            baseColor: Colors.grey.shade300,
                            highlightColor: Colors.grey.shade100,
                            child: Container(
                              height: 16,
                              width: 120,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade300,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Shimmer.fromColors(
                      baseColor: Colors.grey.shade300,
                      highlightColor: Colors.grey.shade100,
                      child: Container(
                        width: 60,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
                
                // Product Strip Shimmer
                const SizedBox(height: 16),
                Shimmer.fromColors(
                  baseColor: Colors.grey.shade300,
                  highlightColor: Colors.grey.shade100,
                  child: Container(
                    height: 1,
                    width: double.infinity,
                    color: Colors.grey.shade300,
                  ),
                ),
                const SizedBox(height: 12),
                Shimmer.fromColors(
                  baseColor: Colors.grey.shade300,
                  highlightColor: Colors.grey.shade100,
                  child: Container(
                    height: 12,
                    width: 80,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Product Images Shimmer
                SizedBox(
                  height: 140,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: 4,
                    itemBuilder: (context, index) {
                      return Container(
                        width: 84,
                        margin: EdgeInsets.only(right: index < 3 ? 12 : 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Shimmer.fromColors(
                              baseColor: Colors.grey.shade300,
                              highlightColor: Colors.grey.shade100,
                              child: Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Shimmer.fromColors(
                              baseColor: Colors.grey.shade300,
                              highlightColor: Colors.grey.shade100,
                              child: Container(
                                height: 12,
                                width: 70,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Shimmer.fromColors(
                              baseColor: Colors.grey.shade300,
                              highlightColor: Colors.grey.shade100,
                              child: Container(
                                height: 12,
                                width: 50,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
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

// Helper class to combine Store with Tenant Name
class StoreWithTenant {
  final Store store;
  final String tenantName;
  final double? distance; // Distance in km
  final List<Map<String, dynamic>> featuredProducts; // Featured products for this store
  final String? dashboardCategoryName; // Dashboard category name (e.g., "Trending", "Best Sellers")
  final double averageRating; // Average rating
  final int totalReviews; // Total number of reviews
  final String? storeType; // Store type (food, grocery, bakery, etc.)

  StoreWithTenant({
    required this.store,
    required this.tenantName,
    this.distance,
    this.featuredProducts = const [],
    this.dashboardCategoryName,
    this.averageRating = 0.0,
    this.totalReviews = 0,
    this.storeType,
  });
}
