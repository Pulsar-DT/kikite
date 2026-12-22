import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'theme_bootstrap_cache.dart';

const String _kWebBootTheme = 'kikite.boot.theme';
const String _kWebBootFollowSystemTheme = 'kikite.boot.followSystemTheme';
const String _kWebBootLightTheme = 'kikite.boot.lightTheme';
const String _kWebBootDarkTheme = 'kikite.boot.darkTheme';
const String _kWebBootAccent = 'kikite.boot.accent';
const String _kWebBootAmbience = 'kikite.boot.ambience';
const String _kWebBootShowVisualizer = 'kikite.boot.showVisualizer';
const String _kWebBootLocale = 'kikite.boot.locale';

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

void _removeKey(JSObject storage, String key) {
  try {
    storage.callMethod<JSAny?>('removeItem'.toJS, key.toJS);
  } catch (_) {
    // Ignore private-browsing storage errors.
  }
}

BootAppearanceCache readBootAppearanceSync() {
  try {
    final storage = _localStorage();
    if (storage == null) return const BootAppearanceCache();
    final themeId = _readKey(storage, _kWebBootTheme);
    final rawFollow = _readKey(storage, _kWebBootFollowSystemTheme);
    final lightThemeId = _readKey(storage, _kWebBootLightTheme);
    final darkThemeId = _readKey(storage, _kWebBootDarkTheme);
    final accentId = _readKey(storage, _kWebBootAccent);
    final ambienceId = _readKey(storage, _kWebBootAmbience);
    final rawViz = _readKey(storage, _kWebBootShowVisualizer);
    final localeCode = _readKey(storage, _kWebBootLocale);
    return BootAppearanceCache(
      themeId: themeId,
      followSystemTheme: rawFollow == null ? null : rawFollow == 'true',
      lightThemeId: lightThemeId,
      darkThemeId: darkThemeId,
      accentId: accentId,
      ambienceId: ambienceId,
      showVisualizer: rawViz == null ? null : rawViz == 'true',
      localeCode: localeCode,
    );
  } catch (_) {
    return const BootAppearanceCache();
  }
}

void writeBootAppearanceSync({
  String? themeId,
  bool? followSystemTheme,
  String? lightThemeId,
  String? darkThemeId,
  String? accentId,
  String? ambienceId,
  bool? showVisualizer,
  String? localeCode,
}) {
  try {
    final storage = _localStorage();
    if (storage == null) return;
    if (themeId != null && themeId.trim().isNotEmpty) {
      _writeKey(storage, _kWebBootTheme, themeId.trim());
    }
    if (followSystemTheme != null) {
      _writeKey(
        storage,
        _kWebBootFollowSystemTheme,
        followSystemTheme ? 'true' : 'false',
      );
    }
    if (lightThemeId != null && lightThemeId.trim().isNotEmpty) {
      _writeKey(storage, _kWebBootLightTheme, lightThemeId.trim());
    }
    if (darkThemeId != null && darkThemeId.trim().isNotEmpty) {
      _writeKey(storage, _kWebBootDarkTheme, darkThemeId.trim());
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
    if (localeCode != null) {
      final trimmed = localeCode.trim();
      if (trimmed.isEmpty) {
        _removeKey(storage, _kWebBootLocale);
      } else {
        _writeKey(storage, _kWebBootLocale, trimmed);
      }
    }
  } catch (_) {
    // Ignore private-browsing / disabled localStorage errors.
  }
}
