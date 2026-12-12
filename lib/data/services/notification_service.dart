import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/notification_item.dart';

/// Notification categories with beautiful color coding
enum NotificationCategory {
  academic('academic', 'Academic', Color(0xFF2196F3)),
  placement('placement', 'Placement', Color(0xFF9C27B0)),
  event('event', 'Event', Color(0xFFE91E63)),
  fee('fee', 'Fee', Color(0xFFFF9800)),
  poll('poll', 'Poll', Color(0xFF009688));

  final String key;
  final String label;
  final Color color;

  const NotificationCategory(this.key, this.label, this.color);
}

/// Singleton service for managing notifications.
/// Handles FCM-like token management (stored in SharedPreferences/Supabase),
/// local notifications, sound/vibration settings, and notification categories.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  // Settings
  bool _soundEnabled = true;
  bool _vibrationEnabled = true;
  String? _pushToken;
  String? _currentUserId;

  // Stream controller for new notifications
  final StreamController<NotificationItem> _newNotificationController =
      StreamController<NotificationItem>.broadcast();

  Stream<NotificationItem> get onNewNotification =>
      _newNotificationController.stream;

  // Getters
  bool get soundEnabled => _soundEnabled;
  bool get vibrationEnabled => _vibrationEnabled;
  String? get pushToken => _pushToken;

  /// Initialize the notification service.
  /// Sets up local notifications, requests permissions, and loads settings.
  Future<void> initialize({String? userId}) async {
    _currentUserId = userId;

    // Android initialization
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS initialization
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
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Request permissions
    await _requestPermissions();

    // Load settings
    await _loadSettings();

    // Load or generate push token (would be from FCM in production)
    await _initializePushToken();
  }

  /// Request notification permissions
  Future<bool> _requestPermissions() async {
    // iOS permissions are handled in initialize
    // Android 13+ requires permission
    final androidImpl = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl != null) {
      try {
        final granted = await androidImpl.requestNotificationsPermission();
        return granted ?? false;
      } catch (e) {
        if (kDebugMode) {
          print('Notification permission error: $e');
        }
      }
    }
    return true;
  }

  /// Show a local notification for an event.
  Future<void> showLocalNotification(NotificationItem item) async {
    const androidDetails = AndroidNotificationDetails(
      'college_sewa_default',
      'College Sewa',
      channelDescription: 'Notifications for College Sewa app',
      importance: Importance.high,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      item.hashCode,
      item.title,
      item.body,
      details,
      payload: '${item.category}|${item.route}',
    );

    // Emit to stream
    _newNotificationController.add(item);
  }

  /// Show a simple local notification
  Future<void> showSimpleNotification({
    required String title,
    required String body,
    String? category,
    String? route,
  }) async {
    final item = NotificationItem(
      id: const Uuid().v4(),
      title: title,
      body: body,
      category: category ?? 'general',
      route: route ?? '/notifications',
      timestamp: DateTime.now(),
    );
    await showLocalNotification(item);
  }

  /// Handle notification tap
  void _onNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null) return;

    final parts = payload.split('|');
    if (parts.length == 2) {
      // Navigate to the route
      try {
        // ignore: avoid_dynamic_calls
        // Use a try-catch to prevent navigator not-ready errors
        if (kDebugMode) {
          print('Notification tapped: ${parts[1]}');
        }
      } catch (e) {
        if (kDebugMode) {
          print('Navigation error: $e');
        }
      }
    }
  }

  /// Initialize or generate a push token.
  /// In production this would come from FCM. For now, generate a device-unique ID.
  Future<void> _initializePushToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _pushToken = prefs.getString('push_token');

      if (_pushToken == null) {
        // Generate a unique token (in production, use FCM token)
        _pushToken = 'cs_${const Uuid().v4()}';
        await prefs.setString('push_token', _pushToken!);
      }

      // Save token to user profile in Supabase
      await _saveTokenToUserProfile();
    } catch (e) {
      if (kDebugMode) {
        print('Push token init error: $e');
      }
    }
  }

  /// Save FCM/push token to the user's profile in Supabase
  Future<void> _saveTokenToUserProfile() async {
    if (_pushToken == null || _currentUserId == null) return;

    try {
      final client = Supabase.instance.client;
      await client.from('users').upsert({
        'id': _currentUserId,
        'fcm_token': _pushToken,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      if (kDebugMode) {
        print('Save token to profile error: $e');
      }
      // Non-fatal - the token is still stored locally
    }
  }

  /// Update the current user ID and re-save token
  Future<void> setUser(String? userId) async {
    _currentUserId = userId;
    if (userId != null && _pushToken != null) {
      await _saveTokenToUserProfile();
    }
  }

  /// Load settings from SharedPreferences
  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _soundEnabled = prefs.getBool('notif_sound') ?? true;
      _vibrationEnabled = prefs.getBool('notif_vibration') ?? true;
    } catch (e) {
      if (kDebugMode) {
        print('Load settings error: $e');
      }
    }
  }

  /// Toggle sound setting
  Future<void> setSoundEnabled(bool enabled) async {
    _soundEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('notif_sound', enabled);
    } catch (e) {
      if (kDebugMode) {
        print('Set sound error: $e');
      }
    }
  }

  /// Toggle vibration setting
  Future<void> setVibrationEnabled(bool enabled) async {
    _vibrationEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('notif_vibration', enabled);
    } catch (e) {
      if (kDebugMode) {
        print('Set vibration error: $e');
      }
    }
  }

  /// Cancel a notification by ID
  Future<void> cancelNotification(int id) async {
    await _localNotifications.cancel(id);
  }

  /// Cancel all notifications
  Future<void> cancelAll() async {
    await _localNotifications.cancelAll();
  }

  /// Get the list of supported categories
  List<NotificationCategory> get categories => NotificationCategory.values;

  /// Dispose
  void dispose() {
    _newNotificationController.close();
  }
}
