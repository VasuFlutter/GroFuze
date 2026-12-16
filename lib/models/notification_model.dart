class NotificationModel {
  final String id;
  final String title;
  final String description;
  final NotificationType type;
  final DateTime createdAt;
  final bool isRead;
  final String? orderId;
  final String? couponId;
  final Map<String, dynamic>? metadata;

  NotificationModel({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.createdAt,
    this.isRead = false,
    this.orderId,
    this.couponId,
    this.metadata,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      type: NotificationType.fromString(json['type'] ?? 'order'),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
      isRead: json['isRead'] ?? false,
      orderId: json['orderId'],
      couponId: json['couponId'],
      metadata: json['metadata'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'type': type.toString(),
      'createdAt': createdAt.toIso8601String(),
      'isRead': isRead,
      'orderId': orderId,
      'couponId': couponId,
      'metadata': metadata,
    };
  }

  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        if (difference.inMinutes == 0) {
          return 'Just now';
        }
        return '${difference.inMinutes}m ago';
      }
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
    }
  }

  String get sectionLabel {
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inDays == 0) {
      return 'Today';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return 'This Week';
    } else {
      return 'Earlier';
    }
  }
}

enum NotificationType {
  order,
  promo,
  delivery,
  general;

  static NotificationType fromString(String value) {
    switch (value.toLowerCase()) {
      case 'order':
        return NotificationType.order;
      case 'promo':
        return NotificationType.promo;
      case 'delivery':
        return NotificationType.delivery;
      default:
        return NotificationType.general;
    }
  }

  @override
  String toString() {
    switch (this) {
      case NotificationType.order:
        return 'order';
      case NotificationType.promo:
        return 'promo';
      case NotificationType.delivery:
        return 'delivery';
      case NotificationType.general:
        return 'general';
    }
  }
}

