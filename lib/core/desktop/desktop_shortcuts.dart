import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/shell.dart';
import '../../features/player/player_widgets.dart';
import '../theme/tokens.dart';

/// Descriptor shown in Settings -> Desktop -> Keyboard Shortcuts.
@immutable
class DesktopShortcutDescriptor {
  const DesktopShortcutDescriptor(this.keys, this.action);

  final String keys;
  final String action;
}

/// Complete list of global desktop shortcuts.
const List<DesktopShortcutDescriptor> desktopShortcutReference = [
  DesktopShortcutDescriptor('Space / K', 'Play / Pause'),
  DesktopShortcutDescriptor('Left / Right', 'Seek -5s / +5s'),
  DesktopShortcutDescriptor('J / L', 'Seek -10s / +10s'),
  DesktopShortcutDescriptor('Shift + Left / Right', 'Previous / Next track'),
  DesktopShortcutDescriptor('Up / Down', 'Volume +5% / -5%'),
  DesktopShortcutDescriptor('M', 'Mute / Unmute'),
  DesktopShortcutDescriptor('S', 'Toggle shuffle'),
  DesktopShortcutDescriptor('R', 'Cycle repeat mode'),
  DesktopShortcutDescriptor('Q', 'Toggle queue panel'),
  DesktopShortcutDescriptor('F', 'Toggle expanded / fullscreen player'),
  DesktopShortcutDescriptor('Ctrl/Cmd + K or /', 'Command Center / Search'),
  DesktopShortcutDescriptor('Alt + Left / Right', 'Navigate back / forward'),
  DesktopShortcutDescriptor('Esc', 'Step back player view'),
];

/// Returns `true` when running on a desktop operating system (`Linux`, `Windows`, `macOS`).
bool get isDesktopOS =>
    !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

bool _isModalOverlayRoute(Route<dynamic>? route) =>
    route is PopupRoute || (route is ModalRoute && route is! PageRoute);

/// Returns `true` when a modal dialog, bottom sheet, or popup menu is currently open.
bool _isModalRouteOpen(BuildContext? ctx) {
  final focusCtx = FocusManager.instance.primaryFocus?.context;
  if (focusCtx != null) {
    final focusRoute = ModalRoute.of(focusCtx);
    if (_isModalOverlayRoute(focusRoute)) {
      return true;
    }
  }

  final nav =
      rootNavigatorKey.currentState ??
      (ctx != null ? Navigator.maybeOf(ctx) : null);
  if (nav != null && nav.canPop()) {
    Route<dynamic>? topRoute;
    nav.popUntil((route) {
      topRoute = route;
      return true;
    });
    if (_isModalOverlayRoute(topRoute)) {
      return true;
    }
  }

  return false;
}

bool _isInteractiveWidget(Widget widget) =>
    widget is ButtonStyleButton ||
    widget is IconButton ||
    widget is InkWell ||
    widget is Switch ||
    widget is Checkbox ||
    widget is Radio ||
    widget is Slider ||
    widget is DropdownButton ||
    widget is PopupMenuButton ||
    widget is MenuItemButton ||
    widget is EditableText;

/// Returns `true` when keyboard focus is inside an interactive control that
/// consumes `Space` or arrow keys (buttons, sliders, switches, menus, inputs).
bool _isInteractiveControlFocused() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return false;
  if (_isInteractiveWidget(ctx.widget)) return true;

  var found = false;
  ctx.visitAncestorElements((element) {
    final w = element.widget;
    if (_isInteractiveWidget(w)) {
      found = true;
      return false;
    }
    if (w is Navigator || w is FocusScope) {
      return false;
    }
    return true;
  });
  return found;
}

KeyEventResult handleDesktopKeyEvent({
  required KeyEvent event,
  required BuildContext context,
  required WidgetRef ref,
  required bool hasTrack,
  required bool Function() isTextInputFocused,
  required double Function() getPreMuteVolume,
  required void Function(double volume) setPreMuteVolume,
  bool Function()? onNavigateBack,
  bool Function()? onNavigateForward,
}) {
  if (!isDesktopOS && !kIsWeb) return KeyEventResult.ignored;
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
    return KeyEventResult.ignored;
  }
  if (_isModalRouteOpen(context)) {
    return KeyEventResult.ignored;
  }

  final hw = HardwareKeyboard.instance;
  final isRepeat = event is KeyRepeatEvent;
  final key = event.logicalKey;
  final ctrlOrMeta = hw.isControlPressed || hw.isMetaPressed;
  final alt = hw.isAltPressed;
  final shift = hw.isShiftPressed;

  if (!isRepeat &&
      ctrlOrMeta &&
      !alt &&
      !shift &&
      key == LogicalKeyboardKey.keyK) {
    if (ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
      ref.read(playerSurfaceProvider.notifier).collapseToMini();
    }
    final width = MediaQuery.sizeOf(context).width;
    final isDesktopShell = AppLayoutClass.fromWidth(width).isDesktopShell;
    final showTopSearch = ref.read(settingsProvider).showDesktopTopSearchBar;
    if (isDesktopShell && showTopSearch) {
      final navCtx = rootNavigatorKey.currentContext;
      if (navCtx != null && navCtx.mounted) {
        unawaited(showCommandCenterDialog(navCtx, ref));
        return KeyEventResult.handled;
      }
    }
    ref.read(routerProvider).go('/search');
    return KeyEventResult.handled;
  }

  if (isTextInputFocused()) return KeyEventResult.ignored;

  if (!isRepeat &&
      alt &&
      !ctrlOrMeta &&
      !shift &&
      key == LogicalKeyboardKey.arrowLeft) {
    final router = ref.read(routerProvider);
    if (router.canPop()) {
      router.pop();
      return KeyEventResult.handled;
    }
    if (onNavigateBack != null && onNavigateBack()) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  if (!isRepeat &&
      alt &&
      !ctrlOrMeta &&
      !shift &&
      key == LogicalKeyboardKey.arrowRight) {
    if (onNavigateForward != null && onNavigateForward()) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  if (ctrlOrMeta || alt) {
    return KeyEventResult.ignored;
  }

  void seekBy(Duration delta) {
    if (!hasTrack) return;
    final ctrl = ref.read(playbackControllerProvider);
    final dur = ctrl.state.duration;
    final rawTarget = ctrl.state.position + delta;
    final clamped = rawTarget < Duration.zero
        ? Duration.zero
        : (dur > Duration.zero && rawTarget > dur ? dur : rawTarget);
    unawaited(ctrl.seek(clamped));
  }

  void adjustVolume(double delta) {
    final ctrl = ref.read(playbackControllerProvider);
    final next = (ctrl.state.volume + delta).clamp(0.0, 1.0);
    if (next > 0.0) setPreMuteVolume(next);
    unawaited(ctrl.setVolume(next));
    unawaited(ref.read(settingsProvider.notifier).setVolume(next));
  }

  void toggleMute() {
    final ctrl = ref.read(playbackControllerProvider);
    final current = ctrl.state.volume;
    final target = current > 0.001
        ? (() {
            setPreMuteVolume(current);
            return 0.0;
          })()
        : (getPreMuteVolume() > 0.001 ? getPreMuteVolume() : 1.0);
    unawaited(ctrl.setVolume(target));
    unawaited(ref.read(settingsProvider.notifier).setVolume(target));
  }

  if (key == LogicalKeyboardKey.arrowLeft && shift) {
    if (isRepeat || !hasTrack) return KeyEventResult.handled;
    unawaited(ref.read(playbackControllerProvider).previous());
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.arrowRight && shift) {
    if (isRepeat || !hasTrack) return KeyEventResult.handled;
    unawaited(ref.read(playbackControllerProvider).next());
    return KeyEventResult.handled;
  }
  if (shift) return KeyEventResult.ignored;

  final isArrowKey =
      key == LogicalKeyboardKey.arrowLeft ||
      key == LogicalKeyboardKey.arrowRight ||
      key == LogicalKeyboardKey.arrowUp ||
      key == LogicalKeyboardKey.arrowDown;
  if (isArrowKey && _isInteractiveControlFocused()) {
    return KeyEventResult.ignored;
  }

  if (key == LogicalKeyboardKey.arrowLeft) {
    seekBy(const Duration(seconds: -5));
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.arrowRight) {
    seekBy(const Duration(seconds: 5));
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.keyJ) {
    seekBy(const Duration(seconds: -10));
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.keyL) {
    seekBy(const Duration(seconds: 10));
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.arrowUp) {
    adjustVolume(0.05);
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.arrowDown) {
    adjustVolume(-0.05);
    return KeyEventResult.handled;
  }

  if (isRepeat) return KeyEventResult.ignored;

  if (key == LogicalKeyboardKey.space) {
    if (_isInteractiveControlFocused()) return KeyEventResult.ignored;
    if (!hasTrack) return KeyEventResult.ignored;
    unawaited(ref.read(playbackControllerProvider).togglePlayPause());
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.keyK) {
    if (!hasTrack) return KeyEventResult.ignored;
    unawaited(ref.read(playbackControllerProvider).togglePlayPause());
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.keyF) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < AppLayoutClass.compactMax) return KeyEventResult.ignored;
    ref
        .read(playerSurfaceProvider.notifier)
        .cycleDesktopMode(hasTrack: hasTrack);
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.keyM) {
    toggleMute();
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.keyS) {
    if (!hasTrack) return KeyEventResult.ignored;
    unawaited(ref.read(playbackControllerProvider).toggleShuffle());
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.keyR) {
    if (!hasTrack) return KeyEventResult.ignored;
    unawaited(ref.read(playbackControllerProvider).cycleRepeatMode());
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.keyQ) {
    final width = MediaQuery.sizeOf(context).width;
    if (width < AppLayoutClass.compactMax) return KeyEventResult.ignored;
    final surface = ref.read(playerSurfaceProvider);
    if (surface == PlayerSurfaceMode.mini) {
      if (AppLayoutClass.fromWidth(width).isDesktopShell) {
        final open = ref.read(settingsProvider).rightPanelOpen;
        unawaited(
          ref.read(settingsProvider.notifier).setRightPanelOpen(!open),
        );
        return KeyEventResult.handled;
      }
      final navCtx = rootNavigatorKey.currentContext;
      if (navCtx != null && navCtx.mounted) {
        unawaited(showDesktopQueuePopover(navCtx));
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }
  if (key == LogicalKeyboardKey.slash) {
    if (ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
      ref.read(playerSurfaceProvider.notifier).collapseToMini();
    }
    ref.read(routerProvider).go('/search');
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.escape) {
    final surface = ref.read(playerSurfaceProvider);
    if (surface == PlayerSurfaceMode.fullscreen) {
      ref.read(playerSurfaceProvider.notifier).openExpanded();
      return KeyEventResult.handled;
    }
    if (surface == PlayerSurfaceMode.expanded) {
      ref.read(playerSurfaceProvider.notifier).collapseToMini();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  return KeyEventResult.ignored;
}
