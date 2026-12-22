import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import 'linux_portal_brightness_provider.dart';
import 'system_material_theme.dart';
import 'tokens.dart';

/// Injectable service provider for loading and watching system Material You
/// palettes (overridable in widget/unit tests).
final systemMaterialThemeServiceProvider = Provider<SystemMaterialThemeService>(
  (ref) => const SystemMaterialThemeService(),
);

/// Holds the active live [SystemMaterialPalette] when
/// [AppThemeMode.materialYou] is selected (or once preloaded for Settings
/// previews). Automatically starts/stops filesystem watchers on Linux.
final systemMaterialThemeProvider =
    NotifierProvider<SystemMaterialThemeNotifier, SystemMaterialPalette?>(
      SystemMaterialThemeNotifier.new,
    );

class SystemMaterialThemeNotifier extends Notifier<SystemMaterialPalette?> {
  // Cancelled in ref.onDispose(_stopWatching) and before each re-subscription.
  // ignore: cancel_subscriptions
  StreamSubscription<SystemMaterialPalette>? _watchSub;
  int _loadGeneration = 0;

  @override
  SystemMaterialPalette? build() {
    final prefs = ref.watch(
      settingsProvider.select(
        (s) => (
          s.themeMode,
          s.followSystemTheme,
          s.lightThemeMode,
          s.darkThemeMode,
          s.accent,
        ),
      ),
    );
    final portalBrightness = ref.watch(linuxPortalBrightnessProvider);
    final effectiveBrightness = resolvePlatformBrightness(portalBrightness);
    final mode = prefs.$2
        ? (effectiveBrightness == Brightness.light ? prefs.$3 : prefs.$4)
        : prefs.$1;
    final accent = prefs.$5;

    ref.onDispose(_stopWatching);
    _stopWatching();

    if (mode.isMaterialYou) {
      unawaited(
        _loadAndWatch(accent, forceDark: mode == AppThemeMode.materialYouAmoled),
      );
    }

    return null;
  }

  void _stopWatching() {
    final sub = _watchSub;
    _watchSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
  }

  Future<void> _loadAndWatch(AppAccent accent, {required bool forceDark}) async {
    final gen = ++_loadGeneration;
    final service = ref.read(systemMaterialThemeServiceProvider);

    Brightness currentBrightness() => forceDark
        ? Brightness.dark
        : resolvePlatformBrightness(ref.read(linuxPortalBrightnessProvider));

    Color fallbackSeed() => currentBrightness() == Brightness.light
        ? accent.lightColor
        : accent.color;

    try {
      final initial = await service.loadCurrent(
        brightness: currentBrightness(),
        fallbackSeed: fallbackSeed(),
      );
      if (!ref.mounted || gen != _loadGeneration) return;
      state = initial;
    } catch (_) {
      // Fallback gracefully — buildAppTheme still produces a valid palette.
    }

    if (!ref.mounted || gen != _loadGeneration) return;
    _stopWatching();
    _watchSub = service
        .watch(
          brightnessProvider: currentBrightness,
          fallbackSeedProvider: fallbackSeed,
        )
        .listen(
          (palette) {
            if (!ref.mounted || gen != _loadGeneration) return;
            if (state != palette) {
              state = palette;
            }
          },
          onError: (_) {},
        );
  }

  /// Re-reads the system palette (e.g. after platform brightness change or app
  /// resume from background).
  Future<void> refresh() async {
    final settings = ref.read(settingsProvider);
    final effectiveBrightness = resolvePlatformBrightness(
      ref.read(linuxPortalBrightnessProvider),
    );
    final activeMode = settings.effectiveThemeModeFor(effectiveBrightness);
    if (!activeMode.isMaterialYou) return;
    final service = ref.read(systemMaterialThemeServiceProvider);
    final forceDark = activeMode == AppThemeMode.materialYouAmoled;
    final brightness = forceDark ? Brightness.dark : effectiveBrightness;
    final seed = brightness == Brightness.light
        ? settings.accent.lightColor
        : settings.accent.color;
    try {
      final next = await service.loadCurrent(
        brightness: brightness,
        fallbackSeed: seed,
      );
      if (!ref.mounted) return;
      if (state != next) {
        state = next;
      }
    } catch (_) {}
  }
}
