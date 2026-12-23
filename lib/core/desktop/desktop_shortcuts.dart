import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/shell.dart';
import '../../features/player/player_widgets.dart';
import '../../features/player/track_info_sheet.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/star_rating.dart';
import '../audio/playback_controller.dart';
import '../theme/tokens.dart';
import 'shortcut_bindings.dart';

export 'shortcut_bindings.dart';

class _SearchFocusRequestNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void requestFocus() => state = state + 1;
}

/// Bumped whenever the user presses the global "Focus search / filter"
/// shortcut (`Ctrl/Cmd+F`) so active search/filter inputs can grab focus.
final searchFocusRequestProvider =
    NotifierProvider<_SearchFocusRequestNotifier, int>(
      _SearchFocusRequestNotifier.new,
    );

/// Descriptor shown in Settings -> Desktop -> Keyboard Shortcuts.
@immutable
class DesktopShortcutDescriptor {
  const DesktopShortcutDescriptor(this.keys, this.action);

  final String keys;
  final String action;
}

/// Complete list of default global desktop shortcuts.
const List<DesktopShortcutDescriptor> desktopShortcutReference = [
  DesktopShortcutDescriptor('Space / K', 'Play / Pause'),
  DesktopShortcutDescriptor('Left / Right', 'Seek -5s / +5s'),
  DesktopShortcutDescriptor('J / L', 'Seek -10s / +10s'),
  DesktopShortcutDescriptor('Shift + Left / Right', 'Previous / Next track'),
  DesktopShortcutDescriptor('Up / Down', 'Volume +5% / -5%'),
  DesktopShortcutDescriptor('M', 'Mute / Unmute'),
  DesktopShortcutDescriptor('S', 'Toggle shuffle'),
  DesktopShortcutDescriptor('R', 'Cycle repeat mode'),
  DesktopShortcutDescriptor('H', 'Star / Favorite current track'),
  DesktopShortcutDescriptor('Y', 'Toggle lyrics'),
  DesktopShortcutDescriptor('I', 'Track info & credits'),
  DesktopShortcutDescriptor('Q', 'Toggle queue panel'),
  DesktopShortcutDescriptor('F', 'Toggle expanded / fullscreen player'),
  DesktopShortcutDescriptor('Ctrl/Cmd + F', 'Focus search / filter'),
  DesktopShortcutDescriptor('Ctrl/Cmd + K or /', 'Command Center / Search'),
  DesktopShortcutDescriptor('Alt + Left / Right', 'Navigate back / forward'),
  DesktopShortcutDescriptor('Esc', 'Step back player view'),
];

/// Localized list of default global desktop shortcuts for UI rendering.
List<DesktopShortcutDescriptor> localizedDesktopShortcutReference(
  AppLocalizations l10n,
) => [
  DesktopShortcutDescriptor(l10n.setBShortcutSpaceOrK, l10n.palettePlayPause),
  DesktopShortcutDescriptor('Left / Right', l10n.brwShortcutSeek5s),
  DesktopShortcutDescriptor('J / L', l10n.brwShortcutSeek10s),
  DesktopShortcutDescriptor(
    'Shift + Left / Right',
    l10n.brwShortcutPrevNextTrack,
  ),
  DesktopShortcutDescriptor('Up / Down', l10n.brwShortcutVolume5),
  DesktopShortcutDescriptor('M', l10n.brwShortcutMuteUnmute),
  DesktopShortcutDescriptor('S', l10n.brwShortcutToggleShuffle),
  DesktopShortcutDescriptor('R', l10n.brwShortcutCycleRepeat),
  DesktopShortcutDescriptor('H', l10n.brwShortcutStarTrack),
  DesktopShortcutDescriptor('Y', l10n.brwShortcutToggleLyrics),
  DesktopShortcutDescriptor('I', l10n.brwShortcutTrackInfo),
  DesktopShortcutDescriptor('Q', l10n.coreAShortcutToggleQueuePanel),
  DesktopShortcutDescriptor('F', l10n.coreAShortcutToggleExpandedPlayer),
  DesktopShortcutDescriptor('Ctrl/Cmd + F', l10n.brwShortcutFocusSearch),
  DesktopShortcutDescriptor('Ctrl/Cmd + K / /', l10n.coreAShortcutCommandCenter),
  DesktopShortcutDescriptor('Alt + Left / Right', l10n.brwShortcutNavBackForward),
  DesktopShortcutDescriptor('Esc', l10n.coreAShortcutStepBackPlayerView),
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

Future<bool> _dispatchSystemPopRoute(GoRouter router) async {
  final navCtx = router.routerDelegate.navigatorKey.currentContext;
  if (navCtx != null && navCtx.mounted) {
    final dispatcher = Router.maybeOf(navCtx)?.backButtonDispatcher;
    if (dispatcher is RootBackButtonDispatcher) {
      return dispatcher.didPopRoute();
    }
  }
  return router.routerDelegate.popRoute();
}

/// Executes system Back navigation on desktop/Linux (`XF86Back` / `KEY_BACK`),
/// matching Android's system Back behavior:
/// 1. Pop the top route via [RootBackButtonDispatcher.didPopRoute] /
///    [GoRouterDelegate.popRoute], closing dialogs and modal sheets and
///    respecting [BackButtonListener] and [PopScope].
/// 2. If nothing handled the pop, pop the router if possible or fall back to
///    [onNavigateBack] (navigation history, same as `Alt+Left`).
Future<bool> handleSystemBackAction({
  required GoRouter router,
  bool Function()? onNavigateBack,
  Future<bool> Function()? popRoute,
}) async {
  final handledByRoute = await (popRoute ?? () => _dispatchSystemPopRoute(router))();
  if (handledByRoute) {
    return true;
  }
  if (router.canPop()) {
    router.pop();
    return true;
  }
  if (onNavigateBack != null && onNavigateBack()) {
    return true;
  }
  return false;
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

  final hw = HardwareKeyboard.instance;
  final isRepeat = event is KeyRepeatEvent;
  final key = event.logicalKey;
  final ctrlOrMeta = hw.isControlPressed || hw.isMetaPressed;
  final alt = hw.isAltPressed;
  final shift = hw.isShiftPressed;

  // System Back key (`XF86Back` / `KEY_BACK`, e.g. keyboards, remotes, and
  // Denial phone back gesture) must run even when a modal route or text field
  // is active so it can dismiss dialogs, sheets, and PopScope overlays.
  if (!isRepeat &&
      !ctrlOrMeta &&
      !alt &&
      !shift &&
      (key == LogicalKeyboardKey.goBack ||
          key == LogicalKeyboardKey.browserBack)) {
    unawaited(
      handleSystemBackAction(
        router: ref.read(routerProvider),
        onNavigateBack: onNavigateBack,
      ),
    );
    return KeyEventResult.handled;
  }

  if (_isModalRouteOpen(context)) {
    return KeyEventResult.ignored;
  }

  final bindings = ref.read(settingsProvider).shortcutBindings;
  final matchedAction = bindings.matchKey(
    key: key,
    ctrlOrMeta: ctrlOrMeta,
    shift: shift,
    alt: alt,
  );

  void focusSearchOrNavigate() {
    if (ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
      ref.read(playerSurfaceProvider.notifier).collapseToMini();
    }
    final router = ref.read(routerProvider);
    final loc = router.state.uri.path;
    if (loc == '/search' || loc == '/downloads') {
      ref.read(searchFocusRequestProvider.notifier).requestFocus();
    } else {
      router.go('/search');
      ref.read(searchFocusRequestProvider.notifier).requestFocus();
    }
  }

  // Modifier-chord actions like Ctrl/Cmd+K and Ctrl/Cmd+F work even when a
  // text input currently has focus.
  if (!isRepeat && matchedAction == ShortcutAction.commandPalette) {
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

  if (!isRepeat &&
      matchedAction == ShortcutAction.focusSearch &&
      (ctrlOrMeta || alt || !isTextInputFocused())) {
    focusSearchOrNavigate();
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
      !ctrlOrMeta &&
      !shift &&
      ((alt && key == LogicalKeyboardKey.arrowRight) ||
          (!alt && key == LogicalKeyboardKey.browserForward))) {
    if (onNavigateForward != null && onNavigateForward()) {
      return KeyEventResult.handled;
    }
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

  void toggleLyricsPanel() {
    final width = MediaQuery.sizeOf(context).width;
    final settings = ref.read(settingsProvider);
    final surface = ref.read(playerSurfaceProvider);
    if (surface != PlayerSurfaceMode.mini) {
      final isLyrics = settings.expandedDefaultPanelTab == 'lyrics';
      final showSide = settings.expandedShowSidePanel;
      if (showSide && isLyrics) {
        unawaited(
          ref.read(settingsProvider.notifier).setExpandedShowSidePanel(false),
        );
      } else {
        unawaited(
          ref
              .read(settingsProvider.notifier)
              .setExpandedDefaultPanelTab('lyrics'),
        );
        if (!showSide) {
          unawaited(
            ref.read(settingsProvider.notifier).setExpandedShowSidePanel(true),
          );
        }
      }
      return;
    }
    if (AppLayoutClass.fromWidth(width).isDesktopShell) {
      final rightOpen = settings.rightPanelOpen;
      final rightTab = ref.read(desktopRightPanelTabProvider);
      if (rightOpen && rightTab == DesktopRightPanelTab.lyrics) {
        unawaited(
          ref.read(settingsProvider.notifier).setRightPanelOpen(false),
        );
      } else {
        ref
            .read(desktopRightPanelTabProvider.notifier)
            .select(DesktopRightPanelTab.lyrics);
        unawaited(
          ref.read(settingsProvider.notifier).setRightPanelOpen(true),
        );
      }
      return;
    }
    if (hasTrack) {
      unawaited(
        ref
            .read(settingsProvider.notifier)
            .setExpandedDefaultPanelTab('lyrics'),
      );
      unawaited(
        ref.read(settingsProvider.notifier).setExpandedShowSidePanel(true),
      );
      ref.read(playerSurfaceProvider.notifier).openExpanded();
    }
  }

  final isArrowKey =
      key == LogicalKeyboardKey.arrowLeft ||
      key == LogicalKeyboardKey.arrowRight ||
      key == LogicalKeyboardKey.arrowUp ||
      key == LogicalKeyboardKey.arrowDown;
  if (!shift && !ctrlOrMeta && !alt && isArrowKey && _isInteractiveControlFocused()) {
    return KeyEventResult.ignored;
  }

  if (matchedAction != null) {
    switch (matchedAction) {
      case ShortcutAction.seekBackward:
        seekBy(const Duration(seconds: -5));
        return KeyEventResult.handled;
      case ShortcutAction.seekForward:
        seekBy(const Duration(seconds: 5));
        return KeyEventResult.handled;
      case ShortcutAction.seekBackwardLong:
        seekBy(const Duration(seconds: -10));
        return KeyEventResult.handled;
      case ShortcutAction.seekForwardLong:
        seekBy(const Duration(seconds: 10));
        return KeyEventResult.handled;
      case ShortcutAction.volumeUp:
        adjustVolume(0.05);
        return KeyEventResult.handled;
      case ShortcutAction.volumeDown:
        adjustVolume(-0.05);
        return KeyEventResult.handled;
      case ShortcutAction.previousTrack:
        if (isRepeat || !hasTrack) return KeyEventResult.handled;
        unawaited(ref.read(playbackControllerProvider).previous());
        return KeyEventResult.handled;
      case ShortcutAction.nextTrack:
        if (isRepeat || !hasTrack) return KeyEventResult.handled;
        unawaited(ref.read(playbackControllerProvider).next());
        return KeyEventResult.handled;
      case ShortcutAction.playPause:
        if (isRepeat) return KeyEventResult.ignored;
        if (key == LogicalKeyboardKey.space && _isInteractiveControlFocused()) {
          return KeyEventResult.ignored;
        }
        if (!hasTrack) return KeyEventResult.ignored;
        unawaited(ref.read(playbackControllerProvider).togglePlayPause());
        return KeyEventResult.handled;
      case ShortcutAction.toggleExpandedPlayer:
        if (isRepeat) return KeyEventResult.ignored;
        final width = MediaQuery.sizeOf(context).width;
        if (width < AppLayoutClass.compactMax) return KeyEventResult.ignored;
        ref
            .read(playerSurfaceProvider.notifier)
            .cycleDesktopMode(hasTrack: hasTrack);
        return KeyEventResult.handled;
      case ShortcutAction.toggleMute:
        if (isRepeat) return KeyEventResult.ignored;
        toggleMute();
        return KeyEventResult.handled;
      case ShortcutAction.toggleShuffle:
        if (isRepeat || !hasTrack) return KeyEventResult.ignored;
        unawaited(ref.read(playbackControllerProvider).toggleShuffle());
        return KeyEventResult.handled;
      case ShortcutAction.cycleRepeat:
        if (isRepeat || !hasTrack) return KeyEventResult.ignored;
        unawaited(ref.read(playbackControllerProvider).cycleRepeatMode());
        return KeyEventResult.handled;
      case ShortcutAction.toggleStar:
        if (isRepeat || !hasTrack) return KeyEventResult.ignored;
        final track = ref.read(playbackProvider).currentTrack;
        if (track == null ||
            track.id.startsWith('radio:') ||
            PlaybackController.isLocalFileTrackId(track.id)) {
          return KeyEventResult.ignored;
        }
        final navCtx = rootNavigatorKey.currentContext ?? context;
        if (navCtx.mounted) {
          unawaited(toggleTrackStar(navCtx, ref, track));
        }
        return KeyEventResult.handled;
      case ShortcutAction.toggleLyrics:
        if (isRepeat) return KeyEventResult.ignored;
        toggleLyricsPanel();
        return KeyEventResult.handled;
      case ShortcutAction.openTrackInfo:
        if (isRepeat || !hasTrack) return KeyEventResult.ignored;
        final track = ref.read(playbackProvider).currentTrack;
        final navCtx = rootNavigatorKey.currentContext ?? context;
        if (track != null && navCtx.mounted) {
          unawaited(showTrackInfoSheet(navCtx, ref, track));
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      case ShortcutAction.toggleQueue:
        if (isRepeat) return KeyEventResult.ignored;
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
      case ShortcutAction.focusSearch:
      case ShortcutAction.commandPalette:
        return KeyEventResult.ignored;
    }
  }

  if (ctrlOrMeta || alt || shift || isRepeat) {
    return KeyEventResult.ignored;
  }

  // Secondary built-in aliases when not overridden by a custom binding:
  if (key == LogicalKeyboardKey.keyK) {
    if (!hasTrack) return KeyEventResult.ignored;
    unawaited(ref.read(playbackControllerProvider).togglePlayPause());
    return KeyEventResult.handled;
  }
  if (key == LogicalKeyboardKey.slash) {
    focusSearchOrNavigate();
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
