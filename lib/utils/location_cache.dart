import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class LocationCache {
  static const String _locationKey = 'cached_location';
  static const String _addressKey = 'cached_address';
  static const String _locationTimestampKey = 'cached_location_timestamp';
  static const String _addressTimestampKey = 'cached_address_timestamp';
  static const Duration _cacheDuration = Duration(hours: 1);

  /// Save location to cache
  static Future<void> saveLocation(double latitude, double longitude) async {
    final prefs = await SharedPreferences.getInstance();
    final locationData = {
      'latitude': latitude,
      'longitude': longitude,
    };
    await prefs.setString(_locationKey, jsonEncode(locationData));
    await prefs.setInt(_locationTimestampKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// Get cached location if still valid (within 1 hour)
  static Future<Map<String, double>?> getCachedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final timestamp = prefs.getInt(_locationTimestampKey);
    
    if (timestamp == null) return null;
    
    final cachedTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    
    // Check if cache is still valid (within 1 hour)
    if (now.difference(cachedTime) > _cacheDuration) {
      // Cache expired, clear it
      await prefs.remove(_locationKey);
      await prefs.remove(_locationTimestampKey);
      return null;
    }
    
    final locationJson = prefs.getString(_locationKey);
    if (locationJson == null) return null;
    
    try {
      final locationData = jsonDecode(locationJson) as Map<String, dynamic>;
      return {
        'latitude': (locationData['latitude'] as num).toDouble(),
        'longitude': (locationData['longitude'] as num).toDouble(),
      };
    } catch (e) {
      return null;
    }
  }

  /// Save address to cache
  static Future<void> saveAddress(Map<String, dynamic> addressData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_addressKey, jsonEncode(addressData));
    await prefs.setInt(_addressTimestampKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// Get cached address if still valid (within 1 hour)
  static Future<Map<String, dynamic>?> getCachedAddress() async {
    final prefs = await SharedPreferences.getInstance();
    final timestamp = prefs.getInt(_addressTimestampKey);
    
    if (timestamp == null) return null;
    
    final cachedTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    
    // Check if cache is still valid (within 1 hour)
    if (now.difference(cachedTime) > _cacheDuration) {
      // Cache expired, clear it
      await prefs.remove(_addressKey);
      await prefs.remove(_addressTimestampKey);
      return null;
    }
    
    final addressJson = prefs.getString(_addressKey);
    if (addressJson == null) return null;
    
    try {
      return jsonDecode(addressJson) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// Clear location cache
  static Future<void> clearLocationCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_locationKey);
    await prefs.remove(_locationTimestampKey);
  }

  /// Clear address cache
  static Future<void> clearAddressCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_addressKey);
    await prefs.remove(_addressTimestampKey);
  }

  /// Clear all caches
  static Future<void> clearAll() async {
    await clearLocationCache();
    await clearAddressCache();
  }
}

