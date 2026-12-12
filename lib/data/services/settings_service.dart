import 'package:shared_preferences/shared_preferences.dart';

/// Singleton wrapper around SharedPreferences that owns ALL user-tunable
/// settings (theme, accent, language, notifications, default screen, etc.).
///
/// All keys are kept private to this file so the rest of the app must use the
/// strongly typed getters/setters below — no string keys leak outside.
class SettingsService {
  SettingsService._internal();
  static final SettingsService instance = SettingsService._internal();

  SharedPreferences? _prefs;

  // ─────────────────────── Keys ───────────────────────
  static const String _kThemeMode = 'pref.theme_mode';
  static const String _kAccentColor = 'pref.accent_color';
  static const String _kTextScale = 'pref.text_scale';
  static const String _kAnimationsEnabled = 'pref.animations_enabled';

  static const String _kLanguage = 'pref.language';
  static const String _kDateFormat = 'pref.date_format';
  static const String _kDefaultScreen = 'pref.default_screen';

  static const String _kPushEnabled = 'pref.push_enabled';
  static const String _kNotifyAssignments = 'pref.notify.assignments';
  static const String _kNotifyExams = 'pref.notify.exams';
  static const String _kNotifyFees = 'pref.notify.fees';
  static const String _kNotifyPolls = 'pref.notify.polls';
  static const String _kNotifyPlacements = 'pref.notify.placements';
  static const String _kQuietHoursStart = 'pref.quiet_hours.start';

  /// Auth: whether the persistent Supabase session may survive app restarts.
  /// Only this HARMLESS preference is stored — never credentials.
  static const String _kStaySignedIn = 'pref.stay_signed_in';
  static const String _kQuietHoursEnd = 'pref.quiet_hours.end';
  static const String _kQuietHoursEnabled = 'pref.quiet_hours.enabled';

  static const String _kBiometricLogin = 'pref.biometric_login';

  // ─────────────────────── Defaults ───────────────────────
  static const String defaultThemeMode = 'system';
  static const int defaultAccentColorValue = 0xFF1565C0; // AppColors.primary
  static const double defaultTextScale = 1.0;
  static const bool defaultAnimationsEnabled = true;

  static const String defaultLanguage = 'en';
  static const String defaultDateFormat = 'dd MMM yyyy';
  static const String defaultScreen = '/home';

  static const bool defaultPushEnabled = true;
  static const bool defaultNotifyAssignments = true;
  static const bool defaultNotifyExams = true;
  static const bool defaultNotifyFees = true;
  static const bool defaultNotifyPolls = true;
  static const bool defaultNotifyPlacements = true;
  static const bool defaultQuietHoursEnabled = false;
  static const String defaultQuietHoursStart = '22:00';
  static const String defaultQuietHoursEnd = '07:00';

  static const bool defaultBiometricLogin = false;

  // ─────────────────────── Init ───────────────────────
  /// Must be called once during app bootstrap (e.g. in `main()`).
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Internal accessor that auto-initializes if `init()` was somehow skipped.
  Future<SharedPreferences> _p() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  // ─────────────────────── Theme Mode ───────────────────────
  /// Returns one of: 'light', 'dark', 'system'. Falls back to default.
  Future<String> getThemeMode() async {
    final p = await _p();
    return p.getString(_kThemeMode) ?? defaultThemeMode;
  }

  Future<void> setThemeMode(String mode) async {
    final p = await _p();
    await p.setString(_kThemeMode, mode);
  }

  // ─────────────────────── Accent Color ───────────────────────
  Future<int> getAccentColorValue() async {
    final p = await _p();
    return p.getInt(_kAccentColor) ?? defaultAccentColorValue;
  }

  Future<void> setAccentColorValue(int argb) async {
    final p = await _p();
    await p.setInt(_kAccentColor, argb);
  }

  // ─────────────────────── Text Scale ───────────────────────
  Future<double> getTextScale() async {
    final p = await _p();
    return p.getDouble(_kTextScale) ?? defaultTextScale;
  }

  Future<void> setTextScale(double scale) async {
    final p = await _p();
    await p.setDouble(_kTextScale, scale);
  }

  // ─────────────────────── Animations ───────────────────────
  Future<bool> getAnimationsEnabled() async {
    final p = await _p();
    return p.getBool(_kAnimationsEnabled) ?? defaultAnimationsEnabled;
  }

  Future<void> setAnimationsEnabled(bool enabled) async {
    final p = await _p();
    await p.setBool(_kAnimationsEnabled, enabled);
  }

  // ─────────────────────── Stay Signed In (auth preference) ───────────────
  /// Default true — matches supabase_flutter's persistent-session behavior.
  Future<bool> getStaySignedIn() async {
    final p = await _p();
    return p.getBool(_kStaySignedIn) ?? true;
  }

  Future<void> setStaySignedIn(bool value) async {
    final p = await _p();
    await p.setBool(_kStaySignedIn, value);
  }

  // ─────────────────────── Language ───────────────────────
  Future<String> getLanguage() async {
    final p = await _p();
    return p.getString(_kLanguage) ?? defaultLanguage;
  }

  Future<void> setLanguage(String code) async {
    final p = await _p();
    await p.setString(_kLanguage, code);
  }

  // ─────────────────────── Date Format ───────────────────────
  Future<String> getDateFormat() async {
    final p = await _p();
    return p.getString(_kDateFormat) ?? defaultDateFormat;
  }

  Future<void> setDateFormat(String pattern) async {
    final p = await _p();
    await p.setString(_kDateFormat, pattern);
  }

  // ─────────────────────── Default Screen ───────────────────────
  Future<String> getDefaultScreen() async {
    final p = await _p();
    return p.getString(_kDefaultScreen) ?? defaultScreen;
  }

  Future<void> setDefaultScreen(String route) async {
    final p = await _p();
    await p.setString(_kDefaultScreen, route);
  }

  // ─────────────────────── Notification Prefs ───────────────────────
  Future<NotificationPrefs> getNotificationPrefs() async {
    final p = await _p();
    return NotificationPrefs(
      pushEnabled: p.getBool(_kPushEnabled) ?? defaultPushEnabled,
      assignments: p.getBool(_kNotifyAssignments) ?? defaultNotifyAssignments,
      exams: p.getBool(_kNotifyExams) ?? defaultNotifyExams,
      fees: p.getBool(_kNotifyFees) ?? defaultNotifyFees,
      polls: p.getBool(_kNotifyPolls) ?? defaultNotifyPolls,
      placements:
          p.getBool(_kNotifyPlacements) ?? defaultNotifyPlacements,
      quietHoursEnabled:
          p.getBool(_kQuietHoursEnabled) ?? defaultQuietHoursEnabled,
      quietHoursStart:
          p.getString(_kQuietHoursStart) ?? defaultQuietHoursStart,
      quietHoursEnd: p.getString(_kQuietHoursEnd) ?? defaultQuietHoursEnd,
    );
  }

  Future<void> setNotificationPrefs(NotificationPrefs prefs) async {
    final p = await _p();
    await p.setBool(_kPushEnabled, prefs.pushEnabled);
    await p.setBool(_kNotifyAssignments, prefs.assignments);
    await p.setBool(_kNotifyExams, prefs.exams);
    await p.setBool(_kNotifyFees, prefs.fees);
    await p.setBool(_kNotifyPolls, prefs.polls);
    await p.setBool(_kNotifyPlacements, prefs.placements);
    await p.setBool(_kQuietHoursEnabled, prefs.quietHoursEnabled);
    await p.setString(_kQuietHoursStart, prefs.quietHoursStart);
    await p.setString(_kQuietHoursEnd, prefs.quietHoursEnd);
  }

  // ─────────────────────── Privacy / Biometrics ───────────────────────
  Future<bool> getBiometricLogin() async {
    final p = await _p();
    return p.getBool(_kBiometricLogin) ?? defaultBiometricLogin;
  }

  Future<void> setBiometricLogin(bool enabled) async {
    final p = await _p();
    await p.setBool(_kBiometricLogin, enabled);
  }

  // ─────────────────────── Reset ───────────────────────
  /// Wipe every preference back to its documented default.
  Future<void> clearAll() async {
    final p = await _p();
    await p.remove(_kThemeMode);
    await p.remove(_kAccentColor);
    await p.remove(_kTextScale);
    await p.remove(_kAnimationsEnabled);
    await p.remove(_kLanguage);
    await p.remove(_kDateFormat);
    await p.remove(_kDefaultScreen);
    await p.remove(_kPushEnabled);
    await p.remove(_kNotifyAssignments);
    await p.remove(_kNotifyExams);
    await p.remove(_kNotifyFees);
    await p.remove(_kNotifyPolls);
    await p.remove(_kNotifyPlacements);
    await p.remove(_kQuietHoursEnabled);
    await p.remove(_kQuietHoursStart);
    await p.remove(_kQuietHoursEnd);
    await p.remove(_kBiometricLogin);
  }
}

/// Strongly typed snapshot of the notification settings.
class NotificationPrefs {
  final bool pushEnabled;
  final bool assignments;
  final bool exams;
  final bool fees;
  final bool polls;
  final bool placements;
  final bool quietHoursEnabled;
  final String quietHoursStart; // "HH:mm"
  final String quietHoursEnd; // "HH:mm"

  const NotificationPrefs({
    required this.pushEnabled,
    required this.assignments,
    required this.exams,
    required this.fees,
    required this.polls,
    required this.placements,
    required this.quietHoursEnabled,
    required this.quietHoursStart,
    required this.quietHoursEnd,
  });

  NotificationPrefs copyWith({
    bool? pushEnabled,
    bool? assignments,
    bool? exams,
    bool? fees,
    bool? polls,
    bool? placements,
    bool? quietHoursEnabled,
    String? quietHoursStart,
    String? quietHoursEnd,
  }) {
    return NotificationPrefs(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      assignments: assignments ?? this.assignments,
      exams: exams ?? this.exams,
      fees: fees ?? this.fees,
      polls: polls ?? this.polls,
      placements: placements ?? this.placements,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
    );
  }
}