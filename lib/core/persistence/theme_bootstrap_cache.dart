import 'package:flutter/foundation.dart';

import 'theme_bootstrap_cache_stub.dart'
    if (dart.library.js_interop) 'theme_bootstrap_cache_web.dart' as impl;

/// Synchronous appearance snapshot used to hydrate [SettingsNotifier] on
/// frame 0 before asynchronous database/server initialization completes.
@immutable
class BootAppearanceCache {
  const BootAppearanceCache({
    this.themeId,
    this.accentId,
    this.ambienceId,
    this.showVisualizer,
  });

  final String? themeId;
  final String? accentId;
  final String? ambienceId;
  final bool? showVisualizer;

  bool get isEmpty =>
      themeId == null &&
      accentId == null &&
      ambienceId == null &&
      showVisualizer == null;
}

/// Reads the cached appearance synchronously (from `window.localStorage` on
/// Web; returns an empty cache on Native where SQLite is preloaded before
/// `runApp`).
BootAppearanceCache readBootAppearanceSync() => impl.readBootAppearanceSync();

/// Persists appearance fields synchronously to the platform boot cache (on Web
/// this writes to `window.localStorage`; no-op on Native).
void writeBootAppearanceSync({
  String? themeId,
  String? accentId,
  String? ambienceId,
  bool? showVisualizer,
}) => impl.writeBootAppearanceSync(
  themeId: themeId,
  accentId: accentId,
  ambienceId: ambienceId,
  showVisualizer: showVisualizer,
);
