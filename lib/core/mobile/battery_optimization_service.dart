import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges Android's battery optimization exemption APIs so background audio
/// playback is protected from OEM / Doze process kills.
class BatteryOptimizationService {
  BatteryOptimizationService._();

  static const MethodChannel _channel = MethodChannel(
    'com.kikite.kikite/battery',
  );

  /// Returns `true` when battery optimizations are already disabled for the
  /// app, on non-Android platforms, or when the platform channel is unavailable
  /// (e.g. unit tests).
  static Future<bool> isExempt() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final result = await _channel.invokeMethod<bool>(
        'isIgnoringBatteryOptimizations',
      );
      return result ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    } catch (_) {
      return true;
    }
  }

  /// Opens Android's system dialog requesting battery optimization exemption
  /// (falling back to the battery optimization settings list).
  ///
  /// Safe no-op returning `false` on non-Android platforms or when unavailable.
  static Future<bool> requestExemption() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestIgnoreBatteryOptimizations',
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
