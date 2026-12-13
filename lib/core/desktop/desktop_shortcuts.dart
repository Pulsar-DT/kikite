import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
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
  DesktopShortcutDescriptor('F', 'Toggle expanded / fullscreen player'),
  DesktopShortcutDescriptor('Esc', 'Step back player view'),
];

/// Returns `true` when running on a desktop operating system (`Linux`, `Windows`, `macOS`).
bool get isDesktopOS =>
    !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

KeyEventResult handleDesktopKeyEvent({
  required KeyEvent event,
  required BuildContext context,
  required WidgetRef ref,
  required bool hasTrack,
  required bool Function() isTextInputFocused,
  required double Function() getPreMuteVolume,
  required void Function(double volume) setPreMuteVolume,
}) {
  if (!isDesktopOS && !kIsWeb) return KeyEventResult.ignored;
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
    return KeyEventResult.ignored;
  }
  if (isTextInputFocused()) return KeyEventResult.ignored;

  final hw = HardwareKeyboard.instance;
  if (hw.isControlPressed || hw.isAltPressed || hw.isMetaPressed) {
    return KeyEventResult.ignored;
  }

  final isRepeat = event is KeyRepeatEvent;
  final key = event.logicalKey;
  final shift = hw.isShiftPressed;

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

  if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyK) {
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
