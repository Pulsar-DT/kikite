import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/subsonic_auth.dart';
import '../core/api/subsonic_models.dart';
import '../core/audio/playback_controller.dart';
import '../core/desktop/desktop_shortcuts.dart';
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
import '../features/player/player_widgets.dart';
import '../features/playlists/playlist_dialogs.dart';
import '../features/search/command_palette.dart';
import '../features/sessions/sessions_sheet.dart';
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
    _webMediaSession?.dispose();
    _webMediaSession = null;
    HardwareKeyboard.instance.removeHandler(_handleShellKeyEvent);
    super.dispose();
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
    if (event is! KeyDownEvent) return false;
    if (isCommandOverlayOpen || _isModalOverlayActive()) return false;

    final hw = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final ctrlOrMeta = hw.isControlPressed || hw.isMetaPressed;
    final alt = hw.isAltPressed;
    final shift = hw.isShiftPressed;

    if (ctrlOrMeta && !alt && !shift && key == LogicalKeyboardKey.keyK) {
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

  bool get _isWorkspaceRoute => _path.startsWith('/workspace');

  bool get _isDetailRoute =>
      _path.startsWith('/album/') ||
      _path.startsWith('/artist/') ||
      _path.startsWith('/playlist/') ||
      _path.startsWith('/quick-pick/') ||
      _path.startsWith('/share/');

  String get _mobileTitle {
    if (_isWorkspaceRoute) return 'Workspace';
    if (_path.startsWith('/album/')) return 'Album';
    if (_path.startsWith('/artist/')) return 'Artist';
    if (_path.startsWith('/playlist/')) return 'Playlist';
    if (_path.startsWith('/quick-pick/')) return 'Quick Pick';
    if (_path.startsWith('/share/')) return 'Share';
    return NavDest.fromLocation(_path).label;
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
    final dest = _isDetailRoute
        ? NavDest.library
        : NavDest.fromLocation(_path);
    final c = context.colors;
    final srvInfo = ref.watch(
      serversProvider.select(
        (s) => (
          activeServer: s.activeServer,
          reachable: s.reachable,
        ),
      ),
    );
    final shellSettings = ref.watch(
      settingsProvider.select(
        (s) => (
          ambienceStyle: s.ambienceStyle,
          showDesktopTopSearchBar: s.showDesktopTopSearchBar,
          rightPanelOpen: s.rightPanelOpen,
          rightPanelWidth: s.rightPanelWidth,
          desktopCustomTitleBar: s.desktopCustomTitleBar,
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
          highlight: s.isHighlightActive,
          isRemote: s.isRemoteControlling,
          remoteName: s.primaryRemoteOutputDevice?.name,
        ),
      ),
    );
    final isDeviceOffline = ref.watch(isDeviceOfflineProvider);
    final availableUpdate = kIsWeb
        ? null
        : ref.watch(updateBannerProvider.select((s) => s.availableRelease));
    final installMethod = ref.watch(installMethodProvider);
    final updateDownloading = ref.watch(
      desktopUpdateProvider.select((s) => s.downloading),
    );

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
          if (isDeviceOffline ||
              (srvInfo.activeServer != null && !srvInfo.reachable))
            _OfflineBanner(
              isDeviceOffline: isDeviceOffline,
              onTapDownloads: () => _selectDest(NavDest.downloads.index),
            ),
          if (availableUpdate != null)
            _UpdateBanner(
              version: availableUpdate.version,
              actionLabel: updateDownloading
                  ? 'Downloading…'
                  : installMethod.updateActionLabel,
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

    final isMiniSurface = ref.watch(
      playerSurfaceProvider.select((s) => s == PlayerSurfaceMode.mini),
    );
    final serverLocked = ref.watch(
      webSettingsProvider.select((w) => w.serverLock),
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

      final desktopBody = useAmbience
          ? AmbienceBackdrop(
              style: shellSettings.ambienceStyle,
              palette: palette,
              isDesktop: true,
              child: desktopMainArea,
            )
          : desktopMainArea;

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
                castSupported: castInfo.supported,
                castConnected: castInfo.connected,
                activeServer: srvInfo.activeServer,
                reachable: srvInfo.reachable,
                serverLocked: serverLocked,
                customTitleBar:
                    shellSettings.desktopCustomTitleBar &&
                    DesktopWindow.isSupported,
                onToggleSidebar: () => setState(
                  () => _sidebarCollapsed = !_sidebarCollapsed,
                ),
                onBack: _goBack,
                onForward: _goForward,
                onOpenCommandCenter: () =>
                    unawaited(showCommandCenterDialog(context, ref)),
                onOpenCast: () => unawaited(showCastSheet(context, ref)),
                onToggleRightPanel: () => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setRightPanelOpen(!shellSettings.rightPanelOpen),
                ),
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
      final mobileBody = useAmbience
          ? AmbienceBackdrop(
              style: shellSettings.ambienceStyle,
              palette: palette,
              isDesktop: false,
              child: contentWithBanner,
            )
          : contentWithBanner;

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
          leading: (_isDetailRoute || _isWorkspaceRoute)
              ? IconButton(
                  tooltip: 'Back',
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
          title: Text(_mobileTitle),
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
                      'Scanning',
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
                label: const Text('Sign in'),
              ),
            if (isNarrowMobile) ...[
              if (sessionInfo.supported && sessionInfo.highlight)
                IconButton(
                  tooltip:
                      sessionInfo.isRemote && sessionInfo.remoteName != null
                      ? 'Controlling ${sessionInfo.remoteName}'
                      : 'Listening session',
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
                      ? 'Casting to ${castInfo.deviceName}'
                      : 'Cast to device',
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
                tooltip: 'More actions',
                icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
                onSelected: (value) {
                  switch (value) {
                    case 'server':
                      context.push('/auth');
                    case 'session':
                      unawaited(showSessionsSheet(context, ref));
                    case 'workspace':
                      if (_isWorkspaceRoute) {
                        context.go('/');
                      } else {
                        context.push('/workspace');
                      }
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
                          ServerBrandIcon(
                            isOnzoku: srvInfo.activeServer?.isOnzoku == true,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          const Text('Switch server'),
                        ],
                      ),
                    ),
                  if (sessionInfo.supported)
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
                                ? 'Controlling ${sessionInfo.remoteName}'
                                : 'Listening session',
                          ),
                        ],
                      ),
                    ),
                  PopupMenuItem<String>(
                    value: 'workspace',
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.layoutGrid,
                          size: 18,
                          color: _isWorkspaceRoute ? c.accent : null,
                        ),
                        const SizedBox(width: 10),
                        Text(_isWorkspaceRoute ? 'Leave workspace' : 'Workspace'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'settings',
                    child: Row(
                      children: [
                        Icon(LucideIcons.settings, size: 18),
                        SizedBox(width: 10),
                        Text('Settings'),
                      ],
                    ),
                  ),
                ],
              ),
            ] else ...[
              if (hasAccount && !_isDetailRoute && !serverLocked)
                IconButton(
                  tooltip: 'Switch server',
                  onPressed: () => context.push('/auth'),
                  icon: ServerBrandIcon(
                    isOnzoku: srvInfo.activeServer?.isOnzoku == true,
                    size: 19,
                  ),
                ),
              if (sessionInfo.supported)
                IconButton(
                  tooltip:
                      sessionInfo.isRemote && sessionInfo.remoteName != null
                      ? 'Controlling ${sessionInfo.remoteName}'
                      : 'Listening session',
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
                      ? 'Casting to ${castInfo.deviceName}'
                      : 'Cast to device',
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
                tooltip: 'Workspace',
                onPressed: () {
                  if (_isWorkspaceRoute) {
                    context.go('/');
                  } else {
                    context.push('/workspace');
                  }
                },
                icon: Icon(
                  LucideIcons.layoutGrid,
                  size: 20,
                  color: _isWorkspaceRoute ? c.accent : null,
                ),
              ),
              IconButton(
                tooltip: 'Settings',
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
            : NavigationBar(
                height: 66,
                backgroundColor: c.shellSurface,
                indicatorColor: c.accentDim,
                selectedIndex: dest.index,
                onDestinationSelected: _selectDest,
                destinations: [
                  for (final d in NavDest.values)
                    NavigationDestination(
                      icon: Icon(d.icon, size: 19, color: c.faint),
                      selectedIcon: Icon(d.icon, size: 19, color: c.accent),
                      label: d.label,
                    ),
                ],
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemOverlayStyle(c.isLight),
      child: TickerMode(
        enabled: isMiniSurface,
        child: shellScaffold,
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

class _DesktopTopBar extends StatefulWidget {
  const _DesktopTopBar({
    required this.sidebarCollapsed,
    required this.canGoBack,
    required this.canGoForward,
    required this.showSearchBar,
    required this.rightPanelOpen,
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
    required this.onOpenCast,
    required this.onToggleRightPanel,
  });

  final bool sidebarCollapsed;
  final bool canGoBack;
  final bool canGoForward;
  final bool showSearchBar;
  final bool rightPanelOpen;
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
  final VoidCallback onOpenCast;
  final VoidCallback onToggleRightPanel;

  @override
  State<_DesktopTopBar> createState() => _DesktopTopBarState();
}

class _DesktopTopBarState extends State<_DesktopTopBar>
    with WidgetsBindingObserver {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.customTitleBar) {
      unawaited(_refreshMaximized());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    if (widget.customTitleBar) {
      unawaited(_refreshMaximized());
    }
  }

  @override
  void didUpdateWidget(covariant _DesktopTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.customTitleBar && !oldWidget.customTitleBar) {
      unawaited(_refreshMaximized());
    }
  }

  Future<void> _refreshMaximized() async {
    final maximized = await DesktopWindow.isMaximized();
    if (mounted && maximized != _isMaximized) {
      setState(() => _isMaximized = maximized);
    }
  }

  Future<void> _handleToggleMaximize() async {
    await DesktopWindow.toggleMaximize();
    final maximized = await DesktopWindow.isMaximized();
    if (mounted) {
      setState(() => _isMaximized = maximized);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = widget.activeServer;
    final shortcutLabel =
        defaultTargetPlatform == TargetPlatform.macOS ? '⌘K' : 'Ctrl K';

    final barContent = Container(
      height: 52,
      padding: EdgeInsets.fromLTRB(12, 0, widget.customTitleBar ? 8 : 12, 0),
      decoration: BoxDecoration(
        color: c.shellSurface,
        border: Border(bottom: BorderSide(color: c.line)),
      ),
      child: Row(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 2),
              const KikiteLogo(size: 24),
              const SizedBox(width: 8),
              Text(
                'Kikite',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  color: c.text,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                tooltip: widget.sidebarCollapsed
                    ? 'Expand sidebar'
                    : 'Collapse sidebar',
                visualDensity: VisualDensity.compact,
                onPressed: widget.onToggleSidebar,
                icon: Icon(
                  widget.sidebarCollapsed
                      ? LucideIcons.panelLeftOpen
                      : LucideIcons.panelLeftClose,
                  size: 16,
                  color: c.dim,
                ),
              ),
              IconButton(
                tooltip: 'Back',
                visualDensity: VisualDensity.compact,
                onPressed: widget.canGoBack ? widget.onBack : null,
                icon: Icon(
                  LucideIcons.chevronLeft,
                  size: 17,
                  color: widget.canGoBack
                      ? c.text
                      : c.faint.withValues(alpha: 0.45),
                ),
              ),
              IconButton(
                tooltip: 'Forward',
                visualDensity: VisualDensity.compact,
                onPressed: widget.canGoForward ? widget.onForward : null,
                icon: Icon(
                  LucideIcons.chevronRight,
                  size: 17,
                  color: widget.canGoForward
                      ? c.text
                      : c.faint.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
          Expanded(
            child: widget.showSearchBar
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
                            onTap: widget.onOpenCommandCenter,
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
                                        'Search tracks, albums, artists...',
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
              if (widget.castSupported)
                IconButton(
                  tooltip: widget.castConnected
                      ? 'Casting active'
                      : 'Cast to device',
                  visualDensity: VisualDensity.compact,
                  onPressed: widget.onOpenCast,
                  icon: Icon(
                    LucideIcons.cast,
                    size: 16,
                    color: widget.castConnected ? c.accent : c.dim,
                  ),
                ),
              IconButton(
                tooltip: widget.rightPanelOpen
                    ? 'Hide Queue & Lyrics panel (Q)'
                    : 'Show Queue & Lyrics panel (Q)',
                visualDensity: VisualDensity.compact,
                onPressed: widget.onToggleRightPanel,
                icon: Icon(
                  widget.rightPanelOpen
                      ? LucideIcons.panelRightClose
                      : LucideIcons.panelRightOpen,
                  size: 16,
                  color: widget.rightPanelOpen ? c.accent : c.dim,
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
                                      ? 'Sign in'
                                      : 'Scanning (${scanInfo.scanCount})',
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
              if (widget.customTitleBar) ...[
                const SizedBox(width: 8),
                Container(width: 1, height: 18, color: c.line),
                const SizedBox(width: 4),
                _WindowControlButton(
                  tooltip: 'Minimize',
                  icon: LucideIcons.minus,
                  onTap: () => unawaited(DesktopWindow.minimize()),
                ),
                _WindowControlButton(
                  tooltip: _isMaximized ? 'Restore' : 'Maximize',
                  icon: _isMaximized ? LucideIcons.copy : LucideIcons.square,
                  iconSize: 13,
                  onTap: () => unawaited(_handleToggleMaximize()),
                ),
                _WindowControlButton(
                  tooltip: 'Close',
                  icon: LucideIcons.x,
                  isClose: true,
                  onTap: () => unawaited(DesktopWindow.close()),
                ),
              ],
            ],
          ),
        ],
      ),
    );

    if (!widget.customTitleBar) {
      return barContent;
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => unawaited(DesktopWindow.startDrag()),
      onDoubleTap: () => unawaited(_handleToggleMaximize()),
      child: barContent,
    );
  }
}

class _CompactDesktopTitleBar extends StatefulWidget {
  const _CompactDesktopTitleBar();

  @override
  State<_CompactDesktopTitleBar> createState() =>
      _CompactDesktopTitleBarState();
}

class _CompactDesktopTitleBarState extends State<_CompactDesktopTitleBar>
    with WidgetsBindingObserver {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshMaximized());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    unawaited(_refreshMaximized());
  }

  Future<void> _refreshMaximized() async {
    final maximized = await DesktopWindow.isMaximized();
    if (mounted && maximized != _isMaximized) {
      setState(() => _isMaximized = maximized);
    }
  }

  Future<void> _handleToggleMaximize() async {
    await DesktopWindow.toggleMaximize();
    final maximized = await DesktopWindow.isMaximized();
    if (mounted) {
      setState(() => _isMaximized = maximized);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.shellSurface,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanStart: (_) => unawaited(DesktopWindow.startDrag()),
        onDoubleTap: () => unawaited(_handleToggleMaximize()),
        child: Container(
          height: 38,
          padding: const EdgeInsets.only(left: 12, right: 6),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: c.line)),
          ),
          child: Row(
            children: [
              const KikiteLogo(size: 18),
              const SizedBox(width: 8),
              Text(
                'Kikite',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: c.text,
                  letterSpacing: -0.2,
                ),
              ),
              const Spacer(),
              _WindowControlButton(
                tooltip: 'Minimize',
                icon: LucideIcons.minus,
                onTap: () => unawaited(DesktopWindow.minimize()),
              ),
              _WindowControlButton(
                tooltip: _isMaximized ? 'Restore' : 'Maximize',
                icon: _isMaximized ? LucideIcons.copy : LucideIcons.square,
                iconSize: 13,
                onTap: () => unawaited(_handleToggleMaximize()),
              ),
              _WindowControlButton(
                tooltip: 'Close',
                icon: LucideIcons.x,
                isClose: true,
                onTap: () => unawaited(DesktopWindow.close()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WindowControlButton extends StatefulWidget {
  const _WindowControlButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.iconSize = 14,
    this.isClose = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final double iconSize;
  final bool isClose;

  @override
  State<_WindowControlButton> createState() => _WindowControlButtonState();
}

class _WindowControlButtonState extends State<_WindowControlButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bgColor = _hovered
        ? (widget.isClose
              ? c.err.withValues(alpha: 0.85)
              : c.elevated)
        : Colors.transparent;
    final fgColor = _hovered
        ? (widget.isClose ? Colors.white : c.text)
        : c.dim;

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 32,
            height: 30,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: widget.iconSize, color: fgColor),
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
    final activeTab = ref.watch(desktopRightPanelTabProvider);
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    final surfaceColor = overAmbience
        ? c.shellSurface.withValues(alpha: c.isLight ? 0.84 : 0.76)
        : c.shellSurface.withValues(alpha: 0.94);

    return Container(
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
                      border: Border.all(color: c.line.withValues(alpha: 0.7)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _PanelSegmentButton(
                            icon: LucideIcons.listMusic,
                            label: queueCount > 0 ? 'Queue ($queueCount)' : 'Queue',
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
                            label: 'Lyrics',
                            selected: activeTab == DesktopRightPanelTab.lyrics,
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
                  tooltip: 'Close panel',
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

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({
    required this.isDeviceOffline,
    required this.onTapDownloads,
  });

  final bool isDeviceOffline;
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
          Icon(LucideIcons.wifiOff, size: 16, color: c.warn),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isDeviceOffline
                  ? 'No internet connection — offline mode'
                  : 'Server unreachable — offline mode',
              style: TextStyle(color: c.warn, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: onTapDownloads,
            child: const Text('Downloads'),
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
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppTokens.spaceLg,
        AppTokens.spaceSm,
        AppTokens.spaceLg,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceMd,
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
              'Kikite v$version is available',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.text,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: onDownload,
            child: Text(actionLabel),
          ),
          IconButton(
            tooltip: 'Dismiss',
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
  final ServerConfig? activeServer;
  final bool reachable;
  final bool serverLocked;
  final ValueChanged<String> onNavigateRoute;
  final VoidCallback onCreatePlaylist;

  List<_DesktopNavItem> get _navItems => [
    _DesktopNavItem(
      label: 'Home',
      icon: LucideIcons.house,
      route: '/',
      isSelected: (p, _) => p == '/' || p == '/home',
    ),
    if (showSearchItem)
      _DesktopNavItem(
        label: 'Search',
        icon: LucideIcons.search,
        route: '/search',
        isSelected: (p, _) => p.startsWith('/search'),
      ),
    _DesktopNavItem(
      label: 'Favorites',
      icon: LucideIcons.heart,
      route: '/library?tab=favorites',
      isSelected: (p, q) => p == '/library' && q['tab'] == 'favorites',
    ),
    _DesktopNavItem(
      label: 'Albums',
      icon: LucideIcons.disc3,
      route: '/library?tab=albums',
      isSelected: (p, q) =>
          p == '/library' &&
          (q['tab'] == null || q['tab']!.isEmpty || q['tab'] == 'albums'),
    ),
    _DesktopNavItem(
      label: 'Tracks',
      icon: LucideIcons.music,
      route: '/library?tab=tracks',
      isSelected: (p, q) => p == '/library' && q['tab'] == 'tracks',
    ),
    _DesktopNavItem(
      label: 'Artists',
      icon: LucideIcons.users,
      route: '/library?tab=artists',
      isSelected: (p, q) => p == '/library' && q['tab'] == 'artists',
    ),
    _DesktopNavItem(
      label: 'Playlists',
      icon: LucideIcons.listMusic,
      route: '/library?tab=playlists',
      isSelected: (p, q) => p == '/library' && q['tab'] == 'playlists',
    ),
    _DesktopNavItem(
      label: 'Downloads',
      icon: LucideIcons.download,
      route: '/downloads',
      isSelected: (p, _) => p.startsWith('/downloads'),
    ),
    _DesktopNavItem(
      label: 'Workspace',
      icon: LucideIcons.layoutGrid,
      route: '/workspace',
      isSelected: (p, _) => p.startsWith('/workspace'),
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final srv = activeServer;
    final width = collapsed ? 82.0 : 236.0;
    final items = _navItems;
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
                              tooltip: 'New playlist',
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
                            selected: currentPath == '/playlist/${pl.id}',
                            collapsed: true,
                            onTap: () => context.push('/playlist/${pl.id}'),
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
                                'PLAYLISTS',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                            IconButton(
                              tooltip: 'New playlist',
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
                                  'See all',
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
                                ? 'Sign in to view playlists'
                                : 'No playlists yet',
                            style: TextStyle(color: c.faint, fontSize: 11.5),
                          ),
                        )
                      else
                        for (final pl in playlists)
                          _SidebarPlaylistItem(
                            playlist: pl,
                            selected: currentPath == '/playlist/${pl.id}',
                            onTap: () => context.push('/playlist/${pl.id}'),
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
                                    'Sign in',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: c.text,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'Guest share mode',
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
                    final statusColor = !reachable
                        ? c.err
                        : (scanInfo.scanning ? c.warn : c.ok);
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
                                  ServerBrandIcon(
                                    isOnzoku: srv.isOnzoku,
                                    size: 16,
                                    color: c.dim,
                                  ),
                                  if (!reachable || scanInfo.scanning)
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
                                      scanInfo.scanning
                                          ? 'Scanning (${scanInfo.scanCount})'
                                          : (srv.serverType.isNotEmpty
                                                ? '${srv.serverType} ${srv.serverVersion}'
                                                      .trim()
                                                : Uri.tryParse(srv.baseUrl)
                                                          ?.host ??
                                                      'Connected'),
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
                label: 'Settings',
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

class _SidebarPlaylistItem extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final c = context.colors;
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Tooltip(
          message: playlist.name,
          child: Center(
            child: Material(
              color: selected ? c.elevated : Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color: selected
                      ? c.accent
                      : Colors.transparent,
                  width: 1.5,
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
        color: selected ? c.elevated : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: selected
                ? c.accentLine.withValues(alpha: 0.45)
                : Colors.transparent,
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
                          color: selected ? c.accent : c.text,
                          fontSize: 12.5,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '${playlist.songCount} ${playlist.songCount == 1 ? 'track' : 'tracks'} · ${_formatPlaylistDuration(playlist.duration)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.dim, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
                  'Casting to $deviceName',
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
