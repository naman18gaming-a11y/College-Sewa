import 'package:flutter/material.dart';

/// Premium notification item model for College Sewa.
/// Supports 5 categories with color coding and navigation routes.
class NotificationItem {
  final String id;
  final String title;
  final String body;
  final String category; // academic, placement, event, fee, poll
  final String route; // navigation route when tapped
  final DateTime timestamp;
  final bool isRead;
  final String? iconName;
  final Color? accentColor;

  const NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    this.route = '/notifications',
    required this.timestamp,
    this.isRead = false,
    this.iconName,
    this.accentColor,
  });

  /// Create from JSON (Supabase / mock data).
  ///
  /// The public `notifications` table may have either a `body` column
  /// (newer schema) or a `message` column (legacy schema) — we read
  /// whichever is present. The model tolerates any of `category` /
  /// `route` / `icon_name` being missing.
  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    // `category` lives in `type` on the DB; fall back to 'general'.
    final type = (json['type'] as String?) ?? (json['category'] as String?) ?? 'general';
    final category = type.isEmpty ? 'general' : type;

    // Timestamp: prefer `timestamp`, then `created_at`.
    final tsRaw = (json['timestamp'] as String?) ?? (json['created_at'] as String?);
    final timestamp = tsRaw != null
        ? DateTime.tryParse(tsRaw) ?? DateTime.now()
        : DateTime.now();

    // Body: prefer `body`, fall back to `message` (legacy column).
    final body = (json['body'] as String?) ?? (json['message'] as String?) ?? '';

    return NotificationItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] as String?) ?? '',
      body: body,
      category: category,
      route: (json['route'] as String?) ?? '/notifications',
      timestamp: timestamp,
      isRead: (json['is_read'] as bool?) ?? false,
      iconName: (json['icon_name'] as String?) ?? _categoryToIcon(category),
      accentColor: _categoryToColor(category),
    );
  }

  /// Category to beautiful accent color mapping
  static Color? _categoryToColor(String category) {
    switch (category) {
      case 'academic':
        return const Color(0xFF2196F3); // Blue
      case 'placement':
        return const Color(0xFF9C27B0); // Purple
      case 'event':
        return const Color(0xFFE91E63); // Pink
      case 'fee':
        return const Color(0xFFFF9800); // Orange
      case 'poll':
        return const Color(0xFF009688); // Teal
      default:
        return const Color(0xFF1565C0);
    }
  }

  /// Category icon mapping
  static String _categoryToIcon(String category) {
    switch (category) {
      case 'academic':
        return 'Icons.school_rounded';
      case 'placement':
        return 'Icons.business_center_rounded';
      case 'event':
        return 'Icons.event_available_rounded';
      case 'fee':
        return 'Icons.account_balance_wallet_rounded';
      case 'poll':
        return 'Icons.poll_rounded';
      default:
        return 'Icons.notifications_rounded';
    }
  }

  /// Get accent color based on category
  Color get colorAccent => accentColor ?? _categoryToColor(category) ?? const Color(0xFF2196F3);

  /// Get icon data based on category
  String get iconLabel => iconName ?? _categoryToIcon(category);

  /// Convert to JSON for storage
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'category': category,
        'route': route,
        'timestamp': timestamp.toIso8601String(),
        'is_read': isRead,
        'icon_name': iconName,
      };

  /// Copy with new values
  NotificationItem copyWith({
    String? id,
    String? title,
    String? body,
    String? category,
    String? route,
    DateTime? timestamp,
    bool? isRead,
    String? iconName,
    Color? accentColor,
  }) {
    return NotificationItem(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      category: category ?? this.category,
      route: route ?? this.route,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      iconName: iconName ?? this.iconName,
      accentColor: accentColor ?? this.accentColor,
    );
  }
}
