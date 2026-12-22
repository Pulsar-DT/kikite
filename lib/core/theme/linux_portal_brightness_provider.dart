import 'dart:async';
import 'dart:ui' show Brightness, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'linux_portal_brightness.dart';

/// Optional preloaded initial Linux portal brightness seeded in `main()` before
/// `runApp` so cold-start doesn't flash Light mode on a Dark Linux desktop.
final linuxPortalInitialBrightnessProvider = Provider<Brightness?>(
  (ref) => null,
);

/// Injectable service provider for reading/watching the Linux XDG Desktop
/// Portal color-scheme preference (overridable in unit/widget tests).
final linuxPortalBrightnessServiceProvider =
    Provider<LinuxPortalBrightnessService>(
      (ref) => const LinuxPortalBrightnessService(),
    );

/// Live OS light/dark brightness reported by the Linux XDG Desktop Portal
/// (`org.freedesktop.appearance` `color-scheme`).
///
/// Returns `null` on non-Linux platforms, web, widget tests (`FLUTTER_TEST`),
/// or when the desktop reports "no preference", in which case callers fall back
/// to Flutter's [PlatformDispatcher.instance.platformBrightness] /
/// [ThemeMode.system].
final linuxPortalBrightnessProvider =
    NotifierProvider<LinuxPortalBrightnessNotifier, Brightness?>(
      LinuxPortalBrightnessNotifier.new,
    );

class LinuxPortalBrightnessNotifier extends Notifier<Brightness?> {
  // Cancelled in ref.onDispose(_stopWatching).
  // ignore: cancel_subscriptions
  StreamSubscription<Brightness?>? _sub;

  @override
  Brightness? build() {
    final initial = ref.watch(linuxPortalInitialBrightnessProvider);
    final service = ref.watch(linuxPortalBrightnessServiceProvider);
    ref.onDispose(_stopWatching);
    _stopWatching();
    unawaited(_initAndWatch(service));
    return initial;
  }

  void _stopWatching() {
    final sub = _sub;
    _sub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
  }

  Future<void> _initAndWatch(LinuxPortalBrightnessService service) async {
    _sub = service.watch().listen(
      (next) {
        if (!ref.mounted) return;
        if (state != next) {
          state = next;
        }
      },
      onError: (_) {},
    );

    try {
      final current = await service.readCurrent();
      if (!ref.mounted) return;
      if (state != current) {
        state = current;
      }
    } catch (_) {}
  }
}

/// Resolves the effective OS brightness, preferring [portalBrightness] when
/// reported by the Linux XDG Desktop Portal and otherwise falling back to
/// [dispatcherBrightness] (typically `PlatformDispatcher.instance.platformBrightness`).
Brightness resolvePlatformBrightness(
  Brightness? portalBrightness, [
  Brightness? dispatcherBrightness,
]) =>
    portalBrightness ??
    dispatcherBrightness ??
    PlatformDispatcher.instance.platformBrightness;

/// Resolves the [ThemeMode] passed to [MaterialApp.router].
///
/// When [followSystem] is false, `MaterialApp.theme` already holds the fixed
/// chosen theme, so `ThemeMode.light` is used. When [followSystem] is true and
/// the Linux XDG Desktop Portal has reported an explicit brightness, returns
/// [ThemeMode.dark] or [ThemeMode.light] directly because Linux Wayland+Vulkan
/// (`ivi-homescreen`) does not synthesize `platformBrightness` from XDG Portal.
/// Otherwise returns [ThemeMode.system] for native platform brightness handling.
ThemeMode resolveAppThemeMode({
  required bool followSystem,
  required Brightness? portalBrightness,
}) {
  if (!followSystem) return ThemeMode.light;
  return switch (portalBrightness) {
    Brightness.dark => ThemeMode.dark,
    Brightness.light => ThemeMode.light,
    null => ThemeMode.system,
  };
}
