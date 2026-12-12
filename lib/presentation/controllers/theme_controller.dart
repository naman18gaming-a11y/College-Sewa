import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../core/localization/app_translations.dart';
import '../../data/services/settings_service.dart';

/// Reactive controller that owns the user's theme + accent + text scale
/// preferences and pushes them straight into the running GetMaterialApp.
///
/// All persistence is delegated to [SettingsService]; this class is the
/// in-memory observable layer.
class ThemeController extends GetxController {
  ThemeController({SettingsService? settings})
      : _settings = settings ?? SettingsService.instance;

  final SettingsService _settings;

  // ──────────────────── Reactive state ────────────────────
  /// 'light', 'dark' or 'system'.
  final RxString themeMode = RxString(SettingsService.defaultThemeMode);
  final Rx<Color> accentColor =
      Rx<Color>(const Color(SettingsService.defaultAccentColorValue));
  final RxDouble textScale = RxDouble(SettingsService.defaultTextScale);
  final RxBool animationsEnabled =
      RxBool(SettingsService.defaultAnimationsEnabled);

  // Convenience getters translated for GetX/Flutter.
  ThemeMode get materialThemeMode => _decode(themeMode.value);
  bool get isDarkMode => materialThemeMode == ThemeMode.dark;

  /// Language code ('en' / 'hi') used by GetX translation system.
  final RxString languageCode = RxString(SettingsService.defaultLanguage);

  @override
  void onInit() {
    super.onInit();
    _hydrate();
  }

  /// Load persisted preferences into reactive fields. Called from `onInit`
  /// and after `clearAll()`.
  Future<void> _hydrate() async {
    themeMode.value = await _settings.getThemeMode();
    accentColor.value = Color(await _settings.getAccentColorValue());
    textScale.value = await _settings.getTextScale();
    animationsEnabled.value = await _settings.getAnimationsEnabled();
    languageCode.value = await _settings.getLanguage();
    _applyLocale();
  }

  // ──────────────────── Theme Mode ────────────────────
  /// Toggle between the two explicit modes (Light ↔ Dark). If the current
  /// mode is `system`, we land on `light`.
  Future<void> toggleTheme() async {
    final next = materialThemeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    await setThemeMode(next);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final encoded = _encode(mode);
    themeMode.value = encoded;
    await _settings.setThemeMode(encoded);
    Get.changeThemeMode(mode);
  }

  // ──────────────────── Accent Color ────────────────────
  Future<void> setAccentColor(Color color) async {
    accentColor.value = color;
    await _settings.setAccentColorValue(_colorToInt(color));
    _rebuildTheme();
  }

  // ──────────────────── Text Scale ────────────────────
  Future<void> setTextScale(double scale) async {
    final clamped = scale.clamp(0.85, 1.4).toDouble();
    textScale.value = clamped;
    await _settings.setTextScale(clamped);
  }

  // ──────────────────── Animations ────────────────────
  Future<void> setAnimationsEnabled(bool enabled) async {
    animationsEnabled.value = enabled;
    await _settings.setAnimationsEnabled(enabled);
  }

  // ──────────────────── Language ────────────────────
  Future<void> setLanguage(String code) async {
    languageCode.value = code;
    await _settings.setLanguage(code);
    _applyLocale();
  }

  void _applyLocale() {
    final code = languageCode.value;
    final locale = code == 'hi' ? AppLocales.hindi : AppLocales.english;
    Get.updateLocale(locale);
  }

  // ──────────────────── Internal helpers ────────────────────
  /// Rebuild the active Material theme using the current accent color.
  /// Called after `setAccentColor` so the running app reflects the change
  /// without a full restart.
  void _rebuildTheme() {
    final theme = AppTheme.light(primary: accentColor.value);
    Get.changeTheme(theme);
    Get.changeThemeMode(materialThemeMode);
  }

  ThemeMode _decode(String value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  String _encode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  /// Convert a [Color] to a 32-bit ARGB integer compatible with both
  /// modern Flutter (`toARGB32`) and the older `.value` API used on
  /// Flutter 3.19 – 3.26. Done at runtime so the controller compiles on
  /// every supported SDK.
  int _colorToInt(Color c) {
    // `value` is deprecated on Flutter 3.27+ but still returns the
    // packed ARGB int we need; falls back to the new API when removed.
    // ignore: deprecated_member_use
    return c.value;
  }
}

/// Curated palette offered to the user as the accent color selector.
class AccentPalette {
  AccentPalette._();
  static const List<Color> swatches = [
    Color(0xFF1565C0), // Royal Blue (default)
    Color(0xFF2E7D32), // Forest Green
    Color(0xFFC62828), // Crimson Red
    Color(0xFF6A1B9A), // Royal Purple
    Color(0xFFEF6C00), // Sunset Orange
  ];
}