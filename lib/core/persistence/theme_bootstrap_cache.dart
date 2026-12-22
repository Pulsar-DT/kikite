import 'package:flutter/foundation.dart';

import 'theme_bootstrap_cache_stub.dart'
    if (dart.library.js_interop) 'theme_bootstrap_cache_web.dart' as impl;

/// Synchronous appearance snapshot used to hydrate [SettingsNotifier] on
/// frame 0 before asynchronous database/server initialization completes.
@immutable
class BootAppearanceCache {
  const BootAppearanceCache({
    this.themeId,
    this.followSystemTheme,
    this.lightThemeId,
    this.darkThemeId,
    this.accentId,
    this.ambienceId,
    this.showVisualizer,
    this.localeCode,
  });

  final String? themeId;
  final bool? followSystemTheme;
  final String? lightThemeId;
  final String? darkThemeId;
  final String? accentId;
  final String? ambienceId;
  final bool? showVisualizer;
  final String? localeCode;

  bool get isEmpty =>
      themeId == null &&
      followSystemTheme == null &&
      lightThemeId == null &&
      darkThemeId == null &&
      accentId == null &&
      ambienceId == null &&
      showVisualizer == null &&
      localeCode == null;
}

/// Reads the cached appearance synchronously (from `window.localStorage` on
/// Web; returns an empty cache on Native where SQLite is preloaded before
/// `runApp`).
BootAppearanceCache readBootAppearanceSync() => impl.readBootAppearanceSync();

/// Persists appearance fields synchronously to the platform boot cache (on Web
/// this writes to `window.localStorage`; no-op on Native).
void writeBootAppearanceSync({
  String? themeId,
  bool? followSystemTheme,
  String? lightThemeId,
  String? darkThemeId,
  String? accentId,
  String? ambienceId,
  bool? showVisualizer,
  String? localeCode,
}) => impl.writeBootAppearanceSync(
  themeId: themeId,
  followSystemTheme: followSystemTheme,
  lightThemeId: lightThemeId,
  darkThemeId: darkThemeId,
  accentId: accentId,
  ambienceId: ambienceId,
  showVisualizer: showVisualizer,
  localeCode: localeCode,
);
