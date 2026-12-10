import 'dart:async';

import 'package:flutter/services.dart';

import 'app_preferences.dart';

/// Centralized haptics. On iOS Flutter forwards these to the system
/// haptic engine; on Android they use the platform's haptic feedback.
class AppHaptics {
  AppHaptics._();

  static void selection() => unawaited(_run(HapticFeedback.selectionClick));
  static void tick() => unawaited(_run(HapticFeedback.selectionClick));
  static void heavy() => unawaited(_run(HapticFeedback.heavyImpact));
  static void warning() => unawaited(_run(HapticFeedback.warningNotification));
  static void light() => unawaited(_run(HapticFeedback.lightImpact));
  static void medium() => unawaited(_run(HapticFeedback.mediumImpact));
  static void success() => unawaited(_run(HapticFeedback.successNotification));
  static void error() => unawaited(_run(HapticFeedback.errorNotification));

  static Future<void> _run(Future<void> Function() feedback) async {
    if (!AppPreferences.hapticsEnabled) return;

    try {
      await feedback();
    } catch (_) {
      // Haptics are optional and must never interrupt the UI.
    }
  }
}
