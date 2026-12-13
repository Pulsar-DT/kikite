import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../logging/app_logger.dart';

/// Manages the mobile screen wake lock (`WakelockPlus`) so the screen stays on
/// only when on Android/iOS, the user opted in, and audio is actively playing.
class MobileWakeLockService {
  MobileWakeLockService({
    Future<void> Function()? enableFn,
    Future<void> Function()? disableFn,
    this.isSupportedOverride,
    AppLogger? logger,
  }) : _enable = enableFn ?? WakelockPlus.enable,
       _disable = disableFn ?? WakelockPlus.disable,
       _log = logger;

  final Future<void> Function() _enable;
  final Future<void> Function() _disable;
  final bool? isSupportedOverride;
  final AppLogger? _log;

  bool _enabled = false;
  bool _disposed = false;

  bool get isSupported {
    final override = isSupportedOverride;
    if (override != null) return override;
    if (kIsWeb) return false;
    if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  bool get isActive => _enabled;

  /// Updates the wake lock idempotently based on [settingEnabled] and [isPlaying].
  Future<void> sync({
    required bool settingEnabled,
    required bool isPlaying,
  }) async {
    if (_disposed || !isSupported) return;
    final desired = settingEnabled && isPlaying;
    if (desired == _enabled) return;
    _enabled = desired;
    try {
      if (desired) {
        await _enable();
      } else {
        await _disable();
      }
    } catch (e) {
      _enabled = !desired;
      _log?.warn('[wake-lock] Mobile wakelock toggle failed: $e');
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    if (_enabled && isSupported) {
      _enabled = false;
      try {
        await _disable();
      } catch (e) {
        _log?.warn('[wake-lock] Mobile wakelock disable on dispose failed: $e');
      }
    }
  }
}
