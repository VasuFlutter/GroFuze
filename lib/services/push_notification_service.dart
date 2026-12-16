/**
 * Push Notification Service for Customer App
 * Handles FCM token registration and notification handling
 */

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../main.dart';
import '../providers/order_provider.dart';
import '../providers/store_provider.dart';
import '../screens/orders/order_detail_screen.dart';

class PushNotificationService {
  static final PushNotificationService _instance = PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final ApiService _apiService = ApiService();
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  static const String _notificationChannelId = 'high_importance_channel';
  static const String _notificationChannelName = 'High Importance Notifications';
  String? _currentToken;
  bool _isInitialized = false;

  // Get platform name
  String get _platform {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return 'web';
  }

  // Get device ID (using a simple approach - can be enhanced)
  Future<String?> get _deviceId async {
    final prefs = await SharedPreferences.getInstance();
    String? deviceId = prefs.getString('device_id');
    if (deviceId == null) {
      deviceId = DateTime.now().millisecondsSinceEpoch.toString();
      await prefs.setString('device_id', deviceId);
    }
    return deviceId;
  }

  /// Initialize push notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Initialize local notifications for foreground display
      await _initializeLocalNotifications();

      // Request permission
      NotificationSettings settings = await _firebaseMessaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        // Get FCM token
        _currentToken = await _firebaseMessaging.getToken();
        
        if (_currentToken != null) {
          await _registerToken(_currentToken!);
        }

        // Listen for token refresh
        _firebaseMessaging.onTokenRefresh.listen((newToken) {
          _currentToken = newToken;
          _registerToken(newToken);
        });

        // Handle foreground messages
        FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

        // Handle background messages (when app is opened from notification)
        FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);

        // Check if app was opened from a notification
        RemoteMessage? initialMessage = await _firebaseMessaging.getInitialMessage();
        if (initialMessage != null) {
          _handleBackgroundMessage(initialMessage);
        }

        _isInitialized = true;
        print('✅ Push notifications initialized');
      } else {
        print('⚠️ Push notification permission denied');
      }
    } catch (e) {
      print('❌ Error initializing push notifications: $e');
    }
  }

  /// Initialize local notifications for foreground display
  Future<void> _initializeLocalNotifications() async {
    // Use notification icon from drawable folder (white/transparent icon)
    const androidSettings = AndroidInitializationSettings('ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (details) {
        // Handle notification tap
        print('📬 Notification tapped: ${details.payload}');
        if (details.payload != null) {
          try {
            final Map<String, dynamic> data = jsonDecode(details.payload!);
            _refreshOrdersOnNotification(data);
            _handleNotificationTap(data);
          } catch (e) {
            print('❌ Error handling notification tap: $e');
          }
        }
      },
    );

    // Create notification channel for Android
    if (Platform.isAndroid) {
      const androidChannel = AndroidNotificationChannel(
        _notificationChannelId,
        _notificationChannelName,
        description: 'This channel is used for important notifications',
        importance: Importance.high,
        playSound: true,
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(androidChannel);
    }
  }

  /// Register FCM token with backend
  Future<void> _registerToken(String token) async {
    try {
      final deviceId = await _deviceId;
      
      final response = await _apiService.post(
        AppConfig.deviceToken,
        {
          'deviceToken': token,
          'platform': _platform,
          'deviceId': deviceId,
        },
        requiresAuth: true,
      );

      if (response['success'] == true) {
        print('✅ Device token registered successfully');
      } else {
        print('⚠️ Failed to register device token: ${response['error']}');
      }
    } catch (e) {
      print('❌ Error registering device token: $e');
    }
  }

  /// Handle foreground messages
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('📬 Foreground message received: ${message.notification?.title}');
    
    // Refresh orders if it's an order-related notification
    _refreshOrdersOnNotification(message.data);
    
    // Show local notification when app is in foreground
    final notification = message.notification;
    if (notification != null) {
      // Prepare payload for deep linking
      final payload = jsonEncode(message.data);
      
      await _showLocalNotification(
        title: notification.title ?? 'Notification',
        body: notification.body ?? '',
        payload: payload,
      );
    }
  }

  /// Show local notification
  Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      _notificationChannelId,
      _notificationChannelName,
      channelDescription: 'This channel is used for important notifications',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      playSound: true,
      enableVibration: true,
      icon: 'ic_launcher', // White/transparent notification icon in drawable folder
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'), // Large icon for expanded notification
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }

  /// Handle background messages (when app is opened from notification)
  void _handleBackgroundMessage(RemoteMessage message) {
    print('📬 Background message received: ${message.notification?.title}');
    final data = message.data;
    
    // Refresh orders if it's an order-related notification
    _refreshOrdersOnNotification(data);
    
    // Navigate to relevant screen based on notification data
    _handleNotificationTap(data);
  }
  
  /// Refresh orders when order-related notification is received
  void _refreshOrdersOnNotification(Map<String, dynamic> data) {
    final type = data['type'] as String?;
    
    // Check if it's an order-related notification
    if (type == null) return;
    
    final orderRelatedTypes = [
      'order_confirmed',
      'order_picked_up',
      'order_delivered',
      'driver_assigned',
      'order_update',
    ];
    
    if (!orderRelatedTypes.contains(type)) return;
    
    // Get context from navigator key
    final context = navigatorKey.currentContext;
    if (context == null) {
      print('⚠️ Navigator context not available for refreshing orders');
      return;
    }
    
    try {
      final orderProvider = Provider.of<OrderProvider>(context, listen: false);
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      final tenantId = storeProvider.selectedTenant?.id;
      final storeId = storeProvider.selectedStore?.id;
      
      // Refresh orders
      orderProvider.loadOrders(tenantId: tenantId, storeId: storeId);
      print('✅ Orders refreshed after notification: $type');
    } catch (e) {
      print('❌ Error refreshing orders after notification: $e');
    }
  }
  
  /// Handle notification tap - navigate to order details if applicable
  void _handleNotificationTap(Map<String, dynamic> data) {
    final type = data['type'] as String?;
    final orderId = data['orderId'] as String?;
    
    if (orderId == null) return;
    
    final orderRelatedTypes = [
      'order_confirmed',
      'order_picked_up',
      'order_delivered',
      'driver_assigned',
      'order_update',
    ];
    
    if (!orderRelatedTypes.contains(type)) return;
    
    final context = navigatorKey.currentContext;
    if (context == null) {
      print('⚠️ Navigator context not available for navigation');
      return;
    }
    
    // Navigate to order details screen
    navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (context) => OrderDetailScreen(orderId: orderId),
      ),
    );
  }

  /// Unregister device token (on logout)
  Future<void> unregisterToken() async {
    try {
      if (_currentToken != null) {
        final deviceId = await _deviceId;
        
        // The API expects DELETE with body, so we need to use http directly
        final url = '${AppConfig.baseUrl}${AppConfig.deviceToken}';
        final token = await _apiService.getToken();
        
        final response = await http.delete(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'deviceToken': _currentToken,
            'deviceId': deviceId,
            'platform': _platform,
          }),
        );

        if (response.statusCode >= 200 && response.statusCode < 300) {
          _currentToken = null;
          print('✅ Device token unregistered');
        } else {
          print('⚠️ Failed to unregister device token: ${response.statusCode}');
        }
      }
    } catch (e) {
      print('❌ Error unregistering device token: $e');
    }
  }

  /// Get current FCM token
  String? get currentToken => _currentToken;
}

