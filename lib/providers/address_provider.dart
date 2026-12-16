import 'package:flutter/foundation.dart';
import '../models/address_model.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../utils/error_handler.dart';

class AddressProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  
  List<Address> _addresses = [];
  bool _isLoading = false;
  String? _error;

  List<Address> get addresses => _addresses;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadAddresses({String? tenantId, String? storeId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Use the addresses endpoint instead of profile
      final response = await _apiService.get(
        AppConfig.addresses,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );
      _isLoading = false;

      if (response['success'] == true && response['addresses'] != null) {
        _addresses = (response['addresses'] as List<dynamic>)
            .map((a) => Address.fromJson(a))
            .toList();
      } else {
        final apiError = response['error'] ?? 'Failed to load addresses';
        debugPrint('❌ [AddressProvider] Load addresses failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        _addresses = [];
      }
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AddressProvider] Load addresses exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      _addresses = [];
      notifyListeners();
    }
  }

  Future<bool> addAddress({
    required String label,
    required String address,
    required String city,
    required String zipCode,
    bool isDefault = false,
    double? latitude,
    double? longitude,
    String? tenantId,
    String? storeId,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final data = {
        'label': label,
        'address': address,
        'city': city,
        'zipCode': zipCode,
        'isDefault': isDefault,
      };
      
      if (latitude != null && longitude != null) {
        data['latitude'] = latitude;
        data['longitude'] = longitude;
      }

      final response = await _apiService.post(
        AppConfig.addresses,
        data,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true) {
        await loadAddresses(tenantId: tenantId, storeId: storeId);
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to add address';
        debugPrint('❌ [AddressProvider] Add address failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AddressProvider] Add address exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateAddress(String id, {
    String? label,
    String? address,
    String? city,
    String? zipCode,
    bool? isDefault,
    double? latitude,
    double? longitude,
    String? tenantId,
    String? storeId,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final data = <String, dynamic>{};
      if (label != null) data['label'] = label;
      if (address != null) data['address'] = address;
      if (city != null) data['city'] = city;
      if (zipCode != null) data['zipCode'] = zipCode;
      if (isDefault != null) data['isDefault'] = isDefault;
      if (latitude != null) data['latitude'] = latitude;
      if (longitude != null) data['longitude'] = longitude;

      final response = await _apiService.put(
        '${AppConfig.addresses}/$id',
        data,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true) {
        await loadAddresses(tenantId: tenantId, storeId: storeId);
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to update address';
        debugPrint('❌ [AddressProvider] Update address failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AddressProvider] Update address exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteAddress(String id, {String? tenantId, String? storeId}) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await _apiService.delete(
        '${AppConfig.addresses}/$id',
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      _isLoading = false;

      if (response['success'] == true) {
        await loadAddresses(tenantId: tenantId, storeId: storeId);
        return true;
      } else {
        final apiError = response['error'] ?? 'Failed to delete address';
        debugPrint('❌ [AddressProvider] Delete address failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
        notifyListeners();
        return false;
      }
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [AddressProvider] Delete address exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
      return false;
    }
  }
}

