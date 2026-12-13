import 'package:flutter/foundation.dart';

import 'web_settings_stub.dart'
    if (dart.library.js_interop) 'web_settings_web.dart' as impl;

/// Runtime configuration injected into Web builds via `settings.js`
/// (`window.__KIKITE_SETTINGS__` / `window.__DINO_SETTINGS__`).
@immutable
class WebRuntimeSettings {
  const WebRuntimeSettings({
    this.serverLock = false,
    this.serverUrl = '',
    this.serverName = 'Onzoku',
    this.username = '',
    this.password = '',
    this.apiKey = '',
  });

  final bool serverLock;
  final String serverUrl;
  final String serverName;
  final String username;
  final String password;
  final String apiKey;

  String get effectiveServerUrl {
    final trimmed = serverUrl.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (kIsWeb && serverLock) {
      return Uri.base.origin;
    }
    return '';
  }

  bool get hasAutoLogin =>
      serverLock &&
      effectiveServerUrl.isNotEmpty &&
      (apiKey.trim().isNotEmpty ||
          (username.trim().isNotEmpty && password.isNotEmpty));

  factory WebRuntimeSettings.fromMap(Map<String, Object?> raw) {
    bool asBool(Object? v) => switch (v) {
      bool b => b,
      String s => s.toLowerCase() == 'true' || s == '1',
      num n => n != 0,
      _ => false,
    };
    String asStr(Object? v) => v == null ? '' : v.toString().trim();

    final name = asStr(raw['serverName']);
    return WebRuntimeSettings(
      serverLock: asBool(raw['serverLock']),
      serverUrl: asStr(raw['serverUrl']),
      serverName: name.isEmpty ? 'Onzoku' : name,
      username: asStr(raw['username']),
      password: raw['password']?.toString() ?? '',
      apiKey: asStr(raw['apiKey']),
    );
  }
}

WebRuntimeSettings loadWebRuntimeSettings() => impl.loadWebRuntimeSettings();

void openExternalUrl(String url) => impl.openExternalUrl(url);
