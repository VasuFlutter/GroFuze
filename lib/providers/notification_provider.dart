import 'package:flutter/foundation.dart';
import '../models/notification_model.dart';
import '../services/api_service.dart';
import '../utils/app_config.dart';
import '../utils/error_handler.dart';

class NotificationProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<NotificationModel> _notifications = [];
  bool _isLoading = false;
  String? _error;
  NotificationFilter _currentFilter = NotificationFilter.all;

  List<NotificationModel> get notifications => _notifications;
  bool get isLoading => _isLoading;
  String? get error => _error;
  NotificationFilter get currentFilter => _currentFilter;

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  List<NotificationModel> get filteredNotifications {
    if (_currentFilter == NotificationFilter.all) {
      return _notifications;
    } else if (_currentFilter == NotificationFilter.orders) {
      return _notifications.where((n) => n.type == NotificationType.order).toList();
    } else if (_currentFilter == NotificationFilter.promos) {
      return _notifications.where((n) => n.type == NotificationType.promo).toList();
    }
    return _notifications;
  }

  Map<String, List<NotificationModel>> get groupedNotifications {
    final filtered = filteredNotifications;
    final grouped = <String, List<NotificationModel>>{};

    for (var notification in filtered) {
      final section = notification.sectionLabel;
      if (!grouped.containsKey(section)) {
        grouped[section] = [];
      }
      grouped[section]!.add(notification);
    }

    // Sort notifications within each group by date (newest first)
    grouped.forEach((key, value) {
      value.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });

    return grouped;
  }

  Future<void> loadNotifications({String? tenantId, String? storeId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final response = await _apiService.get(
        AppConfig.notifications,
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );

      if (response['success'] == true) {
        final notificationsList = response['notifications'] as List<dynamic>? ?? [];
        _notifications = notificationsList
            .map((json) => NotificationModel.fromJson(json))
            .toList();
      } else {
        final apiError = response['error'] ?? 'Failed to load notifications';
        debugPrint('❌ [NotificationProvider] Load notifications failed: $apiError');
        _error = ErrorHandler.getUserFriendlyError(apiError);
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      debugPrint('❌ [NotificationProvider] Load notifications exception: $e');
      _error = ErrorHandler.getUserFriendlyError(e);
      notifyListeners();
    }
  }

  Future<void> markAsRead(String notificationId, {String? tenantId, String? storeId}) async {
    try {
      // Update local state immediately
      final index = _notifications.indexWhere((n) => n.id == notificationId);
      if (index != -1) {
        _notifications[index] = NotificationModel(
          id: _notifications[index].id,
          title: _notifications[index].title,
          description: _notifications[index].description,
          type: _notifications[index].type,
          createdAt: _notifications[index].createdAt,
          isRead: true,
          orderId: _notifications[index].orderId,
          couponId: _notifications[index].couponId,
          metadata: _notifications[index].metadata,
        );
        notifyListeners();
      }

      // Call API to mark as read
      await _apiService.put(
        '${AppConfig.notifications}/$notificationId/read',
        {},
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );
    } catch (e) {
      // Revert on error if needed
      notifyListeners();
    }
  }

  Future<void> markAllAsRead({String? tenantId, String? storeId}) async {
    try {
      // Update local state immediately
      _notifications = _notifications.map((n) {
        return NotificationModel(
          id: n.id,
          title: n.title,
          description: n.description,
          type: n.type,
          createdAt: n.createdAt,
          isRead: true,
          orderId: n.orderId,
          couponId: n.couponId,
          metadata: n.metadata,
        );
      }).toList();
      notifyListeners();

      // Call API to mark all as read
      await _apiService.put(
        '${AppConfig.notifications}/read-all',
        {},
        requiresAuth: true,
        tenantId: tenantId,
        storeId: storeId,
      );
    } catch (e) {
      notifyListeners();
    }
  }

  void setFilter(NotificationFilter filter) {
    _currentFilter = filter;
    notifyListeners();
  }
}

enum NotificationFilter {
  all,
  orders,
  promos,
}

