import 'package:flutter/services.dart';

/// Haptic feedback helpers. Use everywhere for tactile polish.
class HapticUtil {
  HapticUtil._();

  /// Light tap (bottom nav, chips, toggles)
  static Future<void> light() async {
    await HapticFeedback.lightImpact();
  }

  /// Medium tap (primary buttons, card taps)
  static Future<void> medium() async {
    await HapticFeedback.mediumImpact();
  }

  /// Heavy tap (destructive actions, submission)
  static Future<void> heavy() async {
    await HapticFeedback.heavyImpact();
  }

  /// Selection click (toggles, radio buttons)
  static Future<void> selection() async {
    await HapticFeedback.selectionClick();
  }

  /// Error vibration
  static Future<void> error() async {
    await HapticFeedback.vibrate();
  }
}
