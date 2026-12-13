import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/api/subsonic_models.dart';
import '../core/theme/ambience.dart';
import '../core/theme/haptics.dart';
import '../core/theme/tokens.dart';
import '../core/theme/widgets.dart';
import '../features/player/player_widgets.dart';
import '../features/playlists/playlist_dialogs.dart';
import 'providers.dart';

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
    if (loc.startsWith('/search')) return NavDest.search;
    if (loc.startsWith('/library')) return NavDest.library;
    if (loc.startsWith('/downloads')) return NavDest.downloads;
    return NavDest.home;
  }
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

  bool get _isDetailRoute =>
      widget.location.startsWith('/album/') ||
      widget.location.startsWith('/artist/') ||
      widget.location.startsWith('/playlist/') ||
      widget.location.startsWith('/share/');

  String get _mobileTitle {
    if (widget.location.startsWith('/album/')) return 'Album';
    if (widget.location.startsWith('/artist/')) return 'Artist';
    if (widget.location.startsWith('/playlist/')) return 'Playlist';
    if (widget.location.startsWith('/share/')) return 'Share';
    return NavDest.fromLocation(widget.location).label;
  }

  void _selectDest(int index) {
    AppHaptics.selection();
    final path = NavDest.values[index].path;
    context.go(path);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final layout = AppLayoutClass.fromWidth(width);
    final dest = _isDetailRoute
        ? NavDest.library
        : NavDest.fromLocation(widget.location);
    final c = context.colors;
    final srvState = ref.watch(serversProvider);
    final ambienceStyle = ref.watch(
      settingsProvider.select((s) => s.ambienceStyle),
    );
    final palette = ref.watch(ambiencePaletteProvider);
    final homePlaylists =
        ref.watch(homeFeedProvider).asData?.value.playlists ?? const <Playlist>[];

    final useAmbience = widget.location == '/' || _isDetailRoute;
    final mobileTopPad =
        !layout.isDesktopShell && useAmbience
            ? MediaQuery.paddingOf(context).top + kToolbarHeight
            : 0.0;
    final contentWithBanner = Padding(
      padding: EdgeInsets.only(top: mobileTopPad),
      child: Column(
        children: [
          if (srvState.activeServer != null && !srvState.reachable)
            _OfflineBanner(
              onTapDownloads: () => _selectDest(NavDest.downloads.index),
            ),
          Expanded(child: RepaintBoundary(child: widget.child)),
        ],
      ),
    );

    final body = useAmbience
        ? AmbienceBackdrop(
            style: ambienceStyle,
            palette: palette,
            isDesktop: layout.isDesktopShell,
            child: contentWithBanner,
          )
        : contentWithBanner;

    final isMiniSurface = ref.watch(
      playerSurfaceProvider.select((s) => s == PlayerSurfaceMode.mini),
    );
    final serverLocked = ref.watch(webSettingsProvider.select((w) => w.serverLock));
    final hasAccount = srvState.activeServer != null;
    late final Widget shellScaffold;
    if (layout.isDesktopShell) {
      shellScaffold = Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    RepaintBoundary(
                      child: _DesktopSidebar(
                        collapsed: _sidebarCollapsed,
                        current: dest,
                        playlists: homePlaylists.take(6).toList(),
                        serversState: srvState,
                        serverLocked: serverLocked,
                        onSelectDest: _selectDest,
                        onToggleCollapse: () => setState(
                          () => _sidebarCollapsed = !_sidebarCollapsed,
                        ),
                        onCreatePlaylist: () => hasAccount
                            ? showCreatePlaylistDialog(context, ref)
                            : context.go('/onboarding'),
                      ),
                    ),
                    Expanded(child: RepaintBoundary(child: body)),
                  ],
                ),
              ),
              const MiniPlayerBar(),
            ],
          ),
        ),
      );
    } else {
      shellScaffold = Scaffold(
        backgroundColor: c.bg,
        extendBodyBehindAppBar: useAmbience,
        appBar: AppBar(
          backgroundColor: useAmbience ? Colors.transparent : c.bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: _isDetailRoute && GoRouter.of(context).canPop()
              ? IconButton(
                  onPressed: () => context.pop(),
                  icon: const Icon(LucideIcons.chevronLeft, size: 22),
                )
              : null,
          title: Text(_mobileTitle),
          actions: [
            if (srvState.scanStatus?.scanning == true)
              Padding(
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
                  isOnzoku: srvState.activeServer?.isOnzoku == true,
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
            Expanded(child: body),
            const MiniPlayerCard(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          height: 58,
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

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.collapsed,
    required this.current,
    required this.playlists,
    required this.serversState,
    this.serverLocked = false,
    required this.onSelectDest,
    required this.onToggleCollapse,
    required this.onCreatePlaylist,
  });

  final bool collapsed;
  final NavDest current;
  final List<Playlist> playlists;
  final ServersState serversState;
  final bool serverLocked;
  final ValueChanged<int> onSelectDest;
  final VoidCallback onToggleCollapse;
  final VoidCallback onCreatePlaylist;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = serversState.activeServer;
    final width = collapsed ? 68.0 : 224.0;
    final scanning = serversState.scanStatus?.scanning == true;
    final statusColor = !serversState.reachable
        ? c.err
        : (scanning ? c.warn : c.ok);

    return AnimatedContainer(
      duration: AppTokens.uiMotion,
      curve: Curves.easeOutCubic,
      width: width,
      decoration: BoxDecoration(
        color: c.shellSurface,
        border: Border(right: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                if (!collapsed) ...[
                  const KikiteLogo(size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Kikite',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: c.text,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
                IconButton(
                  tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(
                    backgroundColor: c.elevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: c.line),
                    ),
                  ),
                  onPressed: onToggleCollapse,
                  icon: Icon(
                    collapsed
                        ? LucideIcons.panelLeftOpen
                        : LucideIcons.panelLeftClose,
                    size: 15,
                    color: c.dim,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final d in NavDest.values) ...[
            _SidebarNavItem(
              icon: d.icon,
              label: d.label,
              selected: current == d,
              collapsed: collapsed,
              onTap: () => onSelectDest(d.index),
            ),
            const SizedBox(height: 3),
          ],
          if (!collapsed) ...[
            const SizedBox(height: 16),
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
                    constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                    onPressed: onCreatePlaylist,
                    icon: Icon(LucideIcons.plus, size: 15, color: c.accent),
                  ),
                  const SizedBox(width: 2),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => context.go(
                      srv != null ? '/library?tab=playlists' : '/onboarding',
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
            Expanded(
              child: playlists.isEmpty
                  ? Padding(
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
                  : ListView(
                      children: [
                        for (final pl in playlists)
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => context.push('/playlist/${pl.id}'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    LucideIcons.listMusic,
                                    size: 14,
                                    color: c.faint,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      pl.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.dim,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ] else
            const Spacer(),
          if (srv == null) ...[
            Divider(color: c.line, height: 18),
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
                    horizontal: collapsed ? 0 : 10,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisAlignment: collapsed
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
                    children: [
                      Icon(LucideIcons.logIn, size: 16, color: c.accent),
                      if (!collapsed) ...[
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
                                style: TextStyle(fontSize: 10.5, color: c.dim),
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
          ] else if (!serverLocked) ...[
            Divider(color: c.line, height: 18),
            Material(
              color: c.elevated,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: c.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push('/auth'),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: collapsed ? 0 : 10,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: collapsed
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.start,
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
                      if (!collapsed) ...[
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
                                scanning
                                    ? 'Scanning (${serversState.scanStatus?.count ?? 0})'
                                    : (srv.serverType.isNotEmpty
                                          ? '${srv.serverType} ${srv.serverVersion}'
                                              .trim()
                                          : Uri.tryParse(srv.baseUrl)?.host ??
                                              'Connected'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 10.5, color: c.dim),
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
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
          _SidebarNavItem(
            icon: LucideIcons.settings,
            label: 'Settings',
            selected: false,
            collapsed: collapsed,
            onTap: () => context.push('/settings'),
          ),
        ],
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
          color: selected ? c.accentLine.withValues(alpha: 0.45) : Colors.transparent,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 0 : 10,
            vertical: 9,
          ),
          child: Row(
            mainAxisAlignment: collapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              if (!collapsed)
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
              if (!collapsed) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? c.text : c.dim,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

