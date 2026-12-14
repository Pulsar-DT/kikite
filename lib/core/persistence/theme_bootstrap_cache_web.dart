import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'theme_bootstrap_cache.dart';

const String _kWebBootTheme = 'kikite.boot.theme';
const String _kWebBootAccent = 'kikite.boot.accent';
const String _kWebBootAmbience = 'kikite.boot.ambience';
const String _kWebBootShowVisualizer = 'kikite.boot.showVisualizer';

JSObject? _localStorage() {
  try {
    final storage = globalContext['localStorage'];
    if (storage == null || storage.isUndefinedOrNull) return null;
    return storage as JSObject;
  } catch (_) {
    return null;
  }
}

String? _readKey(JSObject storage, String key) {
  try {
    final raw = storage.callMethod<JSAny?>('getItem'.toJS, key.toJS);
    if (raw == null || raw.isUndefinedOrNull) return null;
    final val = (raw as JSString).toDart.trim();
    return val.isEmpty ? null : val;
  } catch (_) {
    return null;
  }
}

void _writeKey(JSObject storage, String key, String value) {
  try {
    storage.callMethod<JSAny?>('setItem'.toJS, key.toJS, value.toJS);
  } catch (_) {
    // Ignore quota / private-browsing storage errors.
  }
}

BootAppearanceCache readBootAppearanceSync() {
  try {
    final storage = _localStorage();
    if (storage == null) return const BootAppearanceCache();
    final themeId = _readKey(storage, _kWebBootTheme);
    final accentId = _readKey(storage, _kWebBootAccent);
    final ambienceId = _readKey(storage, _kWebBootAmbience);
    final rawViz = _readKey(storage, _kWebBootShowVisualizer);
    return BootAppearanceCache(
      themeId: themeId,
      accentId: accentId,
      ambienceId: ambienceId,
      showVisualizer: rawViz == null ? null : rawViz == 'true',
    );
  } catch (_) {
    return const BootAppearanceCache();
  }
}

void writeBootAppearanceSync({
  String? themeId,
  String? accentId,
  String? ambienceId,
  bool? showVisualizer,
}) {
  try {
    final storage = _localStorage();
    if (storage == null) return;
    if (themeId != null && themeId.trim().isNotEmpty) {
      _writeKey(storage, _kWebBootTheme, themeId.trim());
    }
    if (accentId != null && accentId.trim().isNotEmpty) {
      _writeKey(storage, _kWebBootAccent, accentId.trim());
    }
    if (ambienceId != null && ambienceId.trim().isNotEmpty) {
      _writeKey(storage, _kWebBootAmbience, ambienceId.trim());
    }
    if (showVisualizer != null) {
      _writeKey(
        storage,
        _kWebBootShowVisualizer,
        showVisualizer ? 'true' : 'false',
      );
    }
  } catch (_) {
    // Ignore private-browsing / disabled localStorage errors.
  }
}
