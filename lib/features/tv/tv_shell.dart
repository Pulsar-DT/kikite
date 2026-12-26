import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../player/player_widgets.dart';
import 'tv_focus_widgets.dart';
import 'tv_now_playing_screen.dart';
import 'tv_pair_screen.dart';

enum TvTab {
  home('Home', LucideIcons.house),
  library('Library', LucideIcons.library),
  search('Search', LucideIcons.search),
  nowPlaying('Now Playing', LucideIcons.disc3),
  pairTv('Pair TV', LucideIcons.qrCode),
  settings('Settings', LucideIcons.settings);

  const TvTab(this.label, this.icon);
  final String label;
  final IconData icon;

  String localizedLabel(BuildContext context) => switch (this) {
    TvTab.home => context.l10n.navHome,
    TvTab.library => context.l10n.tvLibrary,
    TvTab.search => context.l10n.tvSearch,
    TvTab.nowPlaying => context.l10n.tvNowPlaying,
    TvTab.pairTv => context.l10n.miscPairTv,
    TvTab.settings => context.l10n.tvSettings,
  };
}

enum _TvLibraryFilter {
  albums('Albums', LucideIcons.disc3),
  artists('Artists', LucideIcons.micVocal),
  playlists('Playlists', LucideIcons.listMusic),
  favorites('Favorites', LucideIcons.heart);

  const _TvLibraryFilter(this.label, this.icon);
  final String label;
  final IconData icon;

  String localizedLabel(BuildContext context) => switch (this) {
    _TvLibraryFilter.albums => context.l10n.libraryAlbums,
    _TvLibraryFilter.artists => context.l10n.libraryArtists,
    _TvLibraryFilter.playlists => context.l10n.libraryPlaylists,
    _TvLibraryFilter.favorites => context.l10n.libraryStarred,
  };
}

sealed class _TvDrillTarget {
  const _TvDrillTarget();
}

final class _TvAlbumTarget extends _TvDrillTarget {
  const _TvAlbumTarget(this.album);
  final Album album;
}

final class _TvArtistTarget extends _TvDrillTarget {
  const _TvArtistTarget(this.artist);
  final Artist artist;
}

final class _TvPlaylistTarget extends _TvDrillTarget {
  const _TvPlaylistTarget(this.playlist);
  final Playlist playlist;
}

/// Complete 10-foot Leanback TV shell with collapsible D-pad rail,
/// horizontal shelves, library drill-down, search, QR pairing, Now Playing
/// screensaver, and always-ready Listen-Along target advertising.
class TvShell extends ConsumerStatefulWidget {
  const TvShell({
    super.key,
    this.initialTab = TvTab.home,
    this.onExitTvMode,
    this.onOpenManualLogin,
    this.initialScreensaverSeconds = 20,
    this.onScreensaverSecondsChanged,
    this.initialOledBurnInShift = true,
    this.onOledBurnInShiftChanged,
    this.initialAlwaysReadyTarget = true,
    this.onAlwaysReadyTargetChanged,
    this.startPair,
    this.pollPair,
  });

  final TvTab initialTab;
  final VoidCallback? onExitTvMode;
  final VoidCallback? onOpenManualLogin;
  final int initialScreensaverSeconds;
  final ValueChanged<int>? onScreensaverSecondsChanged;
  final bool initialOledBurnInShift;
  final ValueChanged<bool>? onOledBurnInShiftChanged;
  final bool initialAlwaysReadyTarget;
  final ValueChanged<bool>? onAlwaysReadyTargetChanged;
  final Future<Map<String, dynamic>> Function(
    String baseUrl,
    String deviceName,
  )?
  startPair;
  final Future<Map<String, dynamic>> Function(
    String baseUrl,
    String pollToken,
  )?
  pollPair;

  @override
  ConsumerState<TvShell> createState() => _TvShellState();
}

class _TvShellState extends ConsumerState<TvShell> {
  late TvTab _activeTab;
  TvTab _previousNonNowPlayingTab = TvTab.home;
  bool _railFocused = false;
  final List<_TvDrillTarget> _drillStack = [];

  late int _screensaverSeconds;
  late bool _oledBurnInShift;
  late bool _alwaysReadyTarget;
  bool _targetSessionAdvertiseInFlight = false;
  final GlobalKey<TvNowPlayingScreenState> _nowPlayingKey =
      GlobalKey<TvNowPlayingScreenState>();
  final FocusNode _railActiveFocus = FocusNode(
    debugLabel: 'tv-nav-rail-active',
  );

  @override
  void dispose() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    _railActiveFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    _activeTab = widget.initialTab;
    if (_activeTab != TvTab.nowPlaying) {
      _previousNonNowPlayingTab = _activeTab;
    }
    _screensaverSeconds = widget.initialScreensaverSeconds;
    _oledBurnInShift = widget.initialOledBurnInShift;
    _alwaysReadyTarget = widget.initialAlwaysReadyTarget;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_maybeAdvertiseTargetSession());
      }
    });
  }

  Future<void> _maybeAdvertiseTargetSession() async {
    if (!_alwaysReadyTarget || _targetSessionAdvertiseInFlight) return;
    final srv = ref.read(activeServerProvider);
    if (srv == null || !srv.supportsSharedSessions) return;
    final sessionCtrl = ref.read(sharedSessionControllerProvider);
    if (!sessionCtrl.state.supported || sessionCtrl.state.isInSession) return;

    _targetSessionAdvertiseInFlight = true;
    try {
      final pb = ref.read(playbackProvider);
      await sessionCtrl.ensureAutoSessionStarted(
        queue: [for (final item in pb.queue.items) item.track],
        currentIndex: pb.queue.currentIndex,
        playing: pb.playing,
        position: pb.position,
        shuffle: pb.queue.shuffled,
        repeatMode: pb.queue.repeatMode.id,
        volume: pb.volume,
      );
    } finally {
      _targetSessionAdvertiseInFlight = false;
    }
  }

  void _selectTab(TvTab tab) {
    setState(() {
      if (tab != TvTab.nowPlaying) {
        _previousNonNowPlayingTab = tab;
      }
      _activeTab = tab;
      _drillStack.clear();
    });
  }

  void _pushDrill(_TvDrillTarget target) {
    setState(() => _drillStack.add(target));
  }

  bool _popDrill() {
    if (_drillStack.isNotEmpty) {
      setState(() => _drillStack.removeLast());
      return true;
    }
    return false;
  }

  void _openNowPlaying() {
    if (_activeTab != TvTab.nowPlaying) {
      _previousNonNowPlayingTab = _activeTab;
      setState(() => _activeTab = TvTab.nowPlaying);
    }
  }

  void _exitNowPlaying() {
    setState(() => _activeTab = _previousNonNowPlayingTab);
  }

  void _handleExitTvMode() {
    if (widget.onExitTvMode != null) {
      widget.onExitTvMode!();
    } else {
      unawaited(Navigator.maybePop(context));
    }
  }

  bool _handleBackAction() {
    if (_activeTab == TvTab.nowPlaying) {
      final npState = _nowPlayingKey.currentState;
      if (npState != null) {
        npState.handleBack();
      } else {
        _exitNowPlaying();
      }
      return true;
    }
    if (_popDrill()) {
      return true;
    }
    if (_activeTab != TvTab.home) {
      _selectTab(TvTab.home);
      return true;
    }
    if (!_railFocused && _railActiveFocus.canRequestFocus) {
      _railActiveFocus.requestFocus();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final pb = ref.watch(playbackProvider);

    ref.listen<ServerConfig?>(activeServerProvider, (prev, next) {
      if (prev?.id != next?.id && next != null) {
        unawaited(_maybeAdvertiseTargetSession());
      }
    });
    ref.listen<bool>(sharedSessionProvider.select((s) => s.supported), (
      prev,
      next,
    ) {
      if (next && prev != true) {
        unawaited(_maybeAdvertiseTargetSession());
      }
    });

    final canHandleBackInternally =
        _activeTab == TvTab.nowPlaying ||
        _drillStack.isNotEmpty ||
        _activeTab != TvTab.home ||
        !_railFocused;

    final hasRouterDispatcher =
        Router.maybeOf(context)?.backButtonDispatcher != null;

    Widget content = TvMediaKeyShortcuts(
      child: PopScope(
        canPop: !canHandleBackInternally,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          _handleBackAction();
        },
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (event.logicalKey == LogicalKeyboardKey.escape ||
                (defaultTargetPlatform != TargetPlatform.android &&
                    event.logicalKey == LogicalKeyboardKey.goBack)) {
              if (_activeTab == TvTab.nowPlaying) {
                return KeyEventResult.ignored; // Handled by TvNowPlayingScreen.
              }
              if (_handleBackAction()) {
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          },
          child: Scaffold(
            backgroundColor: c.bg,
            body: _activeTab == TvTab.nowPlaying
                ? TvNowPlayingScreen(
                    key: _nowPlayingKey,
                    screensaverSeconds: _screensaverSeconds,
                    oledBurnInShift: _oledBurnInShift,
                    handlePopScope: false,
                    onBack: _exitNowPlaying,
                  )
                : SafeArea(
                    child: FocusTraversalGroup(
                      policy: OrderedTraversalPolicy(),
                      child: Row(
                        children: [
                          _TvNavRail(
                            activeItemFocusNode: _railActiveFocus,
                            activeTab: _activeTab,
                            expanded: _railFocused,
                            currentTrack: pb.currentTrack,
                            isPlaying: pb.playing,
                            serverName: srv?.name,
                            onFocusChanged: (focused) {
                              if (_railFocused != focused) {
                                setState(() => _railFocused = focused);
                              }
                            },
                            onSelectTab: _selectTab,
                          ),
                          VerticalDivider(width: 1, color: c.line),
                          Expanded(
                            child: _drillStack.isNotEmpty
                                ? _buildDrillView(_drillStack.last)
                                : _buildTabContent(srv),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );

    if (hasRouterDispatcher) {
      content = BackButtonListener(
        onBackButtonPressed: () async => _handleBackAction(),
        child: content,
      );
    }

    return content;
  }

  Widget _buildDrillView(_TvDrillTarget target) {
    return switch (target) {
      _TvAlbumTarget(:final album) => _TvAlbumDetailView(
        key: ValueKey('tv-album-${album.id}'),
        album: album,
        onBack: _popDrill,
        onOpenNowPlaying: _openNowPlaying,
        onOpenArtist: (artist) => _pushDrill(_TvArtistTarget(artist)),
      ),
      _TvArtistTarget(:final artist) => _TvArtistDetailView(
        key: ValueKey('tv-artist-${artist.id}'),
        artist: artist,
        onBack: _popDrill,
        onOpenAlbum: (album) => _pushDrill(_TvAlbumTarget(album)),
        onOpenNowPlaying: _openNowPlaying,
      ),
      _TvPlaylistTarget(:final playlist) => _TvPlaylistDetailView(
        key: ValueKey('tv-playlist-${playlist.id}'),
        playlist: playlist,
        onBack: _popDrill,
        onOpenNowPlaying: _openNowPlaying,
      ),
    };
  }

  Widget _buildTabContent(ServerConfig? srv) {
    return switch (_activeTab) {
      TvTab.home => _TvHomeTab(
        hasServer: srv != null,
        onOpenPairTv: () => _selectTab(TvTab.pairTv),
        onOpenAlbum: (album) => _pushDrill(_TvAlbumTarget(album)),
        onOpenPlaylist: (playlist) => _pushDrill(_TvPlaylistTarget(playlist)),
      ),
      TvTab.library => _TvLibraryTab(
        hasServer: srv != null,
        onOpenPairTv: () => _selectTab(TvTab.pairTv),
        onOpenAlbum: (album) => _pushDrill(_TvAlbumTarget(album)),
        onOpenArtist: (artist) => _pushDrill(_TvArtistTarget(artist)),
        onOpenPlaylist: (playlist) => _pushDrill(_TvPlaylistTarget(playlist)),
        onOpenNowPlaying: _openNowPlaying,
      ),
      TvTab.search => _TvSearchTab(
        hasServer: srv != null,
        onOpenPairTv: () => _selectTab(TvTab.pairTv),
        onOpenAlbum: (album) => _pushDrill(_TvAlbumTarget(album)),
        onOpenArtist: (artist) => _pushDrill(_TvArtistTarget(artist)),
        onOpenNowPlaying: _openNowPlaying,
      ),
      TvTab.pairTv => TvPairScreen(
        startPair: widget.startPair,
        pollPair: widget.pollPair,
        onManualLogin: widget.onOpenManualLogin,
        onCancel: () => _selectTab(TvTab.home),
        onPaired: () {
          ref.invalidate(homeFeedProvider);
          ref.invalidate(libraryOverviewProvider);
          _selectTab(TvTab.home);
          unawaited(_maybeAdvertiseTargetSession());
        },
      ),
      TvTab.settings => _TvSettingsTab(
        screensaverSeconds: _screensaverSeconds,
        oledBurnInShift: _oledBurnInShift,
        alwaysReadyTarget: _alwaysReadyTarget,
        onExitTvMode: _handleExitTvMode,
        onOpenPairTv: () => _selectTab(TvTab.pairTv),
        onScreensaverChanged: (sec) {
          setState(() => _screensaverSeconds = sec);
          widget.onScreensaverSecondsChanged?.call(sec);
        },
        onOledBurnInShiftChanged: (enabled) {
          setState(() => _oledBurnInShift = enabled);
          widget.onOledBurnInShiftChanged?.call(enabled);
        },
        onAlwaysReadyTargetChanged: (enabled) {
          setState(() => _alwaysReadyTarget = enabled);
          widget.onAlwaysReadyTargetChanged?.call(enabled);
          if (enabled) {
            unawaited(_maybeAdvertiseTargetSession());
          }
        },
      ),
      TvTab.nowPlaying => const SizedBox.shrink(),
    };
  }
}

class _TvNavRail extends StatelessWidget {
  const _TvNavRail({
    required this.activeItemFocusNode,
    required this.activeTab,
    required this.expanded,
    required this.currentTrack,
    required this.isPlaying,
    required this.serverName,
    required this.onFocusChanged,
    required this.onSelectTab,
  });

  final FocusNode activeItemFocusNode;
  final TvTab activeTab;
  final bool expanded;
  final Track? currentTrack;
  final bool isPlaying;
  final String? serverName;
  final ValueChanged<bool> onFocusChanged;
  final ValueChanged<TvTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: onFocusChanged,
      child: AnimatedContainer(
        duration: AppTokens.uiMotion,
        curve: Curves.easeOutCubic,
        width: expanded ? 228 : 82,
        color: c.shellSurface,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceMd,
          vertical: AppTokens.spaceLg,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final showExpanded = expanded && constraints.maxWidth >= 140;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Brand header
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: AppTokens.spaceSm,
                  ),
                  child: Row(
                    mainAxisAlignment: showExpanded
                        ? MainAxisAlignment.start
                        : MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c.accentDim,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.accentLine),
                        ),
                        child: Icon(LucideIcons.tv, size: 18, color: c.accent),
                      ),
                      if (showExpanded) ...[
                        const SizedBox(width: AppTokens.spaceMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                context.l10n.miscKikiteTv,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: c.text,
                                ),
                              ),
                              if (serverName != null && serverName!.isNotEmpty)
                                Text(
                                  serverName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: c.dim),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.spaceLg),
                Expanded(
                  child: ListView(
                    clipBehavior: Clip.none,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    children: [
                      for (final tab in TvTab.values) ...[
                        TvFocusableButton(
                          focusNode: activeTab == tab ? activeItemFocusNode : null,
                          icon: tab.icon,
                          label: showExpanded ? tab.localizedLabel(context) : null,
                          tooltip: showExpanded ? null : tab.localizedLabel(context),
                          selected: activeTab == tab,
                          autofocus: tab == TvTab.home && activeTab == TvTab.home,
                          size: 50,
                          padding: showExpanded
                              ? const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                )
                              : null,
                          onPressed: () => onSelectTab(tab),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
                if (currentTrack != null) ...[
                  const SizedBox(height: AppTokens.spaceMd),
                  TvFocusableCard(
                    padding: EdgeInsets.all(showExpanded ? 10 : 8),
                    borderRadius: AppTokens.radiusLg,
                    selected: activeTab == TvTab.nowPlaying,
                    onTap: () => onSelectTab(TvTab.nowPlaying),
                    child: Row(
                      mainAxisAlignment: showExpanded
                          ? MainAxisAlignment.start
                          : MainAxisAlignment.center,
                      children: [
                        CoverArtView(
                          coverIdOrUrl: trackCoverId(currentTrack!),
                          size: 40,
                          radius: AppTokens.radiusSm,
                        ),
                        if (showExpanded) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  currentTrack!.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                  ),
                                ),
                                Text(
                                  isPlaying
                                      ? context.l10n.miscStatusPlaying
                                      : context.l10n.miscStatusPaused,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: c.accent),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TvNoServerPrompt extends StatelessWidget {
  const _TvNoServerPrompt({required this.onOpenPairTv});

  final VoidCallback onOpenPairTv;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.space2xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.tv, size: 64, color: c.accent),
            const SizedBox(height: AppTokens.spaceLg),
            Text(
              l10n.miscConnectOnzokuServer,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: c.text,
              ),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            Text(
              l10n.miscPairTvPromptSubtitle,
              style: TextStyle(fontSize: 16, color: c.dim),
            ),
            const SizedBox(height: AppTokens.spaceXl),
            TvFocusableButton(
              autofocus: true,
              isPrimary: true,
              icon: LucideIcons.qrCode,
              label: l10n.miscPairTvNow,
              onPressed: onOpenPairTv,
            ),
          ],
        ),
      ),
    );
  }
}

class _TvHomeTab extends ConsumerWidget {
  const _TvHomeTab({
    required this.hasServer,
    required this.onOpenPairTv,
    required this.onOpenAlbum,
    required this.onOpenPlaylist,
  });

  final bool hasServer;
  final VoidCallback onOpenPairTv;
  final ValueChanged<Album> onOpenAlbum;
  final ValueChanged<Playlist> onOpenPlaylist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasServer) {
      return _TvNoServerPrompt(onOpenPairTv: onOpenPairTv);
    }

    final c = context.colors;
    final l10n = context.l10n;
    final feedAsync = ref.watch(homeFeedProvider);

    return feedAsync.when(
      loading: () => Center(child: CircularProgressIndicator(color: c.accent)),
      error: (err, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.wifiOff, size: 48, color: c.err),
            const SizedBox(height: AppTokens.spaceMd),
            Text(
              l10n.miscCouldNotLoadHomeFeed(err.toString()),
              style: TextStyle(fontSize: 16, color: c.dim),
            ),
            const SizedBox(height: AppTokens.spaceLg),
            TvFocusableButton(
              autofocus: true,
              isPrimary: true,
              icon: LucideIcons.refreshCw,
              label: l10n.commonRetry,
              onPressed: () => unawaited(ref.read(homeFeedProvider.notifier).refresh()),
            ),
          ],
        ),
      ),
      data: (feed) {
        final albumsShelf = feed.frequent.isNotEmpty ? feed.frequent : feed.random;
        return ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space2xl,
            vertical: AppTokens.spaceXl,
          ),
          children: [
            Row(
              children: [
                Text(
                  l10n.navHome,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: c.text,
                  ),
                ),
                const Spacer(),
                TvFocusableButton(
                  icon: LucideIcons.refreshCw,
                  label: l10n.commonRefresh,
                  onPressed: () =>
                      unawaited(ref.read(homeFeedProvider.notifier).refresh()),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.spaceXl),
            if (feed.recent.isNotEmpty) ...[
              _TvHorizontalShelf<Album>(
                title: l10n.miscRecentlyPlayedTitle,
                items: feed.recent,
                itemBuilder: (album, idx) => _TvAlbumCard(
                  album: album,
                  autofocus: idx == 0,
                  onTap: () => onOpenAlbum(album),
                ),
              ),
              const SizedBox(height: AppTokens.space2xl),
            ],
            if (feed.newest.isNotEmpty) ...[
              _TvHorizontalShelf<Album>(
                title: l10n.miscRecentlyAddedTitle,
                items: feed.newest,
                itemBuilder: (album, _) => _TvAlbumCard(
                  album: album,
                  onTap: () => onOpenAlbum(album),
                ),
              ),
              const SizedBox(height: AppTokens.space2xl),
            ],
            if (albumsShelf.isNotEmpty) ...[
              _TvHorizontalShelf<Album>(
                title: context.l10n.libraryAlbums,
                items: albumsShelf,
                itemBuilder: (album, _) => _TvAlbumCard(
                  album: album,
                  onTap: () => onOpenAlbum(album),
                ),
              ),
              const SizedBox(height: AppTokens.space2xl),
            ],
            if (feed.playlists.isNotEmpty)
              _TvHorizontalShelf<Playlist>(
                title: context.l10n.libraryPlaylists,
                items: feed.playlists,
                itemBuilder: (playlist, _) => _TvPlaylistCard(
                  playlist: playlist,
                  onTap: () => onOpenPlaylist(playlist),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TvLibraryTab extends ConsumerStatefulWidget {
  const _TvLibraryTab({
    required this.hasServer,
    required this.onOpenPairTv,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    required this.onOpenPlaylist,
    required this.onOpenNowPlaying,
  });

  final bool hasServer;
  final VoidCallback onOpenPairTv;
  final ValueChanged<Album> onOpenAlbum;
  final ValueChanged<Artist> onOpenArtist;
  final ValueChanged<Playlist> onOpenPlaylist;
  final VoidCallback onOpenNowPlaying;

  @override
  ConsumerState<_TvLibraryTab> createState() => _TvLibraryTabState();
}

class _TvLibraryTabState extends ConsumerState<_TvLibraryTab> {
  _TvLibraryFilter _filter = _TvLibraryFilter.albums;

  @override
  Widget build(BuildContext context) {
    if (!widget.hasServer) {
      return _TvNoServerPrompt(onOpenPairTv: widget.onOpenPairTv);
    }

    final c = context.colors;
    final overviewAsync = ref.watch(libraryOverviewProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.space2xl,
            AppTokens.spaceXl,
            AppTokens.space2xl,
            AppTokens.spaceMd,
          ),
          child: Row(
            children: [
              Text(
                context.l10n.tvLibrary,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: c.text,
                ),
              ),
              const SizedBox(width: AppTokens.spaceXl),
              Expanded(
                child: Wrap(
                  spacing: AppTokens.spaceMd,
                  runSpacing: AppTokens.spaceSm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final f in _TvLibraryFilter.values)
                      TvFocusableButton(
                        icon: f.icon,
                        label: f.localizedLabel(context),
                        selected: _filter == f,
                        onPressed: () => setState(() => _filter = f),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              TvFocusableButton(
                icon: LucideIcons.refreshCw,
                tooltip: context.l10n.miscRefreshLibrary,
                onPressed: () => unawaited(
                  ref.read(libraryOverviewProvider.notifier).refresh(),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: overviewAsync.when(
            loading: () =>
                Center(child: CircularProgressIndicator(color: c.accent)),
            error: (err, _) => Center(
              child: Text(
                context.l10n.miscCouldNotLoadLibrary(err.toString()),
                style: TextStyle(fontSize: 16, color: c.dim),
              ),
            ),
            data: (data) => _buildGrid(data),
          ),
        ),
      ],
    );
  }

  Widget _buildGrid(LibraryOverviewData data) {
    final c = context.colors;
    final l10n = context.l10n;
    switch (_filter) {
      case _TvLibraryFilter.albums:
        if (data.albums.isEmpty) {
          return Center(
            child: Text(l10n.miscNoAlbumsFound, style: TextStyle(color: c.dim)),
          );
        }
        return _TvCardGrid<Album>(
          items: data.albums,
          itemBuilder: (album, _) => _TvAlbumCard(
            album: album,
            fillGrid: true,
            onTap: () => widget.onOpenAlbum(album),
          ),
        );
      case _TvLibraryFilter.artists:
        if (data.artists.isEmpty) {
          return Center(
            child: Text(
              l10n.miscNoArtistsFound,
              style: TextStyle(color: c.dim),
            ),
          );
        }
        return _TvCardGrid<Artist>(
          items: data.artists,
          itemBuilder: (artist, _) => _TvArtistCard(
            artist: artist,
            fillGrid: true,
            onTap: () => widget.onOpenArtist(artist),
          ),
        );
      case _TvLibraryFilter.playlists:
        if (data.playlists.isEmpty) {
          return Center(
            child: Text(
              l10n.miscNoPlaylistsFound,
              style: TextStyle(color: c.dim),
            ),
          );
        }
        return _TvCardGrid<Playlist>(
          items: data.playlists,
          itemBuilder: (playlist, _) => _TvPlaylistCard(
            playlist: playlist,
            fillGrid: true,
            onTap: () => widget.onOpenPlaylist(playlist),
          ),
        );
      case _TvLibraryFilter.favorites:
        final starred = data.starred;
        if (starred.isEmpty) {
          return Center(
            child: Text(
              l10n.miscNoFavoritesYet,
              style: TextStyle(fontSize: 18, color: c.dim),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.space2xl,
            vertical: AppTokens.spaceMd,
          ),
          children: [
            if (starred.albums.isNotEmpty) ...[
              _TvHorizontalShelf<Album>(
                title: l10n.miscFavoriteAlbums,
                items: starred.albums,
                itemBuilder: (album, _) => _TvAlbumCard(
                  album: album,
                  onTap: () => widget.onOpenAlbum(album),
                ),
              ),
              const SizedBox(height: AppTokens.spaceXl),
            ],
            if (starred.artists.isNotEmpty) ...[
              _TvHorizontalShelf<Artist>(
                title: l10n.miscFavoriteArtists,
                items: starred.artists,
                itemBuilder: (artist, _) => _TvArtistCard(
                  artist: artist,
                  onTap: () => widget.onOpenArtist(artist),
                ),
              ),
              const SizedBox(height: AppTokens.spaceXl),
            ],
            if (starred.songs.isNotEmpty) ...[
              Text(
                l10n.miscFavoriteSongs,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: c.text,
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              for (var i = 0; i < starred.songs.length; i++) ...[
                _TvTrackTile(
                  track: starred.songs[i],
                  index: i + 1,
                  onTap: () {
                    unawaited(
                      ref
                          .read(playbackControllerProvider)
                          .playTracks(starred.songs, startIndex: i),
                    );
                    widget.onOpenNowPlaying();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ],
          ],
        );
    }
  }
}

class _TvSearchTab extends ConsumerStatefulWidget {
  const _TvSearchTab({
    required this.hasServer,
    required this.onOpenPairTv,
    required this.onOpenAlbum,
    required this.onOpenArtist,
    required this.onOpenNowPlaying,
  });

  final bool hasServer;
  final VoidCallback onOpenPairTv;
  final ValueChanged<Album> onOpenAlbum;
  final ValueChanged<Artist> onOpenArtist;
  final VoidCallback onOpenNowPlaying;

  @override
  ConsumerState<_TvSearchTab> createState() => _TvSearchTabState();
}

class _TvSearchTabState extends ConsumerState<_TvSearchTab> {
  final TextEditingController _queryCtrl = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  String? _error;
  String _lastQuery = '';
  SearchResult _result = const SearchResult();

  @override
  void dispose() {
    _debounce?.cancel();
    _queryCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _lastQuery = '';
        _result = const SearchResult();
        _loading = false;
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 360), () {
      if (mounted) {
        unawaited(_runSearch(trimmed));
      }
    });
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    setState(() {
      _loading = true;
      _error = null;
      _lastQuery = trimmed;
    });

    try {
      final res = await client.search3(trimmed);
      if (!mounted || _lastQuery != trimmed) return;
      setState(() {
        _loading = false;
        _result = res;
      });
    } catch (e) {
      if (!mounted || _lastQuery != trimmed) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.hasServer) {
      return _TvNoServerPrompt(onOpenPairTv: widget.onOpenPairTv);
    }

    final c = context.colors;
    final l10n = context.l10n;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2xl,
        vertical: AppTokens.spaceXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.tvSearch,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: c.text,
            ),
          ),
          const SizedBox(height: AppTokens.spaceLg),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceLg,
              vertical: AppTokens.spaceSm,
            ),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(AppTokens.radiusXl),
              border: Border.all(color: c.line),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.search, size: 22, color: c.accent),
                const SizedBox(width: AppTokens.spaceMd),
                Expanded(
                  child: TextField(
                    controller: _queryCtrl,
                    style: TextStyle(fontSize: 18, color: c.text),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: l10n.miscTvSearchHint,
                      hintStyle: TextStyle(color: c.faint),
                      border: InputBorder.none,
                    ),
                    onChanged: _onQueryChanged,
                    onSubmitted: (v) => unawaited(_runSearch(v)),
                  ),
                ),
                if (_queryCtrl.text.isNotEmpty) ...[
                  TvFocusableButton(
                    icon: LucideIcons.x,
                    tooltip: l10n.miscClearSearch,
                    onPressed: () {
                      _queryCtrl.clear();
                      _onQueryChanged('');
                    },
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                ],
                TvFocusableButton(
                  isPrimary: true,
                  icon: LucideIcons.search,
                  label: l10n.commonSearch,
                  onPressed: () => unawaited(_runSearch(_queryCtrl.text)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceXl),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.accent))
                : _error != null
                ? Center(
                    child: Text(
                      l10n.miscSearchFailed(_error!),
                      style: TextStyle(fontSize: 16, color: c.err),
                    ),
                  )
                : _lastQuery.isEmpty
                ? Center(
                    child: Text(
                      l10n.miscTvSearchEmptyPrompt,
                      style: TextStyle(fontSize: 18, color: c.dim),
                    ),
                  )
                : _result.isEmpty
                ? Center(
                    child: Text(
                      l10n.miscNoMatchesForQuery(_lastQuery),
                      style: TextStyle(fontSize: 18, color: c.dim),
                    ),
                  )
                : ListView(
                    children: [
                      if (_result.songs.isNotEmpty) ...[
                        _TvHorizontalShelf<Track>(
                          title: context.l10n.searchTracks,
                          items: _result.songs,
                          itemBuilder: (track, idx) => _TvTrackCard(
                            track: track,
                            onTap: () {
                              unawaited(
                                ref
                                    .read(playbackControllerProvider)
                                    .playTracks(_result.songs, startIndex: idx),
                              );
                              widget.onOpenNowPlaying();
                            },
                          ),
                        ),
                        const SizedBox(height: AppTokens.space2xl),
                      ],
                      if (_result.albums.isNotEmpty) ...[
                        _TvHorizontalShelf<Album>(
                          title: context.l10n.searchAlbums,
                          items: _result.albums,
                          itemBuilder: (album, _) => _TvAlbumCard(
                            album: album,
                            onTap: () => widget.onOpenAlbum(album),
                          ),
                        ),
                        const SizedBox(height: AppTokens.space2xl),
                      ],
                      if (_result.artists.isNotEmpty)
                        _TvHorizontalShelf<Artist>(
                          title: context.l10n.searchArtists,
                          items: _result.artists,
                          itemBuilder: (artist, _) => _TvArtistCard(
                            artist: artist,
                            onTap: () => widget.onOpenArtist(artist),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _TvSettingsTab extends ConsumerWidget {
  const _TvSettingsTab({
    required this.screensaverSeconds,
    required this.oledBurnInShift,
    required this.alwaysReadyTarget,
    required this.onExitTvMode,
    required this.onOpenPairTv,
    required this.onScreensaverChanged,
    required this.onOledBurnInShiftChanged,
    required this.onAlwaysReadyTargetChanged,
  });

  final int screensaverSeconds;
  final bool oledBurnInShift;
  final bool alwaysReadyTarget;
  final VoidCallback onExitTvMode;
  final VoidCallback onOpenPairTv;
  final ValueChanged<int> onScreensaverChanged;
  final ValueChanged<bool> onOledBurnInShiftChanged;
  final ValueChanged<bool> onAlwaysReadyTargetChanged;

  static const List<int> _screensaverOptions = [0, 15, 20, 30, 60];

  int _nextScreensaverDelay(int current) {
    final idx = _screensaverOptions.indexOf(current);
    if (idx < 0) return 20;
    return _screensaverOptions[(idx + 1) % _screensaverOptions.length];
  }

  String _screensaverLabel(int sec, AppLocalizations l10n) =>
      sec <= 0 ? l10n.tvModeOff : '${sec}s';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final serversState = ref.watch(serversProvider);
    final sessionState = ref.watch(sharedSessionProvider);

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2xl,
        vertical: AppTokens.spaceXl,
      ),
      children: [
        Text(
          l10n.miscTvSettings,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: c.text,
          ),
        ),
        const SizedBox(height: AppTokens.spaceXl),
        TvFocusableTile(
          autofocus: true,
          leading: Icon(LucideIcons.logOut, size: 22, color: c.accent),
          title: Text(l10n.tvExitTvMode),
          subtitle: Text(l10n.miscExitTvModeSubtitle),
          trailing: Icon(LucideIcons.chevronRight, size: 20, color: c.dim),
          onTap: onExitTvMode,
        ),
        const SizedBox(height: AppTokens.spaceMd),
        TvFocusableTile(
          leading: Icon(LucideIcons.sparkles, size: 22, color: c.accent),
          title: Text(l10n.miscScreensaverDelay),
          subtitle: Text(l10n.miscScreensaverDelaySubtitle),
          trailing: _TvValuePill(
            label: _screensaverLabel(screensaverSeconds, l10n),
          ),
          onTap: () =>
              onScreensaverChanged(_nextScreensaverDelay(screensaverSeconds)),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        TvFocusableTile(
          leading: Icon(LucideIcons.shieldCheck, size: 22, color: c.accent),
          title: Text(l10n.miscOledBurnInPixelShift),
          subtitle: Text(l10n.miscOledBurnInPixelShiftSubtitle),
          trailing: _TvValuePill(
            label: oledBurnInShift ? l10n.tvModeOn : l10n.tvModeOff,
            active: oledBurnInShift,
          ),
          onTap: () => onOledBurnInShiftChanged(!oledBurnInShift),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        TvFocusableTile(
          leading: Icon(LucideIcons.cast, size: 22, color: c.accent),
          title: Text(l10n.miscAlwaysReadyTvTarget),
          subtitle: Text(
            sessionState.isInSession
                ? l10n.miscActiveListenAlongTargetCode(
                    sessionState.session?.joinCode ?? '',
                  )
                : l10n.miscAlwaysReadyTvTargetSubtitle,
          ),
          trailing: _TvValuePill(
            label: alwaysReadyTarget ? l10n.tvModeOn : l10n.tvModeOff,
            active: alwaysReadyTarget,
          ),
          onTap: () => onAlwaysReadyTargetChanged(!alwaysReadyTarget),
        ),
        const SizedBox(height: AppTokens.space2xl),
        Row(
          children: [
            Text(
              l10n.miscPairSwitchServer,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
            const Spacer(),
            TvFocusableButton(
              isPrimary: true,
              icon: LucideIcons.qrCode,
              label: l10n.miscPairNewServer,
              onPressed: onOpenPairTv,
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceMd),
        if (serversState.servers.isEmpty)
          Text(
            l10n.miscNoServersSavedPairAbove,
            style: TextStyle(fontSize: 15, color: c.dim),
          )
        else
          for (final srv in serversState.servers) ...[
            TvFocusableTile(
              selected: serversState.activeServer?.id == srv.id,
              leading: Icon(
                serversState.activeServer?.id == srv.id
                    ? LucideIcons.circleCheck
                    : LucideIcons.server,
                size: 22,
                color: serversState.activeServer?.id == srv.id
                    ? c.accent
                    : c.dim,
              ),
              title: Text(srv.name),
              subtitle: Text(
                srv.username.isNotEmpty
                    ? '${srv.username} · ${srv.baseUrl}'
                    : srv.baseUrl,
              ),
              trailing: serversState.activeServer?.id == srv.id
                  ? _TvValuePill(label: l10n.downloadsActive, active: true)
                  : Text(
                      l10n.miscSwitch,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.dim,
                      ),
                    ),
              onTap: () {
                if (serversState.activeServer?.id != srv.id) {
                  unawaited(
                    ref.read(serversProvider.notifier).switchServer(srv.id),
                  );
                }
              },
            ),
            const SizedBox(height: AppTokens.spaceSm),
          ],
      ],
    );
  }
}

class _TvValuePill extends StatelessWidget {
  const _TvValuePill({required this.label, this.active = true});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: active ? c.accentDim : c.card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: active ? c.accentLine : c.line),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: active ? c.accent : c.dim,
        ),
      ),
    );
  }
}

class _TvHorizontalShelf<T> extends StatelessWidget {
  const _TvHorizontalShelf({
    required this.title,
    required this.items,
    required this.itemBuilder,
  });

  final String title;
  final List<T> items;
  final Widget Function(T item, int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
        ),
        const SizedBox(height: AppTokens.spaceMd),
        SizedBox(
          height: 268,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppTokens.spaceLg),
            itemBuilder: (context, idx) => itemBuilder(items[idx], idx),
          ),
        ),
      ],
    );
  }
}

class _TvCardGrid<T> extends StatelessWidget {
  const _TvCardGrid({
    required this.items,
    required this.itemBuilder,
  });

  final List<T> items;
  final Widget Function(T item, int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2xl,
        vertical: AppTokens.spaceMd,
      ),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 230,
        mainAxisSpacing: AppTokens.spaceLg,
        crossAxisSpacing: AppTokens.spaceLg,
        childAspectRatio: 0.78,
      ),
      itemCount: items.length,
      itemBuilder: (context, idx) => itemBuilder(items[idx], idx),
    );
  }
}

class _TvMediaCardShell extends StatelessWidget {
  const _TvMediaCardShell({
    required this.title,
    required this.subtitle,
    required this.artworkBuilder,
    required this.onTap,
    this.autofocus = false,
    this.fillGrid = false,
  });

  final String title;
  final String subtitle;
  final Widget Function(double artSize) artworkBuilder;
  final VoidCallback onTap;
  final bool autofocus;
  final bool fillGrid;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TvFocusableCard(
      autofocus: autofocus,
      width: fillGrid ? null : 204,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double artSize;
          if (fillGrid && constraints.hasBoundedWidth) {
            final maxH = constraints.hasBoundedHeight
                ? math.max(72.0, constraints.maxHeight - 58.0)
                : constraints.maxWidth;
            artSize = math
                .min(constraints.maxWidth, maxH)
                .clamp(72.0, 174.0);
          } else {
            artSize = 174.0;
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: artworkBuilder(artSize)),
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13.5, color: c.dim),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TvAlbumCard extends StatelessWidget {
  const _TvAlbumCard({
    required this.album,
    required this.onTap,
    this.autofocus = false,
    this.fillGrid = false,
  });

  final Album album;
  final VoidCallback onTap;
  final bool autofocus;
  final bool fillGrid;

  @override
  Widget build(BuildContext context) {
    final cover = album.coverArt.isNotEmpty ? album.coverArt : 'al-${album.id}';
    final subtitle = album.formattedArtist.isNotEmpty
        ? album.formattedArtist
        : (album.year > 0 ? '${album.year}' : context.l10n.librarySortAlbum);
    return _TvMediaCardShell(
      title: album.name,
      subtitle: subtitle,
      autofocus: autofocus,
      fillGrid: fillGrid,
      onTap: onTap,
      artworkBuilder: (size) => CoverArtView(
        coverIdOrUrl: cover,
        size: size,
        radius: AppTokens.radiusLg,
      ),
    );
  }
}

class _TvPlaylistCard extends StatelessWidget {
  const _TvPlaylistCard({
    required this.playlist,
    required this.onTap,
    this.fillGrid = false,
  });

  final Playlist playlist;
  final VoidCallback onTap;
  final bool fillGrid;

  @override
  Widget build(BuildContext context) {
    final count = playlist.songCount > 0
        ? playlist.songCount
        : playlist.entries.length;
    return _TvMediaCardShell(
      title: playlist.name,
      subtitle: context.l10n.trackCountLabel(count),
      fillGrid: fillGrid,
      onTap: onTap,
      artworkBuilder: (size) => PlaylistCoverArt(
        playlist: playlist,
        size: size,
        borderRadius: AppTokens.radiusLg,
      ),
    );
  }
}

class _TvArtistCard extends StatelessWidget {
  const _TvArtistCard({
    required this.artist,
    required this.onTap,
    this.fillGrid = false,
  });

  final Artist artist;
  final VoidCallback onTap;
  final bool fillGrid;

  @override
  Widget build(BuildContext context) {
    return _TvMediaCardShell(
      title: artist.name,
      subtitle: artist.albumCount > 0
          ? context.l10n.albumCountLabel(artist.albumCount)
          : context.l10n.librarySortArtist,
      fillGrid: fillGrid,
      onTap: onTap,
      artworkBuilder: (size) => CoverArtView(
        coverIdOrUrl: artist.preferredCoverId,
        size: size,
        isCircular: true,
        fallbackIcon: LucideIcons.micVocal,
      ),
    );
  }
}

class _TvTrackCard extends StatelessWidget {
  const _TvTrackCard({
    required this.track,
    required this.onTap,
  });

  final Track track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _TvMediaCardShell(
      title: track.title,
      subtitle: track.formattedArtist.isNotEmpty
          ? track.formattedArtist
          : track.album,
      onTap: onTap,
      artworkBuilder: (size) => CoverArtView(
        coverIdOrUrl: trackCoverId(track),
        size: size,
        radius: AppTokens.radiusLg,
      ),
    );
  }
}

class _TvTrackTile extends StatelessWidget {
  const _TvTrackTile({
    required this.track,
    required this.index,
    required this.onTap,
  });

  final Track track;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TvFocusableTile(
      onTap: onTap,
      leading: SizedBox(
        width: 34,
        child: Text(
          '$index',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: c.dim,
          ),
        ),
      ),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: track.formattedArtist.isNotEmpty
          ? Text(
              track.formattedArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      trailing: Text(
        track.formattedDuration,
        style: TextStyle(
          fontSize: 14,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: c.dim,
        ),
      ),
    );
  }
}

class _TvCollectionHeader extends StatefulWidget {
  const _TvCollectionHeader({
    required this.title,
    required this.subtitle,
    required this.artwork,
    required this.onBack,
    this.onPlayAll,
    this.onShuffleAll,
    this.extraAction,
  });

  final String title;
  final String subtitle;
  final Widget artwork;
  final VoidCallback onBack;
  final VoidCallback? onPlayAll;
  final VoidCallback? onShuffleAll;
  final Widget? extraAction;

  @override
  State<_TvCollectionHeader> createState() => _TvCollectionHeaderState();
}

class _TvCollectionHeaderState extends State<_TvCollectionHeader> {
  final FocusNode _playAllFocus = FocusNode(debugLabel: 'tv-collection-play');
  final FocusNode _backFocus = FocusNode(debugLabel: 'tv-collection-back');
  bool _autoFocusedPlayAll = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.onPlayAll != null && _playAllFocus.canRequestFocus) {
        _autoFocusedPlayAll = true;
        _playAllFocus.requestFocus();
      } else if (_backFocus.canRequestFocus) {
        _backFocus.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _TvCollectionHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_autoFocusedPlayAll &&
        oldWidget.onPlayAll == null &&
        widget.onPlayAll != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_playAllFocus.canRequestFocus) {
          _autoFocusedPlayAll = true;
          _playAllFocus.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _playAllFocus.dispose();
    _backFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        widget.artwork,
        const SizedBox(width: AppTokens.spaceXl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TvFocusableButton(
                focusNode: _backFocus,
                icon: LucideIcons.arrowLeft,
                label: context.l10n.commonBack,
                onPressed: widget.onBack,
              ),
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                widget.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: c.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, color: c.dim),
              ),
              const SizedBox(height: AppTokens.spaceLg),
              Wrap(
                spacing: AppTokens.spaceMd,
                runSpacing: AppTokens.spaceSm,
                children: [
                  if (widget.onPlayAll != null)
                    TvFocusableButton(
                      focusNode: _playAllFocus,
                      autofocus: true,
                      isPrimary: true,
                      icon: LucideIcons.play,
                      label: context.l10n.miscPlayAllTitle,
                      onPressed: widget.onPlayAll,
                    ),
                  if (widget.onShuffleAll != null)
                    TvFocusableButton(
                      icon: LucideIcons.shuffle,
                      label: context.l10n.commonShuffle,
                      onPressed: widget.onShuffleAll,
                    ),
                  if (widget.extraAction != null) widget.extraAction!,
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TvAlbumDetailView extends ConsumerWidget {
  const _TvAlbumDetailView({
    super.key,
    required this.album,
    required this.onBack,
    required this.onOpenNowPlaying,
    required this.onOpenArtist,
  });

  final Album album;
  final VoidCallback onBack;
  final VoidCallback onOpenNowPlaying;
  final ValueChanged<Artist> onOpenArtist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final detailAsync = ref.watch(albumDetailProvider(album.id));
    final resolvedAlbum = detailAsync.asData?.value.album ?? album;
    final tracks = resolvedAlbum.songs;
    final cover = resolvedAlbum.coverArt.isNotEmpty
        ? resolvedAlbum.coverArt
        : 'al-${resolvedAlbum.id}';

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2xl,
        vertical: AppTokens.spaceXl,
      ),
      children: [
        _TvCollectionHeader(
          title: resolvedAlbum.name,
          subtitle: [
            if (resolvedAlbum.formattedArtist.isNotEmpty)
              resolvedAlbum.formattedArtist,
            if (resolvedAlbum.year > 0) '${resolvedAlbum.year}',
            if (tracks.isNotEmpty) context.l10n.trackCountLabel(tracks.length),
          ].join(' · '),
          artwork: CoverArtView(
            coverIdOrUrl: cover,
            size: 196,
            radius: AppTokens.radiusXl,
          ),
          onBack: onBack,
          onPlayAll: tracks.isEmpty
              ? null
              : () {
                  unawaited(
                    ref
                        .read(playbackControllerProvider)
                        .playTracks(tracks, startIndex: 0),
                  );
                  onOpenNowPlaying();
                },
          onShuffleAll: tracks.isEmpty
              ? null
              : () {
                  unawaited(
                    ref
                        .read(playbackControllerProvider)
                        .playTracks(tracks, shuffle: true),
                  );
                  onOpenNowPlaying();
                },
          extraAction: resolvedAlbum.navigableArtists.isNotEmpty
              ? TvFocusableButton(
                  icon: LucideIcons.micVocal,
                  label: resolvedAlbum.navigableArtists.first.name,
                  onPressed: () {
                    final refArtist = resolvedAlbum.navigableArtists.first;
                    if (refArtist.id.isNotEmpty) {
                      onOpenArtist(
                        Artist(id: refArtist.id, name: refArtist.name),
                      );
                    }
                  },
                )
              : null,
        ),
        const SizedBox(height: AppTokens.spaceXl),
        if (detailAsync.isLoading && tracks.isEmpty)
          Center(child: CircularProgressIndicator(color: c.accent))
        else if (detailAsync.hasError && tracks.isEmpty)
          Text(
            context.l10n.miscCouldNotLoadAlbumTracks('${detailAsync.error}'),
            style: TextStyle(fontSize: 15, color: c.err),
          )
        else
          for (var i = 0; i < tracks.length; i++) ...[
            _TvTrackTile(
              track: tracks[i],
              index: tracks[i].track > 0 ? tracks[i].track : i + 1,
              onTap: () {
                unawaited(
                  ref
                      .read(playbackControllerProvider)
                      .playTracks(tracks, startIndex: i),
                );
                onOpenNowPlaying();
              },
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _TvPlaylistDetailView extends ConsumerWidget {
  const _TvPlaylistDetailView({
    super.key,
    required this.playlist,
    required this.onBack,
    required this.onOpenNowPlaying,
  });

  final Playlist playlist;
  final VoidCallback onBack;
  final VoidCallback onOpenNowPlaying;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final detailAsync = ref.watch(playlistDetailProvider(playlist.id));
    final resolved = detailAsync.asData?.value ?? playlist;
    final tracks = resolved.entries;

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2xl,
        vertical: AppTokens.spaceXl,
      ),
      children: [
        _TvCollectionHeader(
          title: resolved.name,
          subtitle: context.l10n.trackCountLabel(tracks.length),
          artwork: PlaylistCoverArt(
            playlist: resolved,
            size: 196,
            borderRadius: AppTokens.radiusXl,
          ),
          onBack: onBack,
          onPlayAll: tracks.isEmpty
              ? null
              : () {
                  unawaited(
                    ref
                        .read(playbackControllerProvider)
                        .playTracks(tracks, startIndex: 0),
                  );
                  onOpenNowPlaying();
                },
          onShuffleAll: tracks.isEmpty
              ? null
              : () {
                  unawaited(
                    ref
                        .read(playbackControllerProvider)
                        .playTracks(tracks, shuffle: true),
                  );
                  onOpenNowPlaying();
                },
        ),
        const SizedBox(height: AppTokens.spaceXl),
        if (detailAsync.isLoading && tracks.isEmpty)
          Center(child: CircularProgressIndicator(color: c.accent))
        else if (detailAsync.hasError && tracks.isEmpty)
          Text(
            context.l10n.miscCouldNotLoadPlaylist('${detailAsync.error}'),
            style: TextStyle(fontSize: 15, color: c.err),
          )
        else
          for (var i = 0; i < tracks.length; i++) ...[
            _TvTrackTile(
              track: tracks[i],
              index: i + 1,
              onTap: () {
                unawaited(
                  ref
                      .read(playbackControllerProvider)
                      .playTracks(tracks, startIndex: i),
                );
                onOpenNowPlaying();
              },
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _TvArtistDetailView extends ConsumerWidget {
  const _TvArtistDetailView({
    super.key,
    required this.artist,
    required this.onBack,
    required this.onOpenAlbum,
    required this.onOpenNowPlaying,
  });

  final Artist artist;
  final VoidCallback onBack;
  final ValueChanged<Album> onOpenAlbum;
  final VoidCallback onOpenNowPlaying;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final detailAsync = ref.watch(artistDetailProvider(artist.id));
    final bundle = detailAsync.asData?.value;
    final resolvedArtist = bundle?.artist ?? artist;
    final albums = resolvedArtist.albums;
    final topSongs = bundle?.topSongs ?? const <Track>[];

    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.space2xl,
        vertical: AppTokens.spaceXl,
      ),
      children: [
        _TvCollectionHeader(
          title: resolvedArtist.name,
          subtitle: albums.isNotEmpty
              ? context.l10n.miscReleaseCount(albums.length)
              : context.l10n.librarySortArtist,
          artwork: CoverArtView(
            coverIdOrUrl: resolvedArtist.preferredCoverId,
            size: 184,
            isCircular: true,
            fallbackIcon: LucideIcons.micVocal,
          ),
          onBack: onBack,
          onPlayAll: bundle == null
              ? null
              : () async {
                  final playbackCtrl = ref.read(playbackControllerProvider);
                  final tracks = await resolveArtistAllTracks(ref, bundle);
                  if (tracks.isEmpty || !context.mounted) return;
                  await playbackCtrl.playTracks(tracks);
                  if (!context.mounted) return;
                  onOpenNowPlaying();
                },
          onShuffleAll: bundle == null
              ? null
              : () async {
                  final playbackCtrl = ref.read(playbackControllerProvider);
                  final tracks = await resolveArtistAllTracks(ref, bundle);
                  if (tracks.isEmpty || !context.mounted) return;
                  await playbackCtrl.playTracks(tracks, shuffle: true);
                  if (!context.mounted) return;
                  onOpenNowPlaying();
                },
        ),
        const SizedBox(height: AppTokens.spaceXl),
        if (detailAsync.isLoading && bundle == null)
          Center(child: CircularProgressIndicator(color: c.accent))
        else if (detailAsync.hasError && bundle == null)
          Text(
            context.l10n.miscCouldNotLoadArtist('${detailAsync.error}'),
            style: TextStyle(fontSize: 15, color: c.err),
          )
        else ...[
          if (albums.isNotEmpty) ...[
            _TvHorizontalShelf<Album>(
              title: context.l10n.miscDiscography,
              items: albums,
              itemBuilder: (album, _) => _TvAlbumCard(
                album: album,
                onTap: () => onOpenAlbum(album),
              ),
            ),
            const SizedBox(height: AppTokens.space2xl),
          ],
          if (topSongs.isNotEmpty) ...[
            Text(
              context.l10n.miscPopularTracks,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            for (var i = 0; i < topSongs.take(15).length; i++) ...[
              _TvTrackTile(
                track: topSongs[i],
                index: i + 1,
                onTap: () {
                  unawaited(
                    ref
                        .read(playbackControllerProvider)
                        .playTracks(topSongs, startIndex: i),
                  );
                  onOpenNowPlaying();
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ],
    );
  }
}
