import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:kikite/core/logging/app_logger.dart';

import 'web_settings.dart';

void _logWebSettingsWarn(String message) {
  debugPrint(AppLogger.redactText('[web-settings] WARN $message'));
}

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
  } catch (e) {
    // Ignore malformed JS config object and fall back to normal onboarding.
    _logWebSettingsWarn('Ignoring malformed JS runtime settings object: $e');
  }
  return const WebRuntimeSettings();
}

const Set<String> _allowedExternalSchemes = {
  'kikite',
  'kikitedev',
  'onzoku',
  'onzokudev',
  'https',
  'http',
};

void openExternalUrl(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return;
  final parsed = Uri.tryParse(trimmed);
  if (parsed == null) return;
  final scheme = parsed.scheme.toLowerCase();
  if (!_allowedExternalSchemes.contains(scheme)) return;
  if ((scheme == 'http' || scheme == 'https') && parsed.host.isEmpty) return;
  try {
    final loc = globalContext.getProperty('location'.toJS) as JSObject?;
    loc?.setProperty('href'.toJS, parsed.toString().toJS);
  } catch (e) {
    _logWebSettingsWarn('Failed to navigate to external URL: $e');
  }
}
