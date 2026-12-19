import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// User preference for 10-foot / leanback TV mode.
enum TvModePreference {
  auto('auto', 'Auto'),
  on('on', 'On'),
  off('off', 'Off');

  const TvModePreference(this.id, this.label);
  final String id;
  final String label;

  static TvModePreference fromId(String? id) => values.firstWhere(
    (e) => e.id == id,
    orElse: () => TvModePreference.auto,
  );
}

/// Detects whether the current device is running on Android TV / Leanback.
class TvPlatformDetector {
  TvPlatformDetector._();

  static const MethodChannel _channel = MethodChannel(
    'com.pulsar.kikite/platform_mode',
  );

  static bool? _cachedIsAndroidTv;
  static Future<bool>? _pending;

  /// Returns `true` if running on Android TV (via `UiModeManager` or
  /// `PackageManager.FEATURE_LEANBACK`). Cached after the first query and
  /// returns `false` on non-Android platforms or when the platform channel is
  /// unavailable (e.g. headless tests).
  static Future<bool> isAndroidTv() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return Future<bool>.value(false);
    }
    final cached = _cachedIsAndroidTv;
    if (cached != null) return Future<bool>.value(cached);
    return _pending ??= _queryIsAndroidTv();
  }

  static Future<bool> _queryIsAndroidTv() async {
    try {
      final result = await _channel.invokeMethod<bool>('isTelevision');
      final isTv = result == true;
      _cachedIsAndroidTv = isTv;
      return isTv;
    } on MissingPluginException {
      _cachedIsAndroidTv = false;
      return false;
    } on PlatformException {
      _cachedIsAndroidTv = false;
      return false;
    } finally {
      _pending = null;
    }
  }

  @visibleForTesting
  static void resetCacheForTest() {
    _cachedIsAndroidTv = null;
    _pending = null;
  }
}
