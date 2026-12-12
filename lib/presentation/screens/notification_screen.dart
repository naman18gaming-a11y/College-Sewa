import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../app/theme.dart';
import '../../data/models/notification_item.dart';
import '../controllers/notification_controller.dart';

/// Clean, modern notifications panel.
class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  @override
  void initState() {
    super.initState();
    // Ensure controller is loaded
    if (Get.isRegistered<NotificationController>()) {
      Get.find<NotificationController>().loadNotifications();
    } else {
      Get.put(NotificationController());
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<NotificationController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surface;
    final cardColor = isDark ? AppColors.cardDark : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0,
        title: Text('Notifications', style: TextStyle(color: textColor, fontWeight: FontWeight.w700)),
        actions: [
          Obx(() => controller.unreadCount.value > 0
            ? TextButton(
                onPressed: () => controller.markAllAsRead(),
                child: const Text('Mark all read'),
              )
            : const SizedBox.shrink()),
          IconButton(
            icon: Icon(Icons.refresh, color: textColor),
            onPressed: () => controller.loadNotifications(),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        // Read-state filter chips (Unread / All / Read) — defaults to
        // Unread so "Mark as read" visibly clears the card from the list.
        final chips = Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Row(children: [
            _readChip(controller, 'unread', 'Unread', isDark),
            const SizedBox(width: 8),
            _readChip(controller, 'all', 'All', isDark),
            const SizedBox(width: 8),
            _readChip(controller, 'read', 'Read', isDark),
          ]),
        );

        final list = controller.filteredNotifications;

        if (list.isEmpty) {
          // Contextual empty states — the Unread tab being empty is the
          // SUCCESS state after marking items read, not an error.
          final onUnread = controller.readFilter.value == 'unread';
          final onRead = controller.readFilter.value == 'read';
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    onUnread
                        ? Icons.verified_rounded
                        : Icons.notifications_none,
                    size: 56,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  onUnread
                      ? 'All caught up!'
                      : onRead
                          ? 'No read notifications yet'
                          : 'No notifications',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: textColor),
                ),
                const SizedBox(height: 8),
                Text(
                  onUnread
                      ? 'Every notification has been marked as read'
                      : 'You\'re all caught up!',
                  style: TextStyle(fontSize: 13, color: subColor),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            await controller.loadNotifications();
          },
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: list.length + 1,
            itemBuilder: (ctx, i) {
              if (i == 0) return chips;
              final n = list[i - 1];
              return _NotificationCard(
                notification: n,
                cardColor: cardColor,
                textColor: textColor,
                subColor: subColor,
                onTap: () => _onTap(n, controller),
                onMarkRead: () async {
                  await controller.markAsRead(n.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('"${n.title}" marked as read'),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                    ));
                  }
                },
              );
            },
          ),
        );
      }),
    );
  }

  Widget _readChip(NotificationController controller, String value,
      String label, bool isDark) {
    final selected = controller.readFilter.value == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => controller.readFilter.value = value,
      selectedColor: AppColors.primary,
      backgroundColor: isDark ? AppColors.cardDark : Colors.white,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
      ),
    );
  }

  void _onTap(NotificationItem n, NotificationController controller) {
    if (!n.isRead) controller.markAsRead(n.id);
    if (n.route.isNotEmpty && n.route != '/notifications') {
      Get.toNamed(n.route);
    }
  }
}

class _NotificationCard extends StatelessWidget {
  final NotificationItem notification;
  final Color cardColor;
  final Color textColor;
  final Color subColor;
  final VoidCallback onTap;
  final VoidCallback onMarkRead;

  const _NotificationCard({
    required this.notification, required this.cardColor,
    required this.textColor, required this.subColor,
    required this.onTap,
    required this.onMarkRead,
  });

  String _formatDate(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${d.day}/${d.month}/${d.year}';
  }

  IconData _iconFor(String cat) {
    switch (cat) {
      case 'academic': return Icons.school_rounded;
      case 'placement': return Icons.work_rounded;
      case 'event': return Icons.event_rounded;
      case 'fee': return Icons.receipt_long_rounded;
      case 'poll': return Icons.poll_rounded;
      default: return Icons.notifications_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = notification.colorAccent;
    final unread = !notification.isRead;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: cardColor,
        elevation: unread ? 2 : 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: unread
            ? BorderSide(color: color.withValues(alpha: 0.4), width: 1)
            : isDark ? BorderSide(color: Colors.white.withValues(alpha: 0.05)) : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.3)),
                  ),
                  child: Icon(_iconFor(notification.category), color: color, size: 22),
                ),
                const SizedBox(width: 12),
                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notification.body,
                        style: TextStyle(fontSize: 12, color: subColor, height: 1.4),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        Text(
                          _formatDate(notification.timestamp),
                          style: TextStyle(fontSize: 10, color: subColor),
                        ),
                        const Spacer(),
                        // Explicit per-item read control. Read notifications
                        // stay in history — only the styling changes.
                        if (unread)
                          GestureDetector(
                            onTap: onMarkRead,
                            child: Text('Mark as read',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: color)),
                          )
                        else
                          Text('Read',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: subColor)),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
