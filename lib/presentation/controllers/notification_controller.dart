import 'package:get/get.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/notification_item.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/auth_service_supabase.dart';
import '../../core/data/db_service.dart';
import 'home_controller.dart';

/// Premium GetX controller for notifications.
/// Manages unread count, notification list, and mark-as-read.
/// All data comes from the `notifications` table — no mocks.
class NotificationController extends GetxController {
  // Observables
  final RxInt unreadCount = 0.obs;
  final RxList<NotificationItem> notifications = <NotificationItem>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;

  // Category filter
  final RxString selectedCategory = 'all'.obs;

  // Read-state filter: all | unread | read
  //
  // Defaults to 'unread' — the notifications panel shows ACTIVE items first,
  // and "Mark as read" visibly REMOVES the card from the view (it moves to
  // the Read archive instead of just losing its highlight).
  final RxString readFilter = 'unread'.obs;

  // Search
  final RxString searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadNotifications();
    // Listen for new notifications pushed by the realtime service.
    NotificationService.instance.onNewNotification.listen((item) {
      notifications.insert(0, item);
      _recountUnread();
    });
  }

  /// Load notifications from Supabase. An empty database shows the
  /// professional "no notifications" state — never mock data.
  Future<void> loadNotifications() async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      final client = AuthService.instance.client;
      final userId = client.auth.currentUser?.id;

      if (userId == null) {
        notifications.clear();
        unreadCount.value = 0;
        return;
      }

      final data = await client
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(50);

      // Empty list is fine — just means the user has no notifications.
      final rows = (data as List?) ?? const [];
      notifications.assignAll(
        rows
            .map((json) =>
                NotificationItem.fromJson(json as Map<String, dynamic>))
            .toList(),
      );
      _recountUnread();
    } catch (e) {
      errorMessage.value = 'Failed to load notifications';
      if (kDebugMode) {
        print('Notification load error: $e');
      }
    } finally {
      isLoading.value = false;
    }
  }

  /// Fetch notifications (refresh)
  Future<void> fetchNotifications() async => loadNotifications();

  /// Mark a single notification as read
  Future<void> markAsRead(String id) async {
    try {
      final index = notifications.indexWhere((n) => n.id == id);
      if (index == -1) return;

      // Update local
      notifications[index] = notifications[index].copyWith(isRead: true);
      _recountUnread();

      // Update Supabase — the plain `is_read` update FIRST because it always
      // works under RLS (the optional `read_at` audit column may not exist in
      // the live schema; writing it first would throw PGRST204 every time).
      final client = AuthService.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId != null) {
        await client
            .from('notifications')
            .update({'is_read': true})
            .eq('id', id)
            .eq('user_id', userId);
        // Best-effort audit timestamp — silently ignored when the column is
        // absent (20260913 migration not applied yet).
        try {
          await client.from('notifications').update({
            'read_at': DateTime.now().toUtc().toIso8601String(),
          }).eq('id', id).eq('user_id', userId);
        } catch (_) {
          // read_at not present — fine, is_read already persisted
        }
      }
      // The home-screen urgency banner shows is_read=false rows — refresh it
      // so the cleared notification also disappears there without a full
      // dashboard reload.
      _refreshHomeAlerts();
    } catch (e) {
      if (kDebugMode) {
        print('Mark as read error: $e');
      }
    }
  }

  /// Mark all notifications as read
  Future<void> markAllAsRead() async {
    for (var i = 0; i < notifications.length; i++) {
      notifications[i] = notifications[i].copyWith(isRead: true);
    }
    unreadCount.value = 0;

    // Update Supabase — plain update first (always works), then best-effort
    // `read_at` audit timestamp (column may be absent in the live schema).
    try {
      final client = AuthService.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId != null) {
        await client
            .from('notifications')
            .update({'is_read': true})
            .eq('user_id', userId)
            .eq('is_read', false);
        try {
          await client.from('notifications').update({
            'read_at': DateTime.now().toUtc().toIso8601String(),
          }).eq('user_id', userId).eq('is_read', true);
        } catch (_) {
          // read_at not present — fine
        }
      }
      _refreshHomeAlerts();
    } catch (e) {
      if (kDebugMode) {
        print('Mark all read error: $e');
      }
    }
  }

  /// Live-refresh the home dashboard's urgency banner (unread notifications)
  /// so items cleared here disappear there too — no app restart needed.
  void _refreshHomeAlerts() {
    try {
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().refreshUrgencyAlerts();
      }
    } catch (_) {
      // home refresh is best-effort
    }
  }

  /// Filter notifications by read state + category
  List<NotificationItem> get filteredNotifications {
    Iterable<NotificationItem> list = notifications;
    switch (readFilter.value) {
      case 'unread':
        list = list.where((n) => !n.isRead);
        break;
      case 'read':
        list = list.where((n) => n.isRead);
        break;
    }
    final cat = selectedCategory.value;
    if (cat != 'all') {
      list = list.where((n) => n.category == cat);
    }
    return list.toList();
  }

  /// Search notifications
  List<NotificationItem> get searchedNotifications {
    final q = searchQuery.value.toLowerCase();
    if (q.isEmpty) return filteredNotifications;
    return filteredNotifications.where((n) {
      return n.title.toLowerCase().contains(q) ||
          n.body.toLowerCase().contains(q);
    }).toList();
  }

  /// Recount unread
  void _recountUnread() {
    unreadCount.value = notifications.where((n) => !n.isRead).length;
    unreadBadge.value = unreadCount.value;
  }

  /// Global badge signal — readable from ANY screen (home bell) without
  /// instantiating the full controller. Refreshed by [refreshBadge] and
  /// kept live by the local-notification stream in [onInit].
  static final RxInt unreadBadge = 0.obs;

  /// Lightweight badge refresh (single count query, no list download).
  /// Called on app resume and when returning to the home tab so teacher-
  /// posted notifications surface without a manual refresh.
  static Future<void> refreshBadge() async {
    try {
      final n = await DbService.instance.getUnreadNotificationCount();
      unreadBadge.value = n;
    } catch (_) {
      // badge is cosmetic — never break home on a failed count
    }
  }
}
