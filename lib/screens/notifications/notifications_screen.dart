import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/notification_provider.dart';
import '../../providers/store_provider.dart';
import '../../models/notification_model.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
      final tenantId = storeProvider.selectedTenant?.id;
      final storeId = storeProvider.selectedStore?.id;
      
      final notificationProvider = Provider.of<NotificationProvider>(context, listen: false);
      notificationProvider.loadNotifications(tenantId: tenantId, storeId: storeId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F6),
      appBar: AppBar(
        title: Text(
          'Notifications',
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: const Color(0xFF333333),
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF333333),
        actions: [
          Consumer<NotificationProvider>(
            builder: (context, provider, _) {
              if (provider.unreadCount == 0) {
                return PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, color: Color(0xFF333333)),
                  onSelected: (value) {
                    if (value == 'mark_all_read') {
                      final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                      final tenantId = storeProvider.selectedTenant?.id;
                      final storeId = storeProvider.selectedStore?.id;
                      final notificationProvider = Provider.of<NotificationProvider>(context, listen: false);
                      notificationProvider.markAllAsRead(tenantId: tenantId, storeId: storeId);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'mark_all_read',
                      child: Text(
                        'Mark all as read',
                        style: GoogleFonts.plusJakartaSans(),
                      ),
                    ),
                  ],
                );
              }
              return PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Color(0xFF333333)),
                onSelected: (value) {
                  if (value == 'mark_all_read') {
                    final storeProvider = Provider.of<StoreProvider>(context, listen: false);
                    final tenantId = storeProvider.selectedTenant?.id;
                    final storeId = storeProvider.selectedStore?.id;
                    final notificationProvider = Provider.of<NotificationProvider>(context, listen: false);
                    notificationProvider.markAllAsRead(tenantId: tenantId, storeId: storeId);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'mark_all_read',
                    child: Text(
                      'Mark all as read',
                      style: GoogleFonts.plusJakartaSans(),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Tabs
          _buildFilterTabs(),
          // Notifications List
          Expanded(
            child: _buildNotificationsList(),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTabs() {
    return Consumer<NotificationProvider>(
      builder: (context, provider, _) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              _buildFilterTab('All', NotificationFilter.all, provider.currentFilter),
              const SizedBox(width: 12),
              _buildFilterTab('Orders', NotificationFilter.orders, provider.currentFilter),
              const SizedBox(width: 12),
              _buildFilterTab('Promos', NotificationFilter.promos, provider.currentFilter),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterTab(String label, NotificationFilter filter, NotificationFilter currentFilter) {
    final isSelected = filter == currentFilter;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          final provider = Provider.of<NotificationProvider>(context, listen: false);
          provider.setFilter(filter);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: isSelected ? null : Border.all(color: Colors.grey.shade300),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              color: isSelected ? const Color(0xFF333333) : Colors.grey[600],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationsList() {
    return Consumer<NotificationProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading) {
          return const Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6B35)),
            ),
          );
        }

        if (provider.error != null) {
          return Center(
            child: Text(
              'Error: ${provider.error}',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.red,
              ),
            ),
          );
        }

        final grouped = provider.groupedNotifications;

        if (grouped.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.notifications_none,
                  size: 64,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  'No notifications',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You\'re all caught up!',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: grouped.length,
          itemBuilder: (context, index) {
            final sectionKey = grouped.keys.elementAt(index);
            final notifications = grouped[sectionKey]!;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Section Header
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 16, bottom: 12),
                  child: Text(
                    sectionKey,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF333333),
                    ),
                  ),
                ),
                // Notifications in this section
                ...notifications.map((notification) => _buildNotificationItem(notification)),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildNotificationItem(NotificationModel notification) {
    IconData iconData;
    switch (notification.type) {
      case NotificationType.order:
        iconData = Icons.receipt_outlined;
        break;
      case NotificationType.delivery:
        iconData = Icons.local_shipping_outlined;
        break;
      case NotificationType.promo:
        iconData = Icons.local_offer_outlined;
        break;
      default:
        iconData = Icons.notifications_outlined;
    }

    return InkWell(
      onTap: () {
        // Mark as read when tapped
        final storeProvider = Provider.of<StoreProvider>(context, listen: false);
        final tenantId = storeProvider.selectedTenant?.id;
        final storeId = storeProvider.selectedStore?.id;
        final notificationProvider = Provider.of<NotificationProvider>(context, listen: false);
        notificationProvider.markAsRead(notification.id, tenantId: tenantId, storeId: storeId);

        // Navigate to order detail if it's an order notification
        if (notification.orderId != null) {
          // TODO: Navigate to order detail screen
          // Navigator.of(context).push(
          //   MaterialPageRoute(
          //     builder: (_) => OrderDetailScreen(orderId: notification.orderId!),
          //   ),
          // );
        }
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon with unread indicator
            Stack(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    iconData,
                    color: const Color(0xFFFF6B35),
                    size: 24,
                  ),
                ),
                if (!notification.isRead)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF6B35),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF333333),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notification.description,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: Colors.grey[700],
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            // Timestamp
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                notification.timeAgo,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  color: Colors.grey[500],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

