import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges to Android's native audio output switcher (`MediaRouter2` on
/// Android 14+ / API 34+, falling back to the system audio/Bluetooth panel on
/// older Android versions).
abstract final class AndroidOutputSwitcher {
  static const MethodChannel _channel = MethodChannel('kikite/output_switcher');

  /// Whether the native Android output switcher is available on this platform.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Opens the system audio output switcher sheet.
  /// Returns `true` if a system switcher or fallback panel was opened.
  static Future<bool> showSystemOutputSwitcher() async {
    if (!isSupported) return false;
    try {
      final shown = await _channel.invokeMethod<bool>('showOutputSwitcher');
      return shown ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
