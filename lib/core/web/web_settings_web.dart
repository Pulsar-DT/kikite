import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'web_settings.dart';

WebRuntimeSettings loadWebRuntimeSettings() {
  try {
    final raw =
        globalContext.getProperty('__KIKITE_SETTINGS__'.toJS) ??
        globalContext.getProperty('__DINO_SETTINGS__'.toJS);
    if (raw == null || raw.isUndefinedOrNull) {
      return const WebRuntimeSettings();
    }
    final dartObj = raw.dartify();
    if (dartObj is Map) {
      final map = <String, Object?>{};
      dartObj.forEach((k, v) {
        if (k != null) {
          map[k.toString()] = v;
        }
      });
      return WebRuntimeSettings.fromMap(map);
    }
  } catch (_) {
    // Ignore malformed JS config object and fall back to normal onboarding.
  }
  return const WebRuntimeSettings();
}

void openExternalUrl(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return;
  try {
    final loc = globalContext.getProperty('location'.toJS) as JSObject?;
    loc?.setProperty('href'.toJS, trimmed.toJS);
  } catch (_) {}
}
