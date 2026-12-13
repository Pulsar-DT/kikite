import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Platform-guarded tactile feedback helper matching mobile native feel
/// without firing extraneous haptic channel calls on desktop or web.
abstract final class AppHaptics {
  static bool? debugEnabledOverride;

  static bool get isSupported =>
      debugEnabledOverride ??
      (!kIsWeb && (Platform.isAndroid || Platform.isIOS));

  static void light() {
    if (isSupported) unawaited(HapticFeedback.lightImpact());
  }

  static void medium() {
    if (isSupported) unawaited(HapticFeedback.mediumImpact());
  }

  static void heavy() {
    if (isSupported) unawaited(HapticFeedback.heavyImpact());
  }

  static void selection() {
    if (isSupported) unawaited(HapticFeedback.selectionClick());
  }
}
