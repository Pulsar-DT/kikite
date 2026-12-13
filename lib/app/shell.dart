import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api/subsonic_models.dart';
import '../core/desktop/update_service.dart';
import '../core/desktop/window_controls.dart';
import '../core/theme/ambience.dart';
import '../core/theme/haptics.dart';
import '../core/theme/tokens.dart';
import '../core/theme/widgets.dart';
import '../features/player/cast_sheet.dart';
import '../features/player/expanded_player_screen.dart';
import '../features/player/lyrics_view.dart';
import '../features/player/player_widgets.dart';
import '../features/playlists/playlist_dialogs.dart';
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

VoidCallback? _closeCommandCenter;

/// Opens or toggles the desktop Command Center floating search & quick-action dialog.
Future<void> showCommandCenterDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  if (_closeCommandCenter != null) {
    _closeCommandCenter!();
    return;
  }
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close Command Center',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (dialogCtx, _, _) {
      _closeCommandCenter = () {
        if (dialogCtx.mounted) {
          Navigator.of(dialogCtx).pop();
        }
      };
      return _CommandCenterDialog(
        onClose: () {
          if (dialogCtx.mounted) {
            Navigator.of(dialogCtx).pop();
          }
        },
      );
    },
    transitionBuilder: (_, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.97, end: 1.0).animate(
          CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
    ),
  ).whenComplete(() {
    _closeCommandCenter = null;
  });
}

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

  Uri get _uri => Uri.tryParse(widget.location) ?? Uri(path: widget.location);
  String get _path => _uri.path.isEmpty ? '/' : _uri.path;

  @override
  void initState() {
    super.initState();
    final initialLoc = widget.location;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(desktopNavHistoryProvider.notifier).recordLocation(initialLoc);
      }
    });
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
      _path.startsWith('/share/');

  String get _mobileTitle {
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
    final castConnected = ref.watch(
      castProvider.select((s) => s.isConnected),
    );
    final availableUpdate = kIsWeb
        ? null
        : ref.watch(updateBannerProvider.select((s) => s.availableRelease));

    final useAmbience = _path == '/' || _path == '/home' || _isDetailRoute;
    final mobileTopPad =
        !layout.isDesktopShell && useAmbience
            ? MediaQuery.paddingOf(context).top + kToolbarHeight
            : 0.0;
    final contentWithBanner = Padding(
      padding: EdgeInsets.only(top: mobileTopPad),
      child: Column(
        children: [
          if (srvInfo.activeServer != null && !srvInfo.reachable)
            _OfflineBanner(
              onTapDownloads: () => _selectDest(NavDest.downloads.index),
            ),
          if (availableUpdate != null)
            _UpdateBanner(
              version: availableUpdate.version,
              onDownload: () => unawaited(() async {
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
                castConnected: castConnected,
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
              const MiniPlayerBar(),
            ],
          ),
        ),
      );
    } else {
      final mobileBody = useAmbience
          ? AmbienceBackdrop(
              style: shellSettings.ambienceStyle,
              palette: palette,
              isDesktop: false,
              child: contentWithBanner,
            )
          : contentWithBanner;

      shellScaffold = Scaffold(
        backgroundColor: c.bg,
        extendBodyBehindAppBar: useAmbience,
        appBar: AppBar(
          backgroundColor: useAmbience ? Colors.transparent : c.bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: _isDetailRoute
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
              )
            else if (!_isDetailRoute && !serverLocked)
              IconButton(
                tooltip: 'Switch server',
                onPressed: () => context.push('/auth'),
                icon: ServerBrandIcon(
                  isOnzoku: srvInfo.activeServer?.isOnzoku == true,
                  size: 19,
                ),
              ),
            IconButton(
              tooltip: 'Settings',
              onPressed: () => context.push('/settings'),
              icon: const Icon(LucideIcons.settings, size: 20),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(child: mobileBody),
            const MiniPlayerCard(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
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
    }

    return TickerMode(
      enabled: isMiniSurface,
      child: shellScaffold,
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

class _DesktopTopBarState extends State<_DesktopTopBar> {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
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
        defaultTargetPlatform == TargetPlatform.macOS ? '⌘K' : 'Ctrl+K';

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
              const SizedBox(width: 4),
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
                  final statusColor = srv == null
                      ? c.faint
                      : (!widget.reachable
                            ? c.err
                            : (scanInfo.scanning ? c.warn : c.ok));
                  return Material(
                    color: c.elevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                      side: BorderSide(color: c.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: srv == null
                          ? () => context.go('/onboarding')
                          : (widget.serverLocked
                                ? null
                                : () => context.push('/auth')),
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
                                    : (scanInfo.scanning
                                          ? 'Scanning (${scanInfo.scanCount})'
                                          : srv.name),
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

class _CommandCenterDialog extends ConsumerStatefulWidget {
  const _CommandCenterDialog({required this.onClose});

  final VoidCallback onClose;

  @override
  ConsumerState<_CommandCenterDialog> createState() =>
      _CommandCenterDialogState();
}

class _CommandCenterDialogState extends ConsumerState<_CommandCenterDialog> {
  final TextEditingController _ctrl = TextEditingController();
  late final FocusNode _searchFocusNode;
  final List<GlobalKey> _itemKeys = <GlobalKey>[];
  Timer? _debounce;
  int _requestSeq = 0;
  bool _loading = false;
  String? _error;
  SearchResult? _results;
  int _highlightedIndex = 0;

  List<VoidCallback> _activeActions = const [];
  String _activeQuery = '';
  GoRouter? _activeRouter;

  @override
  void initState() {
    super.initState();
    _searchFocusNode = FocusNode(onKeyEvent: _onKeyEvent);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocusNode.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  GlobalKey _itemKey(int index) {
    while (_itemKeys.length <= index) {
      _itemKeys.add(GlobalKey());
    }
    return _itemKeys[index];
  }

  void _scrollToHighlighted({required bool movingDown}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_highlightedIndex < 0 || _highlightedIndex >= _itemKeys.length) {
        return;
      }
      final ctx = _itemKeys[_highlightedIndex].currentContext;
      if (ctx != null) {
        unawaited(
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOutCubic,
            alignmentPolicy: movingDown
                ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
                : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          ),
        );
      }
    });
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (event is KeyDownEvent &&
        (HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed) &&
        key == LogicalKeyboardKey.keyK) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      if (_activeActions.isNotEmpty) {
        final next = (_highlightedIndex + 1) % _activeActions.length;
        setState(() => _highlightedIndex = next);
        _scrollToHighlighted(movingDown: next != 0);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      if (_activeActions.isNotEmpty) {
        final next =
            (_highlightedIndex - 1 + _activeActions.length) %
            _activeActions.length;
        setState(() => _highlightedIndex = next);
        _scrollToHighlighted(movingDown: next == _activeActions.length - 1);
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_activeActions.isNotEmpty) {
        final idx = _highlightedIndex.clamp(0, _activeActions.length - 1);
        _activeActions[idx]();
        return KeyEventResult.handled;
      }
      if (_activeQuery.isNotEmpty && _activeRouter != null) {
        _runAndClose(
          () => _activeRouter!.go(
            '/search?q=${Uri.encodeQueryComponent(_activeQuery)}',
          ),
        );
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final q = value.trim();
    if (q.isEmpty) {
      ++_requestSeq;
      setState(() {
        _loading = false;
        _error = null;
        _results = null;
        _highlightedIndex = 0;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _highlightedIndex = 0;
    });
    final seq = ++_requestSeq;
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      final client = ref.read(subsonicClientProvider);
      if (client == null) {
        if (!mounted || seq != _requestSeq) return;
        setState(() {
          _loading = false;
          _error = 'Sign in to a server to search your library.';
        });
        return;
      }
      try {
        final res = await client.search3(
          q,
          artistCount: 5,
          albumCount: 5,
          songCount: 6,
        );
        if (!mounted || seq != _requestSeq) return;
        setState(() {
          _loading = false;
          _results = res;
          _highlightedIndex = 0;
        });
      } catch (e) {
        if (!mounted || seq != _requestSeq) return;
        setState(() {
          _loading = false;
          _error = 'Search failed: $e';
        });
      }
    });
  }

  void _runAndClose(VoidCallback action) {
    widget.onClose();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final query = _ctrl.text.trim();
    final router = ref.read(routerProvider);
    final rightPanelOpen = ref.watch(
      settingsProvider.select((s) => s.rightPanelOpen),
    );
    final rightPanelTab = ref.watch(desktopRightPanelTabProvider);

    final actions = <VoidCallback>[];
    final body = _buildBody(
      context: context,
      query: query,
      router: router,
      rightPanelOpen: rightPanelOpen,
      rightPanelTab: rightPanelTab,
      actionsOut: actions,
    );
    _activeActions = actions;
    _activeQuery = query;
    _activeRouter = router;

    return Focus(
      onKeyEvent: _onKeyEvent,
      child: Align(
        alignment: const Alignment(0, -0.35),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Material(
            color: c.elevated,
            elevation: 24,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusXl),
              side: BorderSide(color: c.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600, maxHeight: 540),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                    child: Row(
                      children: [
                        Icon(LucideIcons.search, size: 18, color: c.accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _ctrl,
                            focusNode: _searchFocusNode,
                            autofocus: true,
                            onChanged: _onQueryChanged,
                            onSubmitted: (v) {
                              if (_activeActions.isNotEmpty) {
                                final idx = _highlightedIndex.clamp(
                                  0,
                                  _activeActions.length - 1,
                                );
                                _activeActions[idx]();
                                return;
                              }
                              final q = v.trim();
                              if (q.isEmpty) return;
                              _runAndClose(
                                () => router.go(
                                  '/search?q=${Uri.encodeQueryComponent(q)}',
                                ),
                              );
                            },
                            style: TextStyle(fontSize: 15, color: c.text),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText:
                                  'Search tracks, albums, artists or jump to actions...',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: c.faint,
                              ),
                            ),
                          ),
                        ),
                        if (query.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              _ctrl.clear();
                              _onQueryChanged('');
                            },
                            icon: Icon(LucideIcons.x, size: 15, color: c.dim),
                          ),
                        Tooltip(
                          message: 'Close (Esc)',
                          child: Material(
                            color: c.card,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                              side: BorderSide(color: c.line),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: widget.onClose,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                child: Text(
                                  'ESC',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: c.dim,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(color: c.line, height: 1),
                  Flexible(child: body),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required String query,
    required GoRouter router,
    required bool rightPanelOpen,
    required DesktopRightPanelTab rightPanelTab,
    required List<VoidCallback> actionsOut,
  }) {
    final c = context.colors;

    if (query.isEmpty) {
      final quickActions = <({
        IconData icon,
        String title,
        String subtitle,
        VoidCallback onTap,
      })>[
        (
          icon: LucideIcons.house,
          title: 'Go Home',
          subtitle: 'Jump to your home feed',
          onTap: () => _runAndClose(() => router.go('/')),
        ),
        (
          icon: LucideIcons.listMusic,
          title: 'Open Queue',
          subtitle: 'Show the docked play queue panel',
          onTap: () => _runAndClose(() {
            ref
                .read(desktopRightPanelTabProvider.notifier)
                .select(DesktopRightPanelTab.queue);
            unawaited(
              ref.read(settingsProvider.notifier).setRightPanelOpen(true),
            );
          }),
        ),
        (
          icon: LucideIcons.micVocal,
          title: 'Toggle Lyrics',
          subtitle:
              rightPanelOpen && rightPanelTab == DesktopRightPanelTab.lyrics
                  ? 'Hide the docked lyrics panel'
                  : 'Open live lyrics in the right panel',
          onTap: () => _runAndClose(() {
            if (rightPanelOpen &&
                rightPanelTab == DesktopRightPanelTab.lyrics) {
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
          }),
        ),
        (
          icon: LucideIcons.settings,
          title: 'Settings',
          subtitle: 'Appearance, playback, and desktop preferences',
          onTap: () => _runAndClose(() => unawaited(router.push('/settings'))),
        ),
        (
          icon: LucideIcons.search,
          title: 'Full Search Page',
          subtitle: 'Browse complete search results',
          onTap: () => _runAndClose(() => router.go('/search')),
        ),
      ];
      for (final a in quickActions) {
        actionsOut.add(a.onTap);
      }
      final activeIdx = _highlightedIndex.clamp(0, quickActions.length - 1);

      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          const _CommandSectionLabel('QUICK ACTIONS'),
          for (var i = 0; i < quickActions.length; i++)
            _CommandActionTile(
              key: _itemKey(i),
              icon: quickActions[i].icon,
              title: quickActions[i].title,
              subtitle: quickActions[i].subtitle,
              highlighted: i == activeIdx,
              onTap: quickActions[i].onTap,
            ),
        ],
      );
    }

    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(28),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          _error!,
          style: TextStyle(color: c.err, fontSize: 13),
        ),
      );
    }

    final res = _results;
    if (res == null || res.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Text(
          'No matches for "$query"',
          style: TextStyle(color: c.dim, fontSize: 13),
        ),
      );
    }

    final totalCount =
        res.songs.length + res.albums.length + res.artists.length + 1;
    final activeIdx = _highlightedIndex.clamp(0, totalCount - 1);
    final children = <Widget>[];
    var itemIndex = 0;

    if (res.songs.isNotEmpty) {
      children.add(const _CommandSectionLabel('TRACKS'));
      for (final track in res.songs) {
        final idx = itemIndex++;
        void onTap() => _runAndClose(
          () => unawaited(
            ref.read(playbackControllerProvider).playTrack(track),
          ),
        );
        actionsOut.add(onTap);
        children.add(
          ListTile(
            key: _itemKey(idx),
            dense: true,
            selected: idx == activeIdx,
            selectedTileColor: c.accentDim,
            leading: CoverArtView(
              coverIdOrUrl: trackCoverId(track),
              size: 36,
              radius: 6,
            ),
            title: Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: c.text,
              ),
            ),
            subtitle: Text(
              track.formattedArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.dim),
            ),
            trailing: Icon(LucideIcons.play, size: 14, color: c.accent),
            onTap: onTap,
          ),
        );
      }
    }

    if (res.albums.isNotEmpty) {
      children.add(const _CommandSectionLabel('ALBUMS'));
      for (final album in res.albums) {
        final idx = itemIndex++;
        void onTap() => _runAndClose(
          () => unawaited(router.push('/album/${album.id}')),
        );
        actionsOut.add(onTap);
        children.add(
          ListTile(
            key: _itemKey(idx),
            dense: true,
            selected: idx == activeIdx,
            selectedTileColor: c.accentDim,
            leading: CoverArtView(
              coverIdOrUrl: album.coverArt,
              size: 36,
              radius: 6,
            ),
            title: Text(
              album.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: c.text,
              ),
            ),
            subtitle: Text(
              album.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.dim),
            ),
            onTap: onTap,
          ),
        );
      }
    }

    if (res.artists.isNotEmpty) {
      children.add(const _CommandSectionLabel('ARTISTS'));
      for (final artist in res.artists) {
        final idx = itemIndex++;
        void onTap() => _runAndClose(
          () => unawaited(router.push('/artist/${artist.id}')),
        );
        actionsOut.add(onTap);
        children.add(
          ListTile(
            key: _itemKey(idx),
            dense: true,
            selected: idx == activeIdx,
            selectedTileColor: c.accentDim,
            leading: CoverArtView(
              coverIdOrUrl: artist.preferredCoverId,
              size: 36,
              radius: 18,
            ),
            title: Text(
              artist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: c.text,
              ),
            ),
            subtitle: Text(
              artist.albumCount > 0
                  ? '${artist.albumCount} ${artist.albumCount == 1 ? 'album' : 'albums'}'
                  : 'Artist',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.dim),
            ),
            onTap: onTap,
          ),
        );
      }
    }

    children.add(Divider(color: c.line, height: 12));
    final viewAllIdx = itemIndex++;
    void onViewAll() => _runAndClose(
      () => router.go('/search?q=${Uri.encodeQueryComponent(query)}'),
    );
    actionsOut.add(onViewAll);
    children.add(
      ListTile(
        key: _itemKey(viewAllIdx),
        dense: true,
        selected: viewAllIdx == activeIdx,
        selectedTileColor: c.accentDim,
        leading: Icon(LucideIcons.search, size: 16, color: c.accent),
        title: Text(
          'View all results for "$query"',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: c.accent,
          ),
        ),
        onTap: onViewAll,
      ),
    );

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: children,
    );
  }
}

class _CommandSectionLabel extends StatelessWidget {
  const _CommandSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}

class _CommandActionTile extends StatelessWidget {
  const _CommandActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListTile(
      dense: true,
      selected: highlighted,
      selectedTileColor: c.accentDim,
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: highlighted ? c.accentLine : c.line),
        ),
        child: Icon(icon, size: 15, color: c.accent),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: c.text,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11.5, color: c.dim),
      ),
      onTap: onTap,
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.onTapDownloads});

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
              'Server unreachable — offline mode',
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
    required this.onDownload,
    required this.onDismiss,
  });

  final String version;
  final VoidCallback onDownload;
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
            child: const Text('Download'),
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
