import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/subsonic_auth.dart';
import '../core/api/subsonic_client.dart';
import '../core/api/subsonic_models.dart';
import '../core/audio/playback_controller.dart';
import '../core/desktop/desktop_shortcuts.dart';
import '../core/desktop/drag_payload.dart';
import '../core/desktop/update_service.dart';
import '../core/desktop/window_controls.dart';
import '../core/theme/ambience.dart';
import '../core/theme/haptics.dart';
import '../core/theme/tokens.dart';
import '../core/theme/widgets.dart';
import '../core/web/web_media_session.dart';
import '../features/player/cast_sheet.dart';
import '../features/player/expanded_player_screen.dart';
import '../features/player/lyrics_view.dart';
import '../features/player/mini_player_surface.dart';
import '../features/player/player_widgets.dart';
import '../features/playlists/playlist_dialogs.dart';
import '../features/search/command_palette.dart';
import '../features/sessions/sessions_sheet.dart';
import '../features/tv/tv_shell.dart';
import '../l10n/l10n.dart';
import '../shared/desktop_window_chrome.dart';
import 'providers.dart';
import 'router.dart';

enum NavDest {
  home('/', 'Home', LucideIcons.house),
  search('/search', 'Search', LucideIcons.search),
  library('/library', 'Library', LucideIcons.library),
  downloads('/downloads', 'Downloads', LucideIcons.download);

  const NavDest(this.path, this.label, this.icon);
  final String path;
  final String label;
  final IconData icon;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    NavDest.home => l10n.navHome,
    NavDest.search => l10n.navSearch,
    NavDest.library => l10n.navLibrary,
    NavDest.downloads => l10n.navDownloads,
  };

  static NavDest fromLocation(String loc) {
    final path = Uri.tryParse(loc)?.path ?? loc;
    if (path.startsWith('/search')) return NavDest.search;
    if (path.startsWith('/library')) return NavDest.library;
    if (path.startsWith('/downloads')) return NavDest.downloads;
    return NavDest.home;
  }
}

enum DesktopRightPanelTab { queue, lyrics }

class _DesktopRightPanelTabNotifier extends Notifier<DesktopRightPanelTab> {
  @override
  DesktopRightPanelTab build() => DesktopRightPanelTab.queue;

  void select(DesktopRightPanelTab tab) => state = tab;
}

final desktopRightPanelTabProvider =
    NotifierProvider<_DesktopRightPanelTabNotifier, DesktopRightPanelTab>(
      _DesktopRightPanelTabNotifier.new,
    );

class DesktopNavHistoryState {
  const DesktopNavHistoryState({
    this.entries = const [],
    this.index = -1,
  });

  final List<String> entries;
  final int index;

  bool get canGoBack => index > 0;
  bool get canGoForward => index >= 0 && index < entries.length - 1;
}

class DesktopNavHistoryNotifier extends Notifier<DesktopNavHistoryState> {
  bool _navigatingHistory = false;

  @override
  DesktopNavHistoryState build() => const DesktopNavHistoryState();

  void recordLocation(String location) {
    if (location.isEmpty) return;
    final entries = state.entries;
    final idx = state.index;
    if (idx >= 0 && idx < entries.length && entries[idx] == location) {
      _navigatingHistory = false;
      return;
    }
    if (_navigatingHistory) {
      _navigatingHistory = false;
      return;
    }
    final next = idx >= 0 && idx < entries.length - 1
        ? entries.sublist(0, idx + 1)
        : List<String>.of(entries);
    if (next.isEmpty || next.last != location) {
      next.add(location);
      if (next.length > 50) {
        next.removeAt(0);
      }
      state = DesktopNavHistoryState(
        entries: List<String>.unmodifiable(next),
        index: next.length - 1,
      );
    }
  }

  String? goBack() {
    if (!state.canGoBack) return null;
    final nextIndex = state.index - 1;
    _navigatingHistory = true;
    state = DesktopNavHistoryState(
      entries: state.entries,
      index: nextIndex,
    );
    return state.entries[nextIndex];
  }

  String? goForward() {
    if (!state.canGoForward) return null;
    final nextIndex = state.index + 1;
    _navigatingHistory = true;
    state = DesktopNavHistoryState(
      entries: state.entries,
      index: nextIndex,
    );
    return state.entries[nextIndex];
  }
}

final desktopNavHistoryProvider =
    NotifierProvider<DesktopNavHistoryNotifier, DesktopNavHistoryState>(
      DesktopNavHistoryNotifier.new,
    );

class _DesktopNavItem {
  const _DesktopNavItem({
    required this.label,
    required this.icon,
    required this.route,
    required this.isSelected,
  });

  final String label;
  final IconData icon;
  final String route;
  final bool Function(String path, Map<String, String> query) isSelected;
}

String _formatPlaylistDuration(int seconds) {
  if (seconds <= 0) return '0m';
  final hours = seconds ~/ 3600;
  final mins = (seconds % 3600) ~/ 60;
  if (hours > 0) {
    return mins > 0 ? '${hours}h ${mins}m' : '${hours}h';
  }
  if (mins > 0) return '${mins}m';
  return '${seconds}s';
}

/// Opens or toggles the desktop Command Palette floating search & quick-action dialog.
Future<void> showCommandCenterDialog(
  BuildContext context,
  WidgetRef ref,
) => showCommandPaletteDialog(context, ref);

/// Announces to descendant screens that [_DesktopTopBar] (which already
/// provides Back/Forward navigation controls) is active above them.
class DesktopTopBarScope extends InheritedWidget {
  const DesktopTopBarScope({
    super.key,
    required this.active,
    required super.child,
  });

  final bool active;

  static bool isActive(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<DesktopTopBarScope>()
            ?.active ??
        false;
  }

  @override
  bool updateShouldNotify(DesktopTopBarScope oldWidget) =>
      active != oldWidget.active;
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _sidebarCollapsed = false;
  double? _draggingPanelWidth;
  String? _dismissedAuthErrorKey;
  WebMediaSessionBridge? _webMediaSession;

  Uri get _uri => Uri.tryParse(widget.location) ?? Uri(path: widget.location);
  String get _path => _uri.path.isEmpty ? '/' : _uri.path;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    HardwareKeyboard.instance.addHandler(_handleShellKeyEvent);
    DesktopWindow.miniPlayerModeNotifier.addListener(_onMiniPlayerModeChanged);
    if (kIsWeb) {
      _webMediaSession = WebMediaSessionBridge(
        onPlay: () {
          final ctrl = ref.read(playbackControllerProvider);
          if (!ctrl.state.playing && ctrl.state.currentTrack != null) {
            unawaited(ctrl.togglePlayPause());
          }
        },
        onPause: () {
          final ctrl = ref.read(playbackControllerProvider);
          if (ctrl.state.playing) {
            unawaited(ctrl.togglePlayPause());
          }
        },
        onPrevious: () =>
            unawaited(ref.read(playbackControllerProvider).previous()),
        onNext: () => unawaited(ref.read(playbackControllerProvider).next()),
        onSeekTo: (pos) =>
            unawaited(ref.read(playbackControllerProvider).seek(pos)),
        onSeekBackward: (offset) {
          final ctrl = ref.read(playbackControllerProvider);
          final target = ctrl.state.position - offset;
          unawaited(ctrl.seek(target < Duration.zero ? Duration.zero : target));
        },
        onSeekForward: (offset) {
          final ctrl = ref.read(playbackControllerProvider);
          final target = ctrl.state.position + offset;
          final dur = ctrl.state.duration;
          final clamped = (dur > Duration.zero && target > dur) ? dur : target;
          unawaited(ctrl.seek(clamped));
        },
      );
    }
    final initialLoc = widget.location;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(desktopNavHistoryProvider.notifier).recordLocation(initialLoc);
        if (kIsWeb) {
          _syncWebMediaSession(ref.read(playbackProvider));
        }
      }
    });
  }

  void _syncWebMediaSession(PlaybackState s) {
    final bridge = _webMediaSession;
    if (bridge == null) return;
    final track = s.currentTrack;
    String? coverUrl;
    if (track != null && track.coverArt.isNotEmpty) {
      coverUrl = buildCoverArtUri(
        ref.read(activeServerProvider),
        track.coverArt,
        size: 512,
      )?.toString();
    }
    bridge.update(
      track: track,
      playing: s.playing,
      position: s.position,
      duration: s.duration,
      playbackRate: s.playbackSpeed,
      coverArtUrl: coverUrl,
    );
  }

  @override
  void dispose() {
    DesktopWindow.miniPlayerModeNotifier.removeListener(
      _onMiniPlayerModeChanged,
    );
    _webMediaSession?.dispose();
    _webMediaSession = null;
    HardwareKeyboard.instance.removeHandler(_handleShellKeyEvent);
    super.dispose();
  }

  void _onMiniPlayerModeChanged() {
    if (!mounted) return;
    if (DesktopWindow.isSupported && DesktopWindow.isMiniPlayerMode) {
      if (ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
        ref.read(playerSurfaceProvider.notifier).collapseToMini();
      }
    }
    setState(() {});
  }

  bool _isTextInputFocused() {
    final focus = FocusManager.instance.primaryFocus;
    final ctx = focus?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  bool _isModalOverlayActive() {
    final focusCtx = FocusManager.instance.primaryFocus?.context;
    if (focusCtx != null) {
      final route = ModalRoute.of(focusCtx);
      if (route is PopupRoute || (route is ModalRoute && route is! PageRoute)) {
        return true;
      }
    }
    final nav = rootNavigatorKey.currentState ?? Navigator.maybeOf(context);
    if (nav != null && nav.canPop()) {
      Route<dynamic>? topRoute;
      nav.popUntil((route) {
        topRoute = route;
        return true;
      });
      if (topRoute is PopupRoute ||
          (topRoute is ModalRoute && topRoute is! PageRoute)) {
        return true;
      }
    }
    return false;
  }

  bool _handleShellKeyEvent(KeyEvent event) {
    if (!mounted) return false;
    if (!isDesktopOS && !kIsWeb) return false;
    if (DesktopWindow.isSupported && DesktopWindow.isMiniPlayerMode) {
      return false;
    }
    if (event is! KeyDownEvent) return false;
    if (isCommandOverlayOpen || _isModalOverlayActive()) return false;

    final hw = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final ctrlOrMeta = hw.isControlPressed || hw.isMetaPressed;
    final alt = hw.isAltPressed;
    final shift = hw.isShiftPressed;
    final bindings = ref.read(settingsProvider).shortcutBindings;

    if (bindings.comboFor(ShortcutAction.commandPalette).matches(
      key: key,
      ctrlOrMetaPressed: ctrlOrMeta,
      shiftPressed: shift,
      altPressed: alt,
    )) {
      if (ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
        ref.read(playerSurfaceProvider.notifier).collapseToMini();
      }
      final navCtx = rootNavigatorKey.currentContext ?? context;
      if (navCtx.mounted) {
        unawaited(showCommandPaletteDialog(navCtx, ref));
        return true;
      }
      return false;
    }

    if (bindings.comboFor(ShortcutAction.focusSearch).matches(
      key: key,
      ctrlOrMetaPressed: ctrlOrMeta,
      shiftPressed: shift,
      altPressed: alt,
    )) {
      if (ctrlOrMeta || alt || !_isTextInputFocused()) {
        if (ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
          ref.read(playerSurfaceProvider.notifier).collapseToMini();
        }
        final loc = widget.location;
        if (loc == '/search' || loc == '/downloads') {
          ref.read(searchFocusRequestProvider.notifier).requestFocus();
        } else {
          ref.read(routerProvider).go('/search');
          ref.read(searchFocusRequestProvider.notifier).requestFocus();
        }
        return true;
      }
    }

    if (_isTextInputFocused()) return false;

    final isQuestionKey =
        !ctrlOrMeta &&
        !alt &&
        (event.character == '?' ||
            key == LogicalKeyboardKey.question ||
            (key == LogicalKeyboardKey.slash && shift));
    if (isQuestionKey) {
      final navCtx = rootNavigatorKey.currentContext ?? context;
      if (navCtx.mounted) {
        unawaited(showKeyboardShortcutsDialog(navCtx));
        return true;
      }
    }

    return false;
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.location != oldWidget.location) {
      final nextLoc = widget.location;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(desktopNavHistoryProvider.notifier).recordLocation(nextLoc);
        }
      });
    }
  }

  void _goBack() {
    final target = ref.read(desktopNavHistoryProvider.notifier).goBack();
    if (target == null) return;
    AppHaptics.selection();
    context.go(target);
  }

  void _goForward() {
    final target = ref.read(desktopNavHistoryProvider.notifier).goForward();
    if (target == null) return;
    AppHaptics.selection();
    context.go(target);
  }

  bool get _isDetailRoute =>
      _path.startsWith('/album/') ||
      _path.startsWith('/artist/') ||
      _path.startsWith('/playlist/') ||
      _path.startsWith('/quick-pick/') ||
      _path.startsWith('/share/') ||
      _path == '/stats' ||
      _path.startsWith('/stats/');

  String _mobileTitle(AppLocalizations l10n) {
    if (_path.startsWith('/album/')) return l10n.librarySortAlbum;
    if (_path.startsWith('/artist/')) return l10n.librarySortArtist;
    if (_path.startsWith('/playlist/')) return l10n.miscPlaylist;
    if (_path.startsWith('/quick-pick/')) return l10n.miscQuickPick;
    if (_path.startsWith('/share/')) return l10n.commonShare;
    if (_path == '/stats' || _path.startsWith('/stats/')) {
      return l10n.navListeningStats;
    }
    return NavDest.fromLocation(_path).localizedLabel(l10n);
  }

  void _selectDest(int index) {
    AppHaptics.selection();
    final path = NavDest.values[index].path;
    context.go(path);
  }

  void _navigateDesktopRoute(String route) {
    AppHaptics.selection();
    context.go(route);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final layout = AppLayoutClass.fromWidth(width);
    final dest = (_path == '/stats' || _path.startsWith('/stats/'))
        ? NavDest.home
        : (_isDetailRoute ? NavDest.library : NavDest.fromLocation(_path));
    final c = context.colors;
    final l10n = context.l10n;
    final srvInfo = ref.watch(
      serversProvider.select(
        (s) => (
          activeServer: s.activeServer,
          reachable: s.reachable,
          authError: s.authError,
        ),
      ),
    );
    ref.listen<String?>(
      serversProvider.select((s) => s.authError),
      (_, next) {
        if ((next == null || next.trim().isEmpty) &&
            _dismissedAuthErrorKey != null) {
          setState(() => _dismissedAuthErrorKey = null);
        }
      },
    );
    final shellSettings = ref.watch(
      settingsProvider.select(
        (s) => (
          ambienceStyle: s.ambienceStyle,
          showDesktopTopSearchBar: s.showDesktopTopSearchBar,
          rightPanelOpen: s.rightPanelOpen,
          rightPanelWidth: s.rightPanelWidth,
          desktopCustomTitleBar: s.effectiveDesktopCustomTitleBar,
          desktopWindowTransparent: s.desktopWindowTransparent,
        ),
      ),
    );
    final palette = ref.watch(ambiencePaletteProvider);
    // Pre-warm both the current and next track's ambience palettes and blurred
    // backdrop textures so opening Now Playing and switching tracks never stall.
    ref.listen<AsyncValue<AmbiencePalette?>>(
      playerAmbiencePaletteProvider,
      (_, _) {},
    );
    ref.listen<AsyncValue<AmbiencePalette?>>(
      nextTrackAmbiencePreloaderProvider,
      (_, _) {},
    );
    if (kIsWeb) {
      ref.listen<PlaybackState>(playbackProvider, (_, next) {
        _syncWebMediaSession(next);
      });
    }
    final isTvMode = ref.watch(isTvModeProvider);
    if (isTvMode) {
      final tvSettings = ref.watch(
        settingsProvider.select(
          (s) => (
            screensaverSeconds: s.tvScreensaverSeconds,
            oledShift: s.tvOledBurnInShift,
            autoTarget: s.tvAutoAdvertiseSession,
          ),
        ),
      );
      final settingsNotifier = ref.read(settingsProvider.notifier);
      return TvShell(
        initialScreensaverSeconds: tvSettings.screensaverSeconds,
        onScreensaverSecondsChanged: (v) =>
            unawaited(settingsNotifier.setTvScreensaverSeconds(v)),
        initialOledBurnInShift: tvSettings.oledShift,
        onOledBurnInShiftChanged: (v) =>
            unawaited(settingsNotifier.setTvOledBurnInShift(v)),
        initialAlwaysReadyTarget: tvSettings.autoTarget,
        onAlwaysReadyTargetChanged: (v) =>
            unawaited(settingsNotifier.setTvAutoAdvertiseSession(v)),
        onExitTvMode: () => unawaited(
          settingsNotifier.setTvModePreference(TvModePreference.off),
        ),
        onOpenManualLogin: () => unawaited(context.push('/auth/add')),
      );
    }
    final castInfo = ref.watch(
      castProvider.select(
        (s) => (
          supported: s.isSupported,
          connected: s.isConnected,
          connecting: s.isConnecting,
          deviceName: s.connectedDevice?.name,
        ),
      ),
    );
    final sessionInfo = ref.watch(
      sharedSessionProvider.select(
        (s) => (
          supported: s.supported,
          isGuest: s.isGuestSession,
          highlight: s.isHighlightActive,
          isRemote: s.isRemoteControlling,
          remoteName: s.primaryRemoteOutputDevice?.name,
        ),
      ),
    );
    final isDeviceOffline = ref.watch(isDeviceOfflineProvider);
    final isManualOffline = ref.watch(
      settingsProvider.select((s) => s.offlineMode),
    );
    final availableUpdate = kIsWeb
        ? null
        : ref.watch(updateBannerProvider.select((s) => s.availableRelease));
    final installMethod = ref.watch(installMethodProvider);
    final updateDownloading = ref.watch(
      desktopUpdateProvider.select((s) => s.downloading),
    );

    final isLocal = srvInfo.activeServer?.isLocal == true;
    final serverLocked = ref.watch(
      webSettingsProvider.select((w) => w.serverLock),
    );
    final authError = srvInfo.authError?.trim();
    final hasAuthError = !isLocal && authError != null && authError.isNotEmpty;
    final authErrorKey = hasAuthError
        ? '${srvInfo.activeServer?.id ?? ''}::$authError'
        : null;
    final showAuthExpiredBanner =
        hasAuthError && _dismissedAuthErrorKey != authErrorKey;
    final hasDownloadedTracks = ref.watch(
      downloadsProvider.select((d) => d.tracks.isNotEmpty),
    );
    final showDownloadsNav = !isLocal || hasDownloadedTracks;

    final useAmbience = _path == '/' || _path == '/home' || _isDetailRoute;
    final mobileTopPad =
        !layout.isDesktopShell && useAmbience
            ? MediaQuery.paddingOf(context).top + kToolbarHeight
            : 0.0;
    final contentWithBanner = Padding(
      padding: EdgeInsets.only(top: mobileTopPad),
      child: MediaQuery.removePadding(
        context: context,
        removeTop: mobileTopPad > 0,
        child: Column(
        children: [
          if (showAuthExpiredBanner)
            _AuthExpiredBanner(
              errorMessage: authError,
              onReauthenticate: () {
                final active = srvInfo.activeServer;
                if (active != null) {
                  unawaited(context.push('/auth/add', extra: active));
                } else {
                  unawaited(context.push('/auth'));
                }
              },
              onSwitchServer: serverLocked
                  ? null
                  : () => unawaited(context.push('/auth')),
              onDismiss: () {
                setState(() => _dismissedAuthErrorKey = authErrorKey);
              },
            ),
          if (!isLocal &&
              (isDeviceOffline ||
                  (srvInfo.activeServer != null &&
                      !srvInfo.reachable &&
                      !hasAuthError)))
            _OfflineBanner(
              isDeviceOffline: isDeviceOffline,
              isManualOffline: isManualOffline,
              onGoOnline: isManualOffline
                  ? () => unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setOfflineMode(false),
                      )
                  : null,
              onTapDownloads: () => _selectDest(NavDest.downloads.index),
            ),
          if (availableUpdate != null)
            _UpdateBanner(
              version: availableUpdate.version,
              actionLabel: updateDownloading
                  ? '${l10n.commonDownloading}…'
                  : installMethod.localizedUpdateActionLabel(l10n),
              onDownload: updateDownloading
                  ? null
                  : () => unawaited(() async {
                      if (installMethod.supportsInAppSelfUpdate) {
                        await ref
                            .read(desktopUpdateProvider.notifier)
                            .downloadAndApplyLatest(
                              fallbackReleaseUrl: availableUpdate.htmlUrl,
                            );
                        return;
                      }
                      final opened = await DesktopUpdateService.openReleasePage(
                        availableUpdate.htmlUrl,
                      );
                      if (!opened) {
                        await DesktopUpdateService.openExternalUrl(
                          availableUpdate.htmlUrl,
                        );
                      }
                    }()),
              onDismiss: () => unawaited(
                ref
                    .read(updateBannerProvider.notifier)
                    .dismiss(availableUpdate.version),
              ),
            ),
          Expanded(child: RepaintBoundary(child: widget.child)),
        ],
      ),
      ),
    );

    final isMiniPlayerWindow =
        DesktopWindow.isSupported && DesktopWindow.isMiniPlayerMode;
    if (isMiniPlayerWindow) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: _systemOverlayStyle(c.isLight),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Offstage(
              offstage: true,
              child: TickerMode(
                enabled: false,
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 0,
                  maxWidth: 1024,
                  minHeight: 0,
                  maxHeight: 768,
                  child: SizedBox(
                    width: 1024,
                    height: 768,
                    child: widget.child,
                  ),
                ),
              ),
            ),
            const MiniPlayerSurface(),
          ],
        ),
      );
    }

    final isMiniSurface = ref.watch(
      playerSurfaceProvider.select((s) => s == PlayerSurfaceMode.mini),
    );
    final hasAccount = srvInfo.activeServer != null;
    late final Widget shellScaffold;

    if (layout.isDesktopShell) {
      final navHistory = ref.watch(desktopNavHistoryProvider);
      final desiredPanelWidth =
          (_draggingPanelWidth ?? shellSettings.rightPanelWidth).clamp(
            280.0,
            520.0,
          );
      final autoCollapseSidebar =
          shellSettings.rightPanelOpen &&
          !_sidebarCollapsed &&
          (width - 236.0 - desiredPanelWidth < 460.0);
      final effectiveSidebarCollapsed =
          _sidebarCollapsed || autoCollapseSidebar;
      final sidebarWidth = effectiveSidebarCollapsed ? 82.0 : 236.0;
      final maxPanelForCenter = width - sidebarWidth - 420.0 - 6.0;
      final showRightPanel =
          shellSettings.rightPanelOpen && maxPanelForCenter >= 280.0;
      final maxPanelWidth = math.min(
        520.0,
        math.max(280.0, maxPanelForCenter),
      );
      final effectivePanelWidth = desiredPanelWidth.clamp(280.0, maxPanelWidth);

      final desktopMainArea = Row(
        children: [
          Expanded(child: RepaintBoundary(child: contentWithBanner)),
          if (showRightPanel) ...[
            _PanelResizeDivider(
              onDragStart: () {
                setState(() => _draggingPanelWidth = effectivePanelWidth);
              },
              onDragDelta: (dx) {
                setState(() {
                  final base =
                      _draggingPanelWidth ?? shellSettings.rightPanelWidth;
                  _draggingPanelWidth = (base - dx).clamp(280.0, maxPanelWidth);
                });
              },
              onDragEnd: () {
                final committed = _draggingPanelWidth;
                setState(() => _draggingPanelWidth = null);
                if (committed != null) {
                  unawaited(
                    ref
                        .read(settingsProvider.notifier)
                        .setRightPanelWidth(committed.clamp(280.0, 520.0)),
                  );
                }
              },
            ),
            SizedBox(
              width: effectivePanelWidth,
              child: _DockedRightPanel(
                overAmbience: useAmbience,
                onClose: () => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setRightPanelOpen(false),
                ),
              ),
            ),
          ],
        ],
      );

      final desktopBody = AmbienceBackdrop(
        style: useAmbience ? shellSettings.ambienceStyle : AmbienceStyle.none,
        palette: useAmbience ? palette : null,
        coverImageProvider: useAmbience ? palette?.coverImageProvider : null,
        isDesktop: true,
        child: desktopMainArea,
      );

      shellScaffold = Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Column(
            children: [
              _DesktopTopBar(
                sidebarCollapsed: effectiveSidebarCollapsed,
                canGoBack: navHistory.canGoBack,
                canGoForward: navHistory.canGoForward,
                showSearchBar: shellSettings.showDesktopTopSearchBar,
                rightPanelOpen: showRightPanel,
                showSessionButton: !isLocal &&
                    (sessionInfo.supported ||
                        sessionInfo.isGuest ||
                        hasAccount),
                sessionHighlight: sessionInfo.highlight,
                sessionTooltip:
                    sessionInfo.isRemote && sessionInfo.remoteName != null
                        ? l10n.miscControllingRemote(sessionInfo.remoteName!)
                        : l10n.sessionTitle,
                castSupported: castInfo.supported,
                castConnected: castInfo.connected,
                activeServer: srvInfo.activeServer,
                reachable: srvInfo.reachable,
                serverLocked: serverLocked,
                customTitleBar:
                    shellSettings.desktopCustomTitleBar &&
                    DesktopWindow.isSupported,
                onToggleSidebar: () {
                  if (effectiveSidebarCollapsed) {
                    if (shellSettings.rightPanelOpen &&
                        (width - 236.0 - desiredPanelWidth < 460.0)) {
                      unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setRightPanelOpen(false),
                      );
                    }
                    setState(() => _sidebarCollapsed = false);
                  } else {
                    setState(() => _sidebarCollapsed = true);
                  }
                },
                onBack: _goBack,
                onForward: _goForward,
                onOpenCommandCenter: () =>
                    unawaited(showCommandCenterDialog(context, ref)),
                onOpenSessions: () => unawaited(showSessionsSheet(context, ref)),
                onOpenCast: () => unawaited(showCastSheet(context, ref)),
                onToggleRightPanel: () {
                  final nextOpen = !showRightPanel;
                  if (nextOpen) {
                    final maxWithCollapsedSidebar = width - 82.0 - 420.0 - 6.0;
                    if (maxWithCollapsedSidebar < 280.0) {
                      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                        SnackBar(
                          content: Text(l10n.miscWindowTooNarrowForPanel),
                        ),
                      );
                      return;
                    }
                  }
                  unawaited(
                    ref
                        .read(settingsProvider.notifier)
                        .setRightPanelOpen(nextOpen),
                  );
                },
              ),
              Expanded(
                child: Row(
                  children: [
                    RepaintBoundary(
                      child: _DesktopSidebar(
                        collapsed: effectiveSidebarCollapsed,
                        currentPath: _path,
                        currentQuery: _uri.queryParameters,
                        showSearchItem: !shellSettings.showDesktopTopSearchBar,
                        showDownloadsItem: showDownloadsNav,
                        activeServer: srvInfo.activeServer,
                        reachable: srvInfo.reachable,
                        serverLocked: serverLocked,
                        onNavigateRoute: _navigateDesktopRoute,
                        onCreatePlaylist: () => hasAccount
                            ? showCreatePlaylistDialog(context, ref)
                            : context.go('/onboarding'),
                      ),
                    ),
                    Expanded(
                      child: DesktopTopBarScope(
                        active: true,
                        child: desktopBody,
                      ),
                    ),
                  ],
                ),
              ),
              const SessionStatusStrip(),
              const MiniPlayerBar(),
            ],
          ),
        ),
      );
    } else {
      final showCompactTitleBar =
          shellSettings.desktopCustomTitleBar && DesktopWindow.isSupported;
      final isNarrowMobile = width < 430;
      final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
      final mobileBody = AmbienceBackdrop(
        style: useAmbience ? shellSettings.ambienceStyle : AmbienceStyle.none,
        palette: useAmbience ? palette : null,
        coverImageProvider: useAmbience ? palette?.coverImageProvider : null,
        isDesktop: false,
        child: contentWithBanner,
      );

      final overlayStyle = _systemOverlayStyle(c.isLight);
      final mobileScaffold = Scaffold(
        backgroundColor: c.bg,
        extendBodyBehindAppBar: useAmbience,
        appBar: AppBar(
          systemOverlayStyle: overlayStyle,
          backgroundColor: useAmbience ? Colors.transparent : c.bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: _isDetailRoute
              ? IconButton(
                  tooltip: l10n.navBack,
                  onPressed: () {
                    if (GoRouter.of(context).canPop()) {
                      context.pop();
                    } else {
                      context.go('/');
                    }
                  },
                  icon: const Icon(LucideIcons.chevronLeft, size: 22),
                )
              : null,
          title: Text(_mobileTitle(l10n)),
          actions: [
            Consumer(
              builder: (context, ref, _) {
                final scanning = ref.watch(
                  serversProvider.select((s) => s.scanStatus?.scanning == true),
                );
                if (!scanning) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: c.elevated,
                    side: BorderSide(color: c.line),
                    label: Text(
                      l10n.miscScanning,
                      style: TextStyle(fontSize: 11, color: c.warn),
                    ),
                  ),
                );
              },
            ),
            if (!hasAccount)
              TextButton.icon(
                onPressed: () => context.go('/onboarding'),
                icon: const Icon(LucideIcons.logIn, size: 16),
                label: Text(l10n.onboardingSignIn),
              ),
            if (isNarrowMobile) ...[
              if (!isLocal &&
                  (sessionInfo.supported || sessionInfo.isGuest) &&
                  sessionInfo.highlight)
                IconButton(
                  tooltip:
                      sessionInfo.isRemote && sessionInfo.remoteName != null
                      ? l10n.miscControllingRemote(sessionInfo.remoteName!)
                      : l10n.sessionTitle,
                  onPressed: () => unawaited(showSessionsSheet(context, ref)),
                  icon: Icon(
                    LucideIcons.monitorSpeaker,
                    size: 20,
                    color: c.accent,
                  ),
                ),
              if (castInfo.supported)
                IconButton(
                  tooltip: castInfo.connected && castInfo.deviceName != null
                      ? l10n.miscCastingToDevice(castInfo.deviceName!)
                      : l10n.miscCastToDevice,
                  onPressed: () => unawaited(showCastSheet(context, ref)),
                  icon: Icon(
                    LucideIcons.cast,
                    size: 20,
                    color: (castInfo.connected || castInfo.connecting)
                        ? c.accent
                        : null,
                  ),
                ),
              PopupMenuButton<String>(
                tooltip: l10n.miscMoreActions,
                icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
                onSelected: (value) {
                  switch (value) {
                    case 'server':
                      context.push('/auth');
                    case 'session':
                      unawaited(showSessionsSheet(context, ref));
                    case 'settings':
                      context.push('/settings');
                  }
                },
                itemBuilder: (context) => [
                  if (hasAccount && !_isDetailRoute && !serverLocked)
                    PopupMenuItem<String>(
                      value: 'server',
                      child: Row(
                        children: [
                          if (isLocal)
                            const Icon(LucideIcons.folderOpen, size: 18)
                          else
                            ServerBrandIcon(
                              isOnzoku: srvInfo.activeServer?.isOnzoku == true,
                              size: 18,
                            ),
                          const SizedBox(width: 10),
                          Text(l10n.miscSwitchServer),
                        ],
                      ),
                    ),
                  if (!isLocal &&
                      (sessionInfo.supported ||
                          sessionInfo.isGuest ||
                          hasAccount))
                    PopupMenuItem<String>(
                      value: 'session',
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.monitorSpeaker,
                            size: 18,
                            color: sessionInfo.highlight ? c.accent : null,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            sessionInfo.isRemote &&
                                    sessionInfo.remoteName != null
                                ? l10n.miscControllingRemote(
                                    sessionInfo.remoteName!,
                                  )
                                : l10n.sessionTitle,
                          ),
                        ],
                      ),
                    ),
                  PopupMenuItem<String>(
                    value: 'settings',
                    child: Row(
                      children: [
                        const Icon(LucideIcons.settings, size: 18),
                        const SizedBox(width: 10),
                        Text(l10n.navSettings),
                      ],
                    ),
                  ),
                ],
              ),
            ] else ...[
              if (hasAccount && !_isDetailRoute && !serverLocked)
                IconButton(
                  tooltip: l10n.miscSwitchServer,
                  onPressed: () => context.push('/auth'),
                  icon: isLocal
                      ? const Icon(LucideIcons.folderOpen, size: 19)
                      : ServerBrandIcon(
                          isOnzoku: srvInfo.activeServer?.isOnzoku == true,
                          size: 19,
                        ),
                ),
              if (!isLocal &&
                  (sessionInfo.supported || sessionInfo.isGuest || hasAccount))
                IconButton(
                  tooltip:
                      sessionInfo.isRemote && sessionInfo.remoteName != null
                      ? l10n.miscControllingRemote(sessionInfo.remoteName!)
                      : l10n.sessionTitle,
                  onPressed: () => unawaited(showSessionsSheet(context, ref)),
                  icon: Icon(
                    LucideIcons.monitorSpeaker,
                    size: 20,
                    color: sessionInfo.highlight ? c.accent : null,
                  ),
                ),
              if (castInfo.supported)
                IconButton(
                  tooltip: castInfo.connected && castInfo.deviceName != null
                      ? l10n.miscCastingToDevice(castInfo.deviceName!)
                      : l10n.miscCastToDevice,
                  onPressed: () => unawaited(showCastSheet(context, ref)),
                  icon: Icon(
                    LucideIcons.cast,
                    size: 20,
                    color: (castInfo.connected || castInfo.connecting)
                        ? c.accent
                        : null,
                  ),
                ),
              IconButton(
                tooltip: l10n.navSettings,
                onPressed: () => context.push('/settings'),
                icon: const Icon(LucideIcons.settings, size: 20),
              ),
            ],
          ],
        ),
        body: Column(
          children: [
            Expanded(child: mobileBody),
            if (!keyboardOpen && castInfo.supported && castInfo.connected)
              _CastingStatusStrip(
                deviceName: castInfo.deviceName ?? 'Chromecast',
                onTap: () => unawaited(showCastSheet(context, ref)),
              ),
            if (!keyboardOpen) const SessionStatusStrip(),
            if (!keyboardOpen) const MiniPlayerCard(),
          ],
        ),
        bottomNavigationBar: keyboardOpen
            ? null
            : Builder(
                builder: (context) {
                  final mobileDests = [
                    for (final d in NavDest.values)
                      if (d != NavDest.downloads || showDownloadsNav) d,
                  ];
                  final selectedIdx = mobileDests.indexOf(dest);
                  return NavigationBar(
                    height: 66,
                    backgroundColor: c.shellSurface,
                    indicatorColor: c.accentDim,
                    selectedIndex: selectedIdx >= 0 ? selectedIdx : 0,
                    onDestinationSelected: (i) {
                      AppHaptics.selection();
                      context.go(mobileDests[i].path);
                    },
                    destinations: [
                      for (final d in mobileDests)
                        NavigationDestination(
                          icon: Icon(d.icon, size: 19, color: c.faint),
                          selectedIcon: Icon(d.icon, size: 19, color: c.accent),
                          label: d.localizedLabel(l10n),
                        ),
                    ],
                  );
                },
              ),
      );

      shellScaffold = showCompactTitleBar
          ? Column(
              children: [
                const _CompactDesktopTitleBar(),
                Expanded(child: mobileScaffold),
              ],
            )
          : mobileScaffold;
    }

    final hideBehindPlayer =
        !isMiniSurface &&
        DesktopWindow.isSupported &&
        shellSettings.desktopWindowTransparent;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemOverlayStyle(c.isLight),
      child: Visibility(
        visible: !hideBehindPlayer,
        maintainState: true,
        child: TickerMode(
          enabled: isMiniSurface,
          child: shellScaffold,
        ),
      ),
    );
  }

  static SystemUiOverlayStyle _systemOverlayStyle(bool isLight) {
    final iconBrightness = isLight ? Brightness.dark : Brightness.light;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      statusBarIconBrightness: iconBrightness,
      statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
      systemNavigationBarIconBrightness: iconBrightness,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarContrastEnforced: false,
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.sidebarCollapsed,
    required this.canGoBack,
    required this.canGoForward,
    required this.showSearchBar,
    required this.rightPanelOpen,
    required this.showSessionButton,
    required this.sessionHighlight,
    required this.sessionTooltip,
    required this.castSupported,
    required this.castConnected,
    required this.activeServer,
    required this.reachable,
    required this.serverLocked,
    required this.customTitleBar,
    required this.onToggleSidebar,
    required this.onBack,
    required this.onForward,
    required this.onOpenCommandCenter,
    required this.onOpenSessions,
    required this.onOpenCast,
    required this.onToggleRightPanel,
  });

  final bool sidebarCollapsed;
  final bool canGoBack;
  final bool canGoForward;
  final bool showSearchBar;
  final bool rightPanelOpen;
  final bool showSessionButton;
  final bool sessionHighlight;
  final String sessionTooltip;
  final bool castSupported;
  final bool castConnected;
  final ServerConfig? activeServer;
  final bool reachable;
  final bool serverLocked;
  final bool customTitleBar;
  final VoidCallback onToggleSidebar;
  final VoidCallback onBack;
  final VoidCallback onForward;
  final VoidCallback onOpenCommandCenter;
  final VoidCallback onOpenSessions;
  final VoidCallback onOpenCast;
  final VoidCallback onToggleRightPanel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final srv = activeServer;
    final shortcutLabel =
        defaultTargetPlatform == TargetPlatform.macOS ? '⌘K' : 'Ctrl K';

    final barContent = Padding(
      padding: EdgeInsets.fromLTRB(12, 0, customTitleBar ? 0 : 12, 0),
      child: Row(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 2),
              const KikiteLogo(size: 24),
              const SizedBox(width: 8),
              Text(
                l10n.appTitle,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  color: c.text,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                tooltip: sidebarCollapsed
                    ? l10n.navExpandSidebar
                    : l10n.navCollapseSidebar,
                visualDensity: VisualDensity.compact,
                onPressed: onToggleSidebar,
                icon: Icon(
                  sidebarCollapsed
                      ? LucideIcons.panelLeftOpen
                      : LucideIcons.panelLeftClose,
                  size: 16,
                  color: c.dim,
                ),
              ),
              IconButton(
                tooltip: l10n.navBack,
                visualDensity: VisualDensity.compact,
                onPressed: canGoBack ? onBack : null,
                icon: Icon(
                  LucideIcons.chevronLeft,
                  size: 17,
                  color: canGoBack
                      ? c.text
                      : c.faint.withValues(alpha: 0.45),
                ),
              ),
              IconButton(
                tooltip: l10n.navForward,
                visualDensity: VisualDensity.compact,
                onPressed: canGoForward ? onForward : null,
                icon: Icon(
                  LucideIcons.chevronRight,
                  size: 17,
                  color: canGoForward
                      ? c.text
                      : c.faint.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
          Expanded(
            child: showSearchBar
                ? Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Material(
                          color: c.elevated,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: c.line),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: onOpenCommandCenter,
                            child: SizedBox(
                              height: 34,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      LucideIcons.search,
                                      size: 14,
                                      color: c.faint,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        l10n.navSearchPlaceholder,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: c.dim,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.card,
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(color: c.line),
                                      ),
                                      child: Text(
                                        shortcutLabel,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: c.dim,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showSessionButton)
                IconButton(
                  tooltip: sessionTooltip,
                  visualDensity: VisualDensity.compact,
                  onPressed: onOpenSessions,
                  icon: Icon(
                    LucideIcons.monitorSpeaker,
                    size: 16,
                    color: sessionHighlight ? c.accent : c.dim,
                  ),
                ),
              if (castSupported)
                IconButton(
                  tooltip: castConnected
                      ? l10n.miscCastingActive
                      : l10n.miscCastToDevice,
                  visualDensity: VisualDensity.compact,
                  onPressed: onOpenCast,
                  icon: Icon(
                    LucideIcons.cast,
                    size: 16,
                    color: castConnected ? c.accent : c.dim,
                  ),
                ),
              IconButton(
                tooltip: rightPanelOpen
                    ? l10n.miscHideQueueLyricsPanelShortcut
                    : l10n.miscShowQueueLyricsPanelShortcut,
                visualDensity: VisualDensity.compact,
                onPressed: onToggleRightPanel,
                icon: Icon(
                  rightPanelOpen
                      ? LucideIcons.panelRightClose
                      : LucideIcons.panelRightOpen,
                  size: 16,
                  color: rightPanelOpen ? c.accent : c.dim,
                ),
              ),
              Consumer(
                builder: (context, ref, _) {
                  final scanInfo = ref.watch(
                    serversProvider.select(
                      (s) => (
                        scanning: s.scanStatus?.scanning == true,
                        scanCount: s.scanStatus?.count ?? 0,
                      ),
                    ),
                  );
                  if (srv != null && !scanInfo.scanning) {
                    return const SizedBox.shrink();
                  }
                  final statusColor = srv == null ? c.faint : c.warn;
                  return Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Material(
                      color: c.elevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                        side: BorderSide(color: c.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: srv == null
                            ? () => context.go('/onboarding')
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 130),
                                child: Text(
                                  srv == null
                                      ? l10n.onboardingSignIn
                                      : l10n.miscScanningCount(
                                          scanInfo.scanCount,
                                        ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (customTitleBar) const DesktopWindowButtons(),
            ],
          ),
        ],
      ),
    );

    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: c.shellSurface,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: DesktopWindowDragArea(
        enabled: customTitleBar,
        child: barContent,
      ),
    );
  }
}

class _CompactDesktopTitleBar extends StatelessWidget {
  const _CompactDesktopTitleBar();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.shellSurface,
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: DesktopWindowDragArea(
          enabled: true,
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              children: [
                const KikiteLogo(size: 18),
                const SizedBox(width: 8),
                Text(
                  context.l10n.appTitle,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: c.text,
                    letterSpacing: -0.2,
                  ),
                ),
                const Spacer(),
                const DesktopWindowButtons(showLeadingDivider: false),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelResizeDivider extends StatefulWidget {
  const _PanelResizeDivider({
    required this.onDragStart,
    required this.onDragDelta,
    required this.onDragEnd,
  });

  final VoidCallback onDragStart;
  final ValueChanged<double> onDragDelta;
  final VoidCallback onDragEnd;

  @override
  State<_PanelResizeDivider> createState() => _PanelResizeDividerState();
}

class _PanelResizeDividerState extends State<_PanelResizeDivider> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final active = _hovered || _dragging;

    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) {
          setState(() => _dragging = true);
          widget.onDragStart();
        },
        onHorizontalDragUpdate: (d) => widget.onDragDelta(d.delta.dx),
        onHorizontalDragEnd: (_) {
          setState(() => _dragging = false);
          widget.onDragEnd();
        },
        onHorizontalDragCancel: () {
          setState(() => _dragging = false);
          widget.onDragEnd();
        },
        child: SizedBox(
          width: 6,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: active ? 2 : 1,
              color: active
                  ? c.accent.withValues(alpha: 0.75)
                  : c.line.withValues(alpha: 0.65),
            ),
          ),
        ),
      ),
    );
  }
}

Future<List<Track>> _resolveDroppedTracks(
  WidgetRef ref,
  MusicDragPayload payload,
) async {
  if (payload.tracks.isNotEmpty) return payload.tracks;
  final album = payload.album;
  if (album == null) return const [];
  final localTracks = ref
      .read(downloadsProvider)
      .completedTracksForContainer('album', album.id);
  if (localTracks != null && localTracks.isNotEmpty) {
    return localTracks;
  }
  final client = ref.read(subsonicClientProvider);
  if (client == null) return const [];
  final detail = await client.getAlbum(album.id);
  return detail.songs;
}

Future<void> _handleQueueDrop(
  BuildContext context,
  WidgetRef ref,
  MusicDragPayload payload,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = context.l10n;
  try {
    final tracks = await _resolveDroppedTracks(ref, payload);
    if (tracks.isEmpty) return;
    final playNext = HardwareKeyboard.instance.isShiftPressed;
    final ctrl = ref.read(playbackControllerProvider);
    if (playNext) {
      await ctrl.playNext(tracks);
    } else {
      await ctrl.addToQueue(tracks);
    }
    if (!context.mounted || messenger == null) return;
    final message = playNext
        ? l10n.miscBulkPlayingNext(tracks.length)
        : l10n.miscBulkAddedToQueue(tracks.length);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  } on SubsonicException catch (e) {
    if (context.mounted && messenger != null) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  } catch (e) {
    if (context.mounted && messenger != null) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

Future<void> _handlePlaylistDrop(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
  MusicDragPayload payload,
) async {
  if (playlist.id.startsWith('smart:')) return;
  final client = ref.read(subsonicClientProvider);
  if (client == null) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = context.l10n;
  try {
    final tracks = await _resolveDroppedTracks(ref, payload);
    if (tracks.isEmpty) return;
    final songIds = [for (final t in tracks) t.id];
    await client.updatePlaylist(
      playlistId: playlist.id,
      songIdsToAdd: songIds,
    );
    if (!context.mounted) return;
    invalidatePlaylistCaches(ref, playlistId: playlist.id);
    final itemLabel = payload.isAlbum
        ? payload.album!.name
        : (tracks.length == 1
              ? tracks.first.title
              : l10n.miscTracksCountRaw(tracks.length));
    messenger?.showSnackBar(
      SnackBar(
        content: Text(l10n.brwAddedItemToPlaylist(itemLabel, playlist.name)),
      ),
    );
  } on SubsonicException catch (e) {
    if (context.mounted && messenger != null) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.brwFailedAddToPlaylist(e.message))),
      );
    }
  } catch (e) {
    if (context.mounted && messenger != null) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.brwFailedAddToPlaylist('$e'))),
      );
    }
  }
}

class _DockedRightPanel extends ConsumerWidget {
  const _DockedRightPanel({
    required this.overAmbience,
    required this.onClose,
  });

  final bool overAmbience;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final activeTab = ref.watch(desktopRightPanelTabProvider);
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    final surfaceColor = overAmbience
        ? c.shellSurface.withValues(alpha: c.isLight ? 0.84 : 0.76)
        : c.shellSurface.withValues(alpha: 0.94);

    return QueueDropTarget(
      enabled: isDesktopDragEnabled,
      dropHintLabel: l10n.actionAddToQueue,
      onDrop: (payload) => _handleQueueDrop(context, ref, payload),
      child: Container(
        color: surfaceColor,
        child: Column(
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: c.line.withValues(alpha: 0.6)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: c.elevated.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: c.line.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _PanelSegmentButton(
                              icon: LucideIcons.listMusic,
                              label: queueCount > 0
                                  ? '${l10n.navQueue} ($queueCount)'
                                  : l10n.navQueue,
                              selected: activeTab == DesktopRightPanelTab.queue,
                              onTap: () => ref
                                  .read(desktopRightPanelTabProvider.notifier)
                                  .select(DesktopRightPanelTab.queue),
                            ),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: _PanelSegmentButton(
                              icon: LucideIcons.micVocal,
                              label: l10n.navLyrics,
                              selected:
                                  activeTab == DesktopRightPanelTab.lyrics,
                              onTap: () => ref
                                  .read(desktopRightPanelTabProvider.notifier)
                                  .select(DesktopRightPanelTab.lyrics),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: l10n.miscClosePanel,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: onClose,
                    icon: Icon(LucideIcons.x, size: 15, color: c.dim),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RepaintBoundary(
                child: activeTab == DesktopRightPanelTab.queue
                    ? const QueuePanel()
                    : const LyricsView(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PanelSegmentButton extends StatelessWidget {
  const _PanelSegmentButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.accentDim : Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13,
                color: selected ? c.accent : c.dim,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? c.text : c.dim,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthExpiredBanner extends StatelessWidget {
  const _AuthExpiredBanner({
    required this.errorMessage,
    required this.onReauthenticate,
    this.onSwitchServer,
    required this.onDismiss,
  });

  final String errorMessage;
  final VoidCallback onReauthenticate;
  final VoidCallback? onSwitchServer;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final isCompact = MediaQuery.sizeOf(context).width < 520;
    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('auth-expired-banner'),
        margin: const EdgeInsets.fromLTRB(
          AppTokens.spaceLg,
          AppTokens.spaceSm,
          AppTokens.spaceLg,
          0,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? AppTokens.spaceSm + 2 : AppTokens.spaceMd,
          vertical: AppTokens.spaceXs,
        ),
        decoration: BoxDecoration(
          color: c.err.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: c.err.withValues(alpha: 0.40)),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.keyRound, size: 16, color: c.err),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.miscSignInFailed(errorMessage),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              style: isCompact
                  ? TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    )
                  : null,
              onPressed: onReauthenticate,
              child: Text(l10n.onboardingSignIn),
            ),
            if (onSwitchServer != null && !isCompact)
              TextButton(
                onPressed: onSwitchServer,
                child: Text(l10n.miscSwitchServer),
              ),
            IconButton(
              tooltip: l10n.miscDismiss,
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: Icon(LucideIcons.x, size: 15, color: c.dim),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({
    required this.isDeviceOffline,
    this.isManualOffline = false,
    this.onGoOnline,
    required this.onTapDownloads,
  });

  final bool isDeviceOffline;
  final bool isManualOffline;
  final VoidCallback? onGoOnline;
  final VoidCallback onTapDownloads;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppTokens.spaceLg,
        AppTokens.spaceSm,
        AppTokens.spaceLg,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceMd,
        vertical: AppTokens.spaceSm,
      ),
      decoration: BoxDecoration(
        color: c.warn.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.warn.withValues(alpha: 0.40)),
      ),
      child: Row(
        children: [
          Icon(
            isManualOffline ? LucideIcons.cloudOff : LucideIcons.wifiOff,
            size: 16,
            color: c.warn,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isManualOffline
                  ? context.l10n.miscOfflineModeActiveBanner
                  : (isDeviceOffline
                        ? context.l10n.miscNoInternetOfflineBanner
                        : context.l10n.miscServerUnreachableOfflineBanner),
              style: TextStyle(color: c.warn, fontSize: 12),
            ),
          ),
          if (onGoOnline != null)
            TextButton(
              onPressed: onGoOnline,
              child: Text(context.l10n.miscGoOnline),
            ),
          TextButton(
            onPressed: onTapDownloads,
            child: Text(context.l10n.navDownloads),
          ),
        ],
      ),
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({
    required this.version,
    required this.actionLabel,
    required this.onDownload,
    required this.onDismiss,
  });

  final String version;
  final String actionLabel;
  final VoidCallback? onDownload;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final isCompact = MediaQuery.sizeOf(context).width < 520;
    final displayActionLabel =
        isCompact && actionLabel.startsWith('Download & ')
            ? l10n.miscUpdate
            : actionLabel;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppTokens.spaceLg,
        AppTokens.spaceSm,
        AppTokens.spaceLg,
        0,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? AppTokens.spaceSm + 2 : AppTokens.spaceMd,
        vertical: AppTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: c.accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.sparkles, size: 16, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.miscKikiteUpdateAvailable(version),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.text,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            style: isCompact
                ? TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  )
                : null,
            onPressed: onDownload,
            child: Text(displayActionLabel),
          ),
          IconButton(
            tooltip: l10n.miscDismiss,
            visualDensity: VisualDensity.compact,
            onPressed: onDismiss,
            icon: Icon(LucideIcons.x, size: 15, color: c.dim),
          ),
        ],
      ),
    );
  }
}

class _DesktopSidebar extends ConsumerWidget {
  const _DesktopSidebar({
    required this.collapsed,
    required this.currentPath,
    required this.currentQuery,
    required this.showSearchItem,
    this.showDownloadsItem = true,
    required this.activeServer,
    required this.reachable,
    this.serverLocked = false,
    required this.onNavigateRoute,
    required this.onCreatePlaylist,
  });

  final bool collapsed;
  final String currentPath;
  final Map<String, String> currentQuery;
  final bool showSearchItem;
  final bool showDownloadsItem;
  final ServerConfig? activeServer;
  final bool reachable;
  final bool serverLocked;
  final ValueChanged<String> onNavigateRoute;
  final VoidCallback onCreatePlaylist;

  List<_DesktopNavItem> _navItems(AppLocalizations l10n) => [
    _DesktopNavItem(
      label: l10n.navHome,
      icon: LucideIcons.house,
      route: '/',
      isSelected: (p, _) => p == '/' || p == '/home',
    ),
    if (showSearchItem)
      _DesktopNavItem(
        label: l10n.navSearch,
        icon: LucideIcons.search,
        route: '/search',
        isSelected: (p, _) => p.startsWith('/search'),
      ),
    _DesktopNavItem(
      label: l10n.navFavorites,
      icon: LucideIcons.heart,
      route: '/library?tab=favorites',
      isSelected: (p, q) => p == '/library' && q['tab'] == 'favorites',
    ),
    _DesktopNavItem(
      label: l10n.navAlbums,
      icon: LucideIcons.disc3,
      route: '/library?tab=albums',
      isSelected: (p, q) =>
          p == '/library' &&
          (q['tab'] == null || q['tab']!.isEmpty || q['tab'] == 'albums'),
    ),
    _DesktopNavItem(
      label: l10n.navSongs,
      icon: LucideIcons.music,
      route: '/library?tab=tracks',
      isSelected: (p, q) => p == '/library' && q['tab'] == 'tracks',
    ),
    _DesktopNavItem(
      label: l10n.navArtists,
      icon: LucideIcons.users,
      route: '/library?tab=artists',
      isSelected: (p, q) => p == '/library' && q['tab'] == 'artists',
    ),
    _DesktopNavItem(
      label: l10n.navPlaylists,
      icon: LucideIcons.listMusic,
      route: '/library?tab=playlists',
      isSelected: (p, q) => p == '/library' && q['tab'] == 'playlists',
    ),
    if (showDownloadsItem)
      _DesktopNavItem(
        label: l10n.navDownloads,
        icon: LucideIcons.download,
        route: '/downloads',
        isSelected: (p, _) => p.startsWith('/downloads'),
      ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final srv = activeServer;
    final width = collapsed ? 82.0 : 236.0;
    final items = _navItems(l10n);
    final playlists = ref.watch(
      homeFeedProvider.select(
        (a) => a.asData?.value.playlists ?? const <Playlist>[],
      ),
    );

    return AnimatedContainer(
      duration: AppTokens.uiMotion,
      curve: Curves.easeOutCubic,
      width: width,
      decoration: BoxDecoration(
        color: c.shellSurface,
        border: Border(right: BorderSide(color: c.line)),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: collapsed ? 6 : 10,
        vertical: 10,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showExpanded = !collapsed && constraints.maxWidth >= 170;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!showExpanded)
                Expanded(
                  child: ListView(
                    children: [
                      for (final item in items) ...[
                        _SidebarNavItem(
                          icon: item.icon,
                          label: item.label,
                          selected: item.isSelected(currentPath, currentQuery),
                          collapsed: true,
                          onTap: () => onNavigateRoute(item.route),
                        ),
                        const SizedBox(height: 4),
                      ],
                      if (srv != null || playlists.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Divider(color: c.line, height: 1),
                        ),
                        if (srv != null)
                          Center(
                            child: IconButton(
                              tooltip: l10n.actionCreatePlaylist,
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 32,
                              ),
                              onPressed: onCreatePlaylist,
                              icon: Icon(
                                LucideIcons.plus,
                                size: 16,
                                color: c.accent,
                              ),
                            ),
                          ),
                        const SizedBox(height: 4),
                        for (final pl in playlists)
                          _SidebarPlaylistItem(
                            playlist: pl,
                            selected:
                                currentPath ==
                                '/playlist/${Uri.encodeComponent(pl.id)}',
                            collapsed: true,
                            onTap: () => context.push(
                              '/playlist/${Uri.encodeComponent(pl.id)}',
                            ),
                          ),
                      ],
                    ],
                  ),
                )
              else
                Expanded(
                  child: ListView(
                    children: [
                      for (final item in items) ...[
                        _SidebarNavItem(
                          icon: item.icon,
                          label: item.label,
                          selected: item.isSelected(currentPath, currentQuery),
                          collapsed: false,
                          onTap: () => onNavigateRoute(item.route),
                        ),
                        const SizedBox(height: 2),
                      ],
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.navPlaylists.toUpperCase(),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                            IconButton(
                              tooltip: l10n.actionCreatePlaylist,
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              onPressed: onCreatePlaylist,
                              icon: Icon(
                                LucideIcons.plus,
                                size: 15,
                                color: c.accent,
                              ),
                            ),
                            const SizedBox(width: 2),
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => context.go(
                                srv != null
                                    ? '/library?tab=playlists'
                                    : '/onboarding',
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Text(
                                  l10n.commonSeeAll,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.accent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (playlists.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            srv == null
                                ? l10n.miscSignInToViewPlaylists
                                : l10n.miscNoPlaylistsYet,
                            style: TextStyle(color: c.faint, fontSize: 11.5),
                          ),
                        )
                      else
                        for (final pl in playlists)
                          _SidebarPlaylistItem(
                            playlist: pl,
                            selected:
                                currentPath ==
                                '/playlist/${Uri.encodeComponent(pl.id)}',
                            onTap: () => context.push(
                              '/playlist/${Uri.encodeComponent(pl.id)}',
                            ),
                          ),
                    ],
                  ),
                ),
              if (srv == null) ...[
                Divider(color: c.line, height: 16),
                Material(
                  color: c.elevated,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: c.line),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.go('/onboarding'),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: !showExpanded ? 0 : 10,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisAlignment: !showExpanded
                            ? MainAxisAlignment.center
                            : MainAxisAlignment.start,
                        children: [
                          Icon(LucideIcons.logIn, size: 16, color: c.accent),
                          if (showExpanded) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    l10n.onboardingSignIn,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.text,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    l10n.miscGuestShareMode,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: c.dim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ] else if (!serverLocked && showExpanded) ...[
                Divider(color: c.line, height: 16),
                Consumer(
                  builder: (context, ref, _) {
                    final scanInfo = ref.watch(
                      serversProvider.select(
                        (s) => (
                          scanning: s.scanStatus?.scanning == true,
                          scanCount: s.scanStatus?.count ?? 0,
                        ),
                      ),
                    );
                    final localTrackCount = srv.isLocal
                        ? ref.watch(
                            localLibraryIndexProvider.select(
                              (idx) => idx.trackCount,
                            ),
                          )
                        : 0;
                    final localScan = srv.isLocal
                        ? ref.watch(
                            localLibraryScanProgressProvider.select(
                              (p) => (
                                scanning: p.scanning,
                                processed: p.processedFiles,
                                total: p.totalFiles,
                              ),
                            ),
                          )
                        : (scanning: false, processed: 0, total: 0);
                    final effectiveScanning = srv.isLocal
                        ? localScan.scanning
                        : scanInfo.scanning;
                    final statusColor = (!srv.isLocal && !reachable)
                        ? c.err
                        : (effectiveScanning ? c.warn : c.ok);
                    final subtitleText = srv.isLocal
                        ? (localScan.scanning
                              ? (localScan.total > 0
                                    ? l10n.miscScanningProgress(
                                        localScan.processed,
                                        localScan.total,
                                      )
                                    : l10n.miscScanningFoldersEllipsis)
                              : (localTrackCount > 0
                                    ? '${l10n.settingsLocalFoldersBadge} · ${l10n.trackCountLabel(localTrackCount)}'
                                    : l10n.settingsLocalFoldersBadge))
                        : (scanInfo.scanning
                              ? l10n.miscScanningCount(scanInfo.scanCount)
                              : (srv.serverType.isNotEmpty
                                    ? '${srv.serverType} ${srv.serverVersion}'
                                          .trim()
                                    : Uri.tryParse(srv.baseUrl)?.host ??
                                          l10n.settingsConnected));
                    return Material(
                      color: c.elevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: c.line),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => context.push('/auth'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  if (srv.isLocal)
                                    Icon(
                                      LucideIcons.folderOpen,
                                      size: 16,
                                      color: c.accent,
                                    )
                                  else
                                    ServerBrandIcon(
                                      isOnzoku: srv.isOnzoku,
                                      size: 16,
                                      color: c.dim,
                                    ),
                                  if ((!srv.isLocal && !reachable) ||
                                      effectiveScanning)
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: statusColor,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: c.elevated,
                                            width: 1.2,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      srv.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: c.text,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      subtitleText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: c.dim,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                LucideIcons.chevronsUpDown,
                                size: 14,
                                color: c.faint,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 4),
              _SidebarNavItem(
                icon: LucideIcons.settings,
                label: l10n.navSettings,
                selected: false,
                collapsed: !showExpanded,
                onTap: () => context.push('/settings'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SidebarPlaylistItem extends ConsumerWidget {
  const _SidebarPlaylistItem({
    required this.playlist,
    required this.selected,
    required this.onTap,
    this.collapsed = false,
  });

  final Playlist playlist;
  final bool selected;
  final VoidCallback onTap;
  final bool collapsed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final canDrop =
        isDesktopDragEnabled && ref.watch(subsonicClientProvider) != null;

    return PlaylistDropTarget(
      playlist: playlist,
      enabled: canDrop,
      onDrop: (payload) => _handlePlaylistDrop(context, ref, playlist, payload),
      builder: (context, isHovering) {
        if (collapsed) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Tooltip(
              message: playlist.name,
              child: Center(
                child: Material(
                  color: isHovering
                      ? c.accent.withValues(alpha: 0.18)
                      : (selected ? c.elevated : Colors.transparent),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: isHovering
                          ? c.accent
                          : (selected ? c.accent : Colors.transparent),
                      width: isHovering ? 2 : 1.5,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: PlaylistCoverArt(
                        playlist: playlist,
                        size: 40,
                        borderRadius: 7,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Material(
            color: isHovering
                ? c.accent.withValues(alpha: 0.16)
                : (selected ? c.elevated : Colors.transparent),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                color: isHovering
                    ? c.accent
                    : (selected
                          ? c.accentLine.withValues(alpha: 0.45)
                          : Colors.transparent),
                width: isHovering ? 1.5 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    PlaylistCoverArt(
                      playlist: playlist,
                      size: 36,
                      borderRadius: 6,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            playlist.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: (selected || isHovering)
                                  ? c.accent
                                  : c.text,
                              fontSize: 12.5,
                              fontWeight: (selected || isHovering)
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${context.l10n.trackCountLabel(playlist.songCount)} · ${_formatPlaylistDuration(playlist.duration)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.dim, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                    if (isHovering) ...[
                      const SizedBox(width: 6),
                      Icon(LucideIcons.plus, size: 14, color: c.accent),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.elevated : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(
          color: selected
              ? c.accentLine.withValues(alpha: 0.45)
              : Colors.transparent,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: collapsed
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 18,
                      color: selected ? c.accent : c.dim,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.1,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? c.accent : c.dim,
                      ),
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: AppTokens.uiMotion,
                      width: 3,
                      height: selected ? 16 : 0,
                      margin: EdgeInsets.only(right: selected ? 8 : 0),
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Icon(
                      icon,
                      size: 17,
                      color: selected ? c.accent : c.dim,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: selected ? c.text : c.dim,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _CastingStatusStrip extends StatelessWidget {
  const _CastingStatusStrip({
    required this.deviceName,
    required this.onTap,
  });

  final String deviceName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.accent.withValues(alpha: 0.14),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: c.accent.withValues(alpha: 0.3)),
            ),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.cast, size: 14, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.miscCastingToDevice(deviceName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.accent,
                  ),
                ),
              ),
              Icon(LucideIcons.chevronRight, size: 14, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }
}
