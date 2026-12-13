import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

/// Synchronizes the Android launcher icon alias with the active [AppAccent].
class AppIconService {
  AppIconService._();

  static const MethodChannel _channel = MethodChannel('kikite/app_icon');

  static Future<void> syncLauncherIcon({
    required bool enabled,
    required AppAccent accent,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final target = enabled ? accent.id : AppAccent.teal.id;
    try {
      await _channel.invokeMethod<void>('setAccentIcon', target);
    } on MissingPluginException {
      // Headless unit/widget tests do not register platform channels.
    } on PlatformException {
      // Best-effort sync; avoid disrupting theme updates on OEM quirks.
    }
  }
}
