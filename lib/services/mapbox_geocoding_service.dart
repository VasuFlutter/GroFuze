import '../utils/app_config.dart';
import 'api_service.dart';

class MapboxGeocodingService {
  static final ApiService _apiService = ApiService();

  /// Search for addresses using backend geocoding API
  static Future<List<MapboxPlace>> searchAddress(String query) async {
    try {
      final response = await _apiService.get(
        '/mobile/geocoding/search?q=${Uri.encodeComponent(query)}&limit=10',
        requiresAuth: false,
        tenantId: null,
        storeId: null,
      );
      
      if (response['success'] == true && response['places'] != null) {
        final places = response['places'] as List<dynamic>;
        return places.map((place) {
          return MapboxPlace(
            id: place['id'] as String? ?? '',
            name: place['name'] as String? ?? '',
            fullAddress: place['fullAddress'] as String? ?? '',
            latitude: (place['latitude'] as num?)?.toDouble() ?? 0.0,
            longitude: (place['longitude'] as num?)?.toDouble() ?? 0.0,
            city: place['city'] as String?,
            zipCode: place['zipCode'] as String?,
          );
        }).toList();
      } else {
        throw Exception(response['error'] ?? 'Failed to search address');
      }
    } catch (e) {
      throw Exception('Error searching address: $e');
    }
  }

  /// Reverse geocode - get address from coordinates using backend API
  static Future<MapboxPlace?> reverseGeocode(double latitude, double longitude) async {
    try {
      final response = await _apiService.post(
        '/mobile/geocoding/reverse',
        {
          'latitude': latitude,
          'longitude': longitude,
        },
        requiresAuth: false,
        tenantId: null,
        storeId: null,
      );
      
      if (response['success'] == true && response['place'] != null) {
        final place = response['place'] as Map<String, dynamic>;
        return MapboxPlace(
          id: place['id'] as String? ?? '',
          name: place['name'] as String? ?? '',
          fullAddress: place['fullAddress'] as String? ?? '',
          latitude: (place['latitude'] as num?)?.toDouble() ?? latitude,
          longitude: (place['longitude'] as num?)?.toDouble() ?? longitude,
          city: place['city'] as String?,
          zipCode: place['zipCode'] as String?,
        );
      } else {
        // Return null if no address found (not an error)
        return null;
      }
    } catch (e) {
      // Return null on error to maintain backward compatibility
      return null;
    }
  }
}

class MapboxPlace {
  final String id;
  final String name;
  final String fullAddress;
  final double latitude;
  final double longitude;
  final String? city;
  final String? zipCode;

  MapboxPlace({
    required this.id,
    required this.name,
    required this.fullAddress,
    required this.latitude,
    required this.longitude,
    this.city,
    this.zipCode,
  });
}

