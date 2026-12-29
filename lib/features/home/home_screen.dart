import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_helpers.dart';
import '../../core/cache/server_cache.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/lifecycle/power_lifecycle.dart';
import '../../core/mix/mix_engine.dart';
import '../../core/theme/display_topology.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/music_folder_filter_pill.dart';
import '../../shared/widgets/star_rating.dart';
import '../player/player_widgets.dart';

/// Home screen: single vertically scrollable page of horizontal rows.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _lastHeroCoverKey = '';
  String _lastHeroSeedKey = '';

  void _syncHeroAmbienceByCoverId(
    String coverId,
    ServerConfig? srv, {
    bool inBuild = false,
  }) {
    if (coverId.isEmpty || srv == null) return;
    final key = '${srv.id}:$coverId';
    if (key == _lastHeroCoverKey) return;
    _lastHeroCoverKey = key;

    final extractor = ref.read(ambienceExtractorProvider);
    final cached = extractor.cached(key);
    if (cached != null) {
      if (inBuild) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _lastHeroCoverKey == key) {
            ref.read(ambiencePaletteProvider.notifier).setPalette(cached);
          }
        });
      } else {
        ref.read(ambiencePaletteProvider.notifier).setPalette(cached);
      }
      return;
    }

    final localPath =
        ref.read(downloadsProvider).localCoverPathFor(coverId) ??
        ref.read(localLibraryIndexProvider).localCoverPathFor(coverId);
    final dlProvider = localPath != null
        ? DownloadStorage.localImageProvider(localPath)
        : null;
    final uri = dlProvider == null
        ? buildCoverArtUri(srv, coverId, size: 128)
        : null;
    if (dlProvider == null && uri == null) return;
    final diskCache = dlProvider == null
        ? ref.read(coverDiskCacheProvider)
        : null;
    final url = uri?.toString();
    unawaited(() async {
      ImageProvider<Object> provider;
      if (dlProvider != null) {
        provider = dlProvider;
      } else if (diskCache != null && diskCache.isSupported) {
        final cachedPath =
            diskCache.getCachedPathSync(url!, 256) ??
            await diskCache.getOrFetch(uri!, 256);
        provider =
            (cachedPath != null
                ? DownloadStorage.localImageProvider(cachedPath)
                : null) ??
            NetworkImage(url);
      } else {
        provider = NetworkImage(url!);
      }
      if (!mounted || _lastHeroCoverKey != key) return;
      final palette = await extractor.extract(key, provider, imageUrl: url);
      if (mounted && palette != null && _lastHeroCoverKey == key) {
        ref.read(ambiencePaletteProvider.notifier).setPalette(palette);
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final srv = ref.watch(activeServerProvider);
    final feedAsync = ref.watch(homeFeedProvider);

    if (srv == null) {
      return Center(
        child: FilledButton.icon(
          onPressed: () => context.push('/auth'),
          icon: const Icon(LucideIcons.server, size: 18),
          label: Text(l10n.onboardingConnectServer),
        ),
      );
    }

    Future<void> refreshAll() => Future.wait([
      ref.read(homeFeedProvider.notifier).refresh(),
      ref.read(quickPicksProvider.notifier).refresh(),
      ref.read(starredProvider.notifier).refresh(),
    ]);

    return RefreshIndicator(
      onRefresh: refreshAll,
      child: feedAsync.when(
        loading: () => ListView(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          children: [
            SectionHeader(title: l10n.homeRecentlyPlayed),
            const SkeletonCardRow(),
            const SizedBox(height: AppTokens.spaceLg),
            SectionHeader(title: l10n.homeRecentlyAdded),
            const SkeletonCardRow(),
            const SizedBox(height: AppTokens.spaceLg),
            SectionHeader(title: l10n.homeMostPlayed),
            const SkeletonCardRow(),
          ],
        ),
        error: (err, _) => NetworkErrorView(
          message: err.toString(),
          onRetry: () => unawaited(refreshAll()),
          onBrowseDownloads: () => context.go('/downloads'),
        ),
        data: (feed) {
          final topology = DisplayTopology.of(context);
          final width = topology.screenSize.width;
          final isWide = width >= AppLayoutClass.compactMax;
          final cardSize = responsiveCardSize(width);
          final hPad = topology.isUltraNarrow
              ? 12.0
              : (isWide ? AppTokens.spaceXl : AppTokens.spaceMd);
          final heroAlbum = feed.heroAlbum;
          final heroSeedKey = feed.heroSongs.isNotEmpty
              ? '${srv.id}|songs:${feed.heroSongs.map((t) => '${t.id}:${t.coverArt}').join(',')}'
              : (heroAlbum != null
                    ? '${srv.id}|album:${heroAlbum.id}:${heroAlbum.coverArt}'
                    : '');
          if (heroSeedKey.isEmpty) {
            _lastHeroSeedKey = '';
          } else if (_lastHeroCoverKey.isEmpty ||
              _lastHeroSeedKey != heroSeedKey) {
            _lastHeroSeedKey = heroSeedKey;
            if (feed.heroSongs.isNotEmpty) {
              final t = feed.heroSongs.first;
              final cid = t.coverArt.isNotEmpty
                  ? t.coverArt
                  : (t.albumId.isNotEmpty ? 'al-${t.albumId}' : t.id);
              _syncHeroAmbienceByCoverId(cid, srv, inBuild: true);
            } else if (heroAlbum != null) {
              final cid = heroAlbum.coverArt.isNotEmpty
                  ? heroAlbum.coverArt
                  : heroAlbum.id;
              _syncHeroAmbienceByCoverId(cid, srv, inBuild: true);
            }
          }
          final quickPicks = ref.watch(quickPicksProvider).asData?.value ?? const [];

          void refreshFeed() {
            unawaited(refreshAll());
          }

          final listView = ListView(
            scrollCacheExtent: const ScrollCacheExtent.pixels(640),
            padding: EdgeInsets.symmetric(
              horizontal: hPad,
              vertical: AppTokens.spaceLg,
            ),
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: MusicFolderFilterPill(
                  padding: EdgeInsets.only(bottom: AppTokens.spaceMd),
                ),
              ),
              if (feed.heroSongs.isNotEmpty || heroAlbum != null) ...[
                RepaintBoundary(
                  child: _HeroBanner(
                    songs: feed.heroSongs,
                    fallbackAlbum: heroAlbum,
                    onRefresh: refreshFeed,
                    onActiveCoverChanged: (cid) =>
                        _syncHeroAmbienceByCoverId(cid, srv),
                  ),
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              _HomeMixesSection(
                feed: feed,
                quickPicks: quickPicks,
                onRefresh: refreshFeed,
              ),
              _ListeningStatsEntryCard(
                onTap: () => context.push('/stats'),
              ),
              const SizedBox(height: AppTokens.spaceXl),
              if (quickPicks.isNotEmpty) ...[
                _QuickPicksSection(
                  picks: quickPicks,
                  cardSize: cardSize,
                  onRefresh: () =>
                      unawaited(ref.read(quickPicksProvider.notifier).refresh()),
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.recent.isNotEmpty) ...[
                _AlbumRowSection(
                  title: l10n.homeRecentlyPlayed,
                  albums: feed.recent,
                  cardSize: cardSize,
                  onRefresh: refreshFeed,
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.frequent.isNotEmpty) ...[
                _AlbumRowSection(
                  title: l10n.homeMostPlayed,
                  albums: feed.frequent,
                  cardSize: cardSize,
                  onRefresh: refreshFeed,
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.newest.isNotEmpty) ...[
                _AlbumRowSection(
                  title: l10n.homeRecentlyAdded,
                  albums: feed.newest,
                  cardSize: cardSize,
                  onRefresh: refreshFeed,
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.random.isNotEmpty) ...[
                _AlbumRowSection(
                  title: l10n.homeRandomAlbums,
                  albums: feed.random,
                  cardSize: cardSize,
                  onRefresh: refreshFeed,
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.playlists.isNotEmpty) ...[
                _HorizontalCarouselSection(
                  title: l10n.homePinnedPlaylists,
                  itemCount: feed.playlists.length,
                  height:
                      cardSize + MediaQuery.textScalerOf(context).scale(46) + 10,
                  onRefresh: refreshFeed,
                  itemBuilder: (context, idx) {
                    final pl = feed.playlists[idx];
                    return SizedBox(
                      width: cardSize,
                      child: GestureDetector(
                        onSecondaryTapDown: (d) => showPlaylistContextMenu(
                          context,
                          ref,
                          pl,
                          d.globalPosition,
                        ),
                        onLongPressStart: (d) => showPlaylistContextMenu(
                          context,
                          ref,
                          pl,
                          d.globalPosition,
                        ),
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(AppTokens.radiusMd),
                          onTap: () => context.push(
                            '/playlist/${Uri.encodeComponent(pl.id)}',
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PlaylistCoverArt(
                                playlist: pl,
                                size: cardSize,
                                borderRadius: AppTokens.radiusMd,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  if (pl.id.startsWith('smart:')) ...[
                                    Icon(
                                      LucideIcons.sparkles,
                                      size: 13,
                                      color: c.accent,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Expanded(
                                    child: Text(
                                      pl.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.text,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                l10n.trackCountLabel(pl.songCount),
                                style: TextStyle(color: c.dim, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
              if (heroAlbum == null &&
                  feed.heroSongs.isEmpty &&
                  feed.recent.isEmpty &&
                  feed.newest.isEmpty &&
                  feed.playlists.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.space2xl),
                    child: Builder(
                      builder: (context) {
                        final isLocal = ref.watch(
                          activeServerProvider.select((s) => s?.isLocal ?? false),
                        );
                        final scanning = ref.watch(
                          localLibraryScanProgressProvider.select(
                            (p) => p.scanning,
                          ),
                        );
                        final msg = isLocal
                            ? (scanning
                                  ? l10n.brwScanningLocalFolders
                                  : l10n.homeLocalEmptyTitle)
                            : l10n.homeEmptySubtitle;
                        return Text(
                          msg,
                          style: TextStyle(color: c.dim),
                        );
                      },
                    ),
                  ),
                ),
            ],
          );

          if (topology.isUltraWide) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1520),
                child: listView,
              ),
            );
          }
          return listView;
        },
      ),
    );
  }
}

class _ListeningStatsEntryCard extends StatelessWidget {
  const _ListeningStatsEntryCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceLg,
            vertical: AppTokens.spaceMd,
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: c.accentDim,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                child: Icon(
                  LucideIcons.chartColumn,
                  size: 20,
                  color: c.accent,
                ),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.navListeningStats,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.brwStatsCardSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Icon(LucideIcons.chevronRight, size: 18, color: c.dim),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBanner extends ConsumerStatefulWidget {
  const _HeroBanner({
    required this.songs,
    this.fallbackAlbum,
    this.onRefresh,
    this.onActiveCoverChanged,
  });

  final List<Track> songs;
  final Album? fallbackAlbum;
  final VoidCallback? onRefresh;
  final ValueChanged<String>? onActiveCoverChanged;

  @override
  ConsumerState<_HeroBanner> createState() => _HeroBannerState();
}

class _HeroBannerState extends ConsumerState<_HeroBanner> {
  final PageController _pageCtrl = PageController();
  LifecycleAwarePeriodicTimer? _autoTimer;
  int _index = 0;
  bool _tickersEnabled = true;
  bool _disableAnimations = false;
  String _lastPrefetchKey = '';
  String? _lastPrefetchServerId;
  final Set<String> _prefetchedAmbienceKeys = {};

  int get _slideCount => widget.songs.isNotEmpty
      ? widget.songs.length
      : (widget.fallbackAlbum != null ? 1 : 0);

  static String _heroSongCoverId(Track t) => t.coverArt.isNotEmpty
      ? t.coverArt
      : (t.albumId.isNotEmpty ? 'al-${t.albumId}' : t.id);

  void _scheduleAdjacentPrefetch({
    required ServerConfig? srv,
    required int bgBucket,
    required int? thumbBucket,
  }) {
    if (srv == null || widget.songs.length <= 1) return;
    final key =
        '${srv.id}|$_index|${widget.songs.length}|$bgBucket|${thumbBucket ?? 0}|'
        '${widget.songs.map((t) => '${t.id}:${t.coverArt}').join(',')}';
    if (key == _lastPrefetchKey) return;
    _lastPrefetchKey = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _prefetchAdjacentSlides(
        srv: srv,
        bgBucket: bgBucket,
        thumbBucket: thumbBucket,
      );
    });
  }

  void _prefetchAdjacentSlides({
    required ServerConfig srv,
    required int bgBucket,
    required int? thumbBucket,
  }) {
    final n = widget.songs.length;
    if (n <= 1) return;
    final targets = <int>{
      (_index + 1) % n,
      (_index + 2) % n,
      (_index - 1 + n) % n,
    }..remove(_index);

    if (_lastPrefetchServerId != srv.id) {
      _lastPrefetchServerId = srv.id;
      _prefetchedAmbienceKeys.clear();
    }
    final activeCover = _heroSongCoverId(widget.songs[_index]);
    if (activeCover.isNotEmpty) {
      _prefetchedAmbienceKeys.add('${srv.id}:$activeCover');
    }
    final extractor = ref.read(ambienceExtractorProvider);
    for (final idx in targets) {
      if (idx < 0 || idx >= n) continue;
      final track = widget.songs[idx];
      final coverId = _heroSongCoverId(track);
      if (coverId.isEmpty) continue;

      if (track.coverArt.isNotEmpty) {
        unawaited(_warmCoverBucket(srv, coverId, bgBucket));
      }
      if (thumbBucket != null &&
          (!track.coverArt.isNotEmpty || thumbBucket != bgBucket)) {
        unawaited(_warmCoverBucket(srv, coverId, thumbBucket));
      }

      final ambienceKey = '${srv.id}:$coverId';
      if (extractor.cached(ambienceKey) == null &&
          _prefetchedAmbienceKeys.add(ambienceKey)) {
        final localPath =
            ref.read(downloadsProvider).localCoverPathFor(coverId) ??
            ref.read(localLibraryIndexProvider).localCoverPathFor(coverId);
        final dlProvider = localPath != null
            ? DownloadStorage.localImageProvider(localPath)
            : null;
        final uri = dlProvider == null
            ? buildCoverArtUri(srv, coverId, size: 128)
            : null;
        if (dlProvider != null || uri != null) {
          final url = uri?.toString();
          final diskCache = dlProvider == null
              ? ref.read(coverDiskCacheProvider)
              : null;
          unawaited(() async {
            ImageProvider<Object>? provider = dlProvider;
            if (provider == null &&
                diskCache != null &&
                diskCache.isSupported) {
              final cachedPath =
                  diskCache.getCachedPathSync(url!, 256) ??
                  await diskCache.getOrFetch(uri!, 256);
              if (cachedPath != null) {
                provider = DownloadStorage.localImageProvider(cachedPath);
              }
            }
            if (!mounted) return;
            await extractor.extract(
              ambienceKey,
              provider ?? NetworkImage(url!),
              imageUrl: url,
            );
          }());
        }
      }
    }
  }

  Future<void> _warmCoverBucket(
    ServerConfig srv,
    String coverId,
    int bucketPx,
  ) async {
    if (!mounted) return;
    final localPath =
        ref.read(downloadsProvider).localCoverPathFor(coverId) ??
        ref.read(localLibraryIndexProvider).localCoverPathFor(coverId);
    ImageProvider? provider = localPath != null
        ? DownloadStorage.localImageProvider(localPath)
        : null;
    if (provider == null) {
      final uri = buildCoverArtUri(srv, coverId, size: bucketPx);
      if (uri == null) return;
      final diskCache = ref.read(coverDiskCacheProvider);
      if (diskCache.isSupported) {
        final path =
            diskCache.getCachedPathSync(uri.toString(), bucketPx) ??
            await diskCache.getOrFetch(uri, bucketPx);
        if (!mounted || path == null) return;
        provider = DownloadStorage.localImageProvider(path);
      } else {
        provider = NetworkImage(uri.toString());
      }
    }
    if (!mounted || provider == null) return;
    try {
      await precacheImage(
        ResizeImage(provider, width: bucketPx, height: bucketPx),
        context,
        onError: (_, _) {},
      );
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _restartAutoScroll();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (enabled != _tickersEnabled || disableAnim != _disableAnimations) {
      _tickersEnabled = enabled;
      _disableAnimations = disableAnim;
      if (_tickersEnabled && !_disableAnimations) {
        _restartAutoScroll();
      } else {
        _autoTimer?.cancel();
        _autoTimer = null;
      }
    }
  }

  @override
  void didUpdateWidget(covariant _HeroBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.songs.length != widget.songs.length ||
        oldWidget.fallbackAlbum?.id != widget.fallbackAlbum?.id) {
      _index = 0;
      if (_pageCtrl.hasClients) {
        _pageCtrl.jumpToPage(0);
      }
      _restartAutoScroll();
    }
  }

  void _restartAutoScroll() {
    _autoTimer?.cancel();
    _autoTimer = null;
    if (_slideCount <= 1 || !_tickersEnabled || _disableAnimations) return;
    _autoTimer = LifecycleAwarePeriodicTimer(
      foregroundInterval: const Duration(seconds: 5),
      onTick: () {
        if (!mounted || !_pageCtrl.hasClients || _slideCount <= 1) return;
        final next = (_index + 1) % _slideCount;
        unawaited(
          _pageCtrl.animateToPage(
            next,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          ),
        );
      },
    )..start();
  }

  void _goToPage(int target) {
    if (!_pageCtrl.hasClients || _slideCount <= 1) return;
    final wrapped = ((target % _slideCount) + _slideCount) % _slideCount;
    _restartAutoScroll();
    unawaited(
      _pageCtrl.animateToPage(
        wrapped,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = _slideCount;
    if (count == 0) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= AppLayoutClass.compactMax;
        final bannerHeight = isWide ? 228.0 : 164.0;
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final bgBucket = quantizeCoverBucketPx(
          (constraints.maxWidth * dpr).round(),
        );
        final thumbBucket = isWide
            ? quantizeCoverBucketPx((132.0 * dpr).round())
            : null;
        _scheduleAdjacentPrefetch(
          srv: ref.read(activeServerProvider),
          bgBucket: bgBucket,
          thumbBucket: thumbBucket,
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: bannerHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PageView.builder(
                      controller: _pageCtrl,
                      itemCount: count,
                      onPageChanged: (idx) {
                        setState(() => _index = idx);
                        _restartAutoScroll();
                        if (widget.songs.isNotEmpty) {
                          final t = widget.songs[idx];
                          final cid = t.coverArt.isNotEmpty
                              ? t.coverArt
                              : (t.albumId.isNotEmpty
                                    ? 'al-${t.albumId}'
                                    : t.id);
                          widget.onActiveCoverChanged?.call(cid);
                        }
                      },
                      itemBuilder: (context, idx) {
                        if (widget.songs.isNotEmpty) {
                          return _HeroSongSlide(track: widget.songs[idx]);
                        }
                        return _HeroAlbumSlide(album: widget.fallbackAlbum!);
                      },
                    ),
                    if (widget.onRefresh != null)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.42),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: context.l10n.commonRefresh,
                            visualDensity: VisualDensity.compact,
                            onPressed: widget.onRefresh,
                            icon: const Icon(
                              LucideIcons.refreshCw,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    if (isWide && count > 1) ...[
                      Positioned(
                        left: 10,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Material(
                            color: Colors.black.withValues(alpha: 0.42),
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: context.l10n.commonPrevious,
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _goToPage(_index - 1),
                              icon: const Icon(
                                LucideIcons.chevronLeft,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: Material(
                            color: Colors.black.withValues(alpha: 0.42),
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: context.l10n.commonNext,
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _goToPage(_index + 1),
                              icon: const Icon(
                                LucideIcons.chevronRight,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (count > 1) ...[
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  // Size each dot slot from the actual available width so dots
                  // always stay on a single centered row regardless of screen
                  // width or slide count.
                  final slotWidth =
                      (constraints.maxWidth / count).clamp(14.0, 26.0);
                  final activeWidth = (slotWidth - 4.0).clamp(10.0, 20.0);
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < count; i++)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _goToPage(i),
                          child: SizedBox(
                            width: slotWidth,
                            height: 24,
                            child: Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                                width: i == _index ? activeWidth : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  color: i == _index
                                      ? c.accent
                                      : c.dim.withValues(alpha: 0.35),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

class _HeroSongSlide extends ConsumerWidget {
  const _HeroSongSlide({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final hasCoverArt = track.coverArt.isNotEmpty;
    final coverId = hasCoverArt
        ? track.coverArt
        : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : track.id);

    Future<void> startMix({required bool shuffle}) async {
      final playbackController = ref.read(playbackControllerProvider);
      await playbackController.startRadio(track, shuffleMix: shuffle);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= AppLayoutClass.compactMax;
        final featuredLabel = Text(
          context.l10n.brwFeaturedPick,
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
            color: c.accent,
          ),
        );
        final titleText = Row(
          children: [
            Flexible(
              child: MarqueeText(
                track.title,
                style:
                    (isWide
                            ? Theme.of(context).textTheme.headlineMedium
                            : Theme.of(context).textTheme.titleLarge)
                        ?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
              ),
            ),
            if (track.isExplicit) ...[
              const SizedBox(width: 8),
              const ExplicitBadge(onDarkOverlay: true),
            ],
          ],
        );
        final subtitleText = Text(
          track.album.isNotEmpty
              ? '${track.formattedArtist} · ${track.album}'
              : track.formattedArtist,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.80),
            fontSize: 13.5,
          ),
        );
        final playBtn = IconButton(
          tooltip: context.l10n.brwPlayInstantMix,
          onPressed: () => unawaited(startMix(shuffle: false)),
          style: IconButton.styleFrom(
            backgroundColor: c.accent,
            foregroundColor: c.onAccent,
            minimumSize: Size(isWide ? 48 : 44, isWide ? 48 : 44),
          ),
          icon: Icon(Icons.play_arrow_rounded, size: isWide ? 28 : 24),
        );
        final shuffleBtn = IconButton(
          tooltip: context.l10n.brwShuffleInstantMix,
          onPressed: () => unawaited(startMix(shuffle: true)),
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.16),
            foregroundColor: Colors.white,
            minimumSize: Size(isWide ? 44 : 40, isWide ? 44 : 40),
          ),
          icon: Icon(LucideIcons.shuffle, size: isWide ? 19 : 17),
        );

        return GestureDetector(
          onSecondaryTapDown: (d) => showTrackContextMenuAt(
            context: context,
            ref: ref,
            track: track,
            globalPos: d.globalPosition,
            includePlay: false,
            includeAlbumAction: track.albumId.isNotEmpty,
          ),
          child: InkWell(
            onTap: track.albumId.isNotEmpty
                ? () => context.push(
                      '/album/${Uri.encodeComponent(track.albumId)}',
                    )
                : null,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(AppTokens.radiusXl),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasCoverArt)
                    FittedBox(
                      fit: BoxFit.cover,
                      clipBehavior: Clip.hardEdge,
                      child: CoverArtView(
                        coverIdOrUrl: coverId,
                        size: constraints.maxWidth,
                        radius: 0,
                      ),
                    )
                  else
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.alphaBlend(
                              c.accent.withValues(alpha: 0.22),
                              c.elevated,
                            ),
                            c.card,
                          ],
                        ),
                      ),
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(
                            alpha: hasCoverArt ? 0.25 : 0.15,
                          ),
                          Colors.black.withValues(
                            alpha: hasCoverArt ? 0.84 : 0.72,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isWide ? 48 : AppTokens.spaceLg,
                      AppTokens.spaceLg,
                      isWide ? 48 : AppTokens.spaceLg,
                      AppTokens.spaceLg,
                    ),
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppTokens.radiusMd,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.45,
                                      ),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: CoverArtView(
                                  coverIdOrUrl: coverId,
                                  size: 132,
                                  radius: AppTokens.radiusMd,
                                ),
                              ),
                              const SizedBox(width: AppTokens.spaceLg),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    featuredLabel,
                                    const SizedBox(height: 6),
                                    titleText,
                                    const SizedBox(height: 3),
                                    subtitleText,
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppTokens.spaceMd),
                              playBtn,
                              const SizedBox(width: 8),
                              shuffleBtn,
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 40),
                                child: featuredLabel,
                              ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        titleText,
                                        const SizedBox(height: 3),
                                        subtitleText,
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: AppTokens.spaceSm),
                                  playBtn,
                                  const SizedBox(width: 6),
                                  shuffleBtn,
                                ],
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HeroAlbumSlide extends ConsumerWidget {
  const _HeroAlbumSlide({required this.album});

  final Album album;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final coverId = album.coverArt.isNotEmpty ? album.coverArt : album.id;

    Future<void> playAlbum({required bool shuffle}) => playAlbumById(
      context,
      ref,
      album.id,
      albumName: album.name,
      prefetchedTracks: album.songs,
      shuffle: shuffle,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= AppLayoutClass.compactMax;
        final coverSize = isWide ? 124.0 : 88.0;

        return Material(
          color: c.elevated.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
          child: GestureDetector(
            onSecondaryTapDown: (d) =>
                showAlbumContextMenu(context, ref, album, d.globalPosition),
            onLongPressStart: (d) =>
                showAlbumContextMenu(context, ref, album, d.globalPosition),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTokens.radiusXl),
              onTap: () =>
                  context.push('/album/${Uri.encodeComponent(album.id)}'),
              child: Container(
                padding: EdgeInsets.all(
                  isWide ? AppTokens.spaceLg : AppTokens.spaceMd,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                  border: Border.all(color: c.line),
                ),
                child: Row(
                  children: [
                    CoverArtView(
                      coverIdOrUrl: coverId,
                      size: coverSize,
                      radius: AppTokens.radiusMd,
                    ),
                    const SizedBox(width: AppTokens.spaceLg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.l10n.brwJumpBackIn,
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1.0,
                              fontWeight: FontWeight.w700,
                              color: c.accent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  album.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: isWide
                                      ? Theme.of(
                                          context,
                                        ).textTheme.headlineMedium
                                      : Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              if (album.isExplicit) ...[
                                const SizedBox(width: 8),
                                const ExplicitBadge(),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            album.formattedArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTokens.spaceSm),
                    if (isWide) ...[
                      FilledButton.icon(
                        onPressed: () => unawaited(playAlbum(shuffle: false)),
                        icon: const Icon(Icons.play_arrow_rounded, size: 22),
                        label: Text(context.l10n.commonPlay),
                        style: FilledButton.styleFrom(
                          backgroundColor: c.accent,
                          foregroundColor: c.onAccent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppTokens.spaceSm),
                      OutlinedButton.icon(
                        onPressed: () => unawaited(playAlbum(shuffle: true)),
                        icon: const Icon(LucideIcons.shuffle, size: 16),
                        label: Text(context.l10n.commonShuffle),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.text,
                          side: BorderSide(color: c.line),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ] else
                      IconButton(
                        tooltip: context.l10n.commonPlay,
                        onPressed: () => unawaited(playAlbum(shuffle: false)),
                        style: IconButton.styleFrom(
                          backgroundColor: c.accent,
                          foregroundColor: c.onAccent,
                          minimumSize: const Size(44, 44),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded, size: 24),
                      ),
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

class _HorizontalCarouselSection extends StatefulWidget {
  const _HorizontalCarouselSection({
    required this.title,
    required this.itemCount,
    required this.height,
    required this.itemBuilder,
    this.onRefresh,
  });

  final String title;
  final int itemCount;
  final double height;
  final IndexedWidgetBuilder itemBuilder;
  final VoidCallback? onRefresh;

  @override
  State<_HorizontalCarouselSection> createState() =>
      _HorizontalCarouselSectionState();
}

class _HorizontalCarouselSectionState
    extends State<_HorizontalCarouselSection> {
  final ScrollController _scrollCtrl = ScrollController();
  bool _canLeft = false;
  bool _canRight = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_updateArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateArrows());
  }

  @override
  void didUpdateWidget(covariant _HorizontalCarouselSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateArrows());
    }
  }

  void _updateArrows() {
    if (!mounted || !_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    final nextLeft = pos.pixels > 4;
    final nextRight = pos.pixels < pos.maxScrollExtent - 4;
    if (nextLeft != _canLeft || nextRight != _canRight) {
      setState(() {
        _canLeft = nextLeft;
        _canRight = nextRight;
      });
    }
  }

  void _scrollBy(int dir) {
    if (!_scrollCtrl.hasClients) return;
    final pos = _scrollCtrl.position;
    final step = (pos.viewportDimension * 0.78).clamp(220.0, 960.0);
    final target = (pos.pixels + dir * step).clamp(0.0, pos.maxScrollExtent);
    unawaited(
      _scrollCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _scrollCtrl
      ..removeListener(_updateArrows)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final showScrollArrows =
        MediaQuery.sizeOf(context).width >= AppLayoutClass.compactMax;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: widget.title,
          trailing: (widget.onRefresh == null && !showScrollArrows)
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.onRefresh != null)
                      IconButton(
                        tooltip: context.l10n.brwRefreshSection(widget.title),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          if (_scrollCtrl.hasClients && _scrollCtrl.offset > 0) {
                            unawaited(
                              _scrollCtrl.animateTo(
                                0,
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeOutCubic,
                              ),
                            );
                          }
                          widget.onRefresh?.call();
                        },
                        icon: Icon(LucideIcons.refreshCw, size: 15, color: c.dim),
                      ),
                    if (showScrollArrows) ...[
                      IconButton(
                        tooltip: context.l10n.brwScrollLeft,
                        visualDensity: VisualDensity.compact,
                        onPressed: _canLeft ? () => _scrollBy(-1) : null,
                        icon: Icon(
                          LucideIcons.chevronLeft,
                          size: 18,
                          color: _canLeft
                              ? c.text
                              : c.faint.withValues(alpha: 0.45),
                        ),
                      ),
                      IconButton(
                        tooltip: context.l10n.brwScrollRight,
                        visualDensity: VisualDensity.compact,
                        onPressed: _canRight ? () => _scrollBy(1) : null,
                        icon: Icon(
                          LucideIcons.chevronRight,
                          size: 18,
                          color: _canRight
                              ? c.text
                              : c.faint.withValues(alpha: 0.45),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
        SizedBox(
          height: widget.height,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (_) {
              _updateArrows();
              return false;
            },
            child: ListView.separated(
              controller: _scrollCtrl,
              scrollCacheExtent: const ScrollCacheExtent.pixels(420),
              scrollDirection: Axis.horizontal,
              itemCount: widget.itemCount,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: AppTokens.spaceMd),
              itemBuilder: widget.itemBuilder,
            ),
          ),
        ),
      ],
    );
  }
}

class _AlbumRowSection extends ConsumerWidget {
  const _AlbumRowSection({
    required this.title,
    required this.albums,
    required this.cardSize,
    this.onRefresh,
  });

  final String title;
  final List<Album> albums;
  final double cardSize;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _HorizontalCarouselSection(
      title: title,
      itemCount: albums.length,
      height: cardSize + MediaQuery.textScalerOf(context).scale(46) + 10,
      onRefresh: onRefresh,
      itemBuilder: (context, idx) {
        final alb = albums[idx];
        return AlbumCard(
          album: alb,
          coverSize: cardSize,
          onTap: () => context.push('/album/${Uri.encodeComponent(alb.id)}'),
          onPlay: () => unawaited(
            playAlbumById(
              context,
              ref,
              alb.id,
              albumName: alb.name,
              prefetchedTracks: alb.songs,
            ),
          ),
          onContextMenu: (pos) => showAlbumContextMenu(context, ref, alb, pos),
        );
      },
    );
  }
}

class _QuickPicksSection extends ConsumerWidget {
  const _QuickPicksSection({
    required this.picks,
    required this.cardSize,
    this.onRefresh,
  });

  final List<QuickPick> picks;
  final double cardSize;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    return _HorizontalCarouselSection(
      title: l10n.homeQuickPicks,
      itemCount: picks.length,
      height: cardSize + MediaQuery.textScalerOf(context).scale(46) + 10,
      onRefresh: onRefresh,
      itemBuilder: (context, idx) {
        final pick = picks[idx];
        return SizedBox(
          width: cardSize,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            onTap: () => context.push('/quick-pick/${pick.id}', extra: pick),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CollageCover(
                  coverIds: pick.collageCoverIds,
                  size: cardSize,
                  onStartRadio: () {
                    final curated = dedupeMixTracks(
                      [pick.seedTrack, ...pick.heuristicPool],
                      limit: 35,
                    );
                    if (curated.length > 1) {
                      unawaited(
                        ref.read(playbackControllerProvider).playTracks(
                              curated,
                              startIndex: 0,
                            ),
                      );
                    } else {
                      unawaited(
                        ref.read(playbackControllerProvider).startRadio(
                              pick.seedTrack,
                              fallbackPool: pick.heuristicPool,
                            ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  pick.localizedTitle(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  pick.localizedSubtitle(l10n),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CollageCover extends StatelessWidget {
  const _CollageCover({
    required this.coverIds,
    required this.size,
    this.onStartRadio,
  });

  final List<String> coverIds;
  final double size;
  final VoidCallback? onStartRadio;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final half = size / 2;
    final isCompact =
        MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax;
    String idAt(int i) =>
        coverIds.isEmpty ? '' : coverIds[i % coverIds.length];

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                Row(
                  children: [
                    CoverArtView(coverIdOrUrl: idAt(0), size: half, radius: 0),
                    CoverArtView(coverIdOrUrl: idAt(1), size: half, radius: 0),
                  ],
                ),
                Row(
                  children: [
                    CoverArtView(coverIdOrUrl: idAt(2), size: half, radius: 0),
                    CoverArtView(coverIdOrUrl: idAt(3), size: half, radius: 0),
                  ],
                ),
              ],
            ),
            Positioned(
              right: isCompact ? 0 : 8,
              bottom: isCompact ? 0 : 8,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onStartRadio,
                child: Tooltip(
                  message: context.l10n.actionStartRadio,
                  child: SizedBox(
                    width: isCompact ? 48 : 34,
                    height: isCompact ? 48 : 34,
                    child: Center(
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: c.accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Icon(
                          LucideIcons.radio,
                          size: 17,
                          color: c.onAccent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeMixRecipe {
  const _HomeMixRecipe({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.coverId,
    required this.icon,
    required this.tint,
    required this.loadTracks,
  });

  final String id;
  final String title;
  final String subtitle;
  final String coverId;
  final IconData icon;
  final Color tint;
  final Future<List<Track>> Function() loadTracks;
}

class _HomeMixesSection extends ConsumerStatefulWidget {
  const _HomeMixesSection({
    required this.feed,
    required this.quickPicks,
    this.onRefresh,
  });

  final HomeFeedData feed;
  final List<QuickPick> quickPicks;
  final VoidCallback? onRefresh;

  @override
  ConsumerState<_HomeMixesSection> createState() => _HomeMixesSectionState();
}

class _HomeMixesSectionState extends ConsumerState<_HomeMixesSection> {
  String? _loadingMixId;

  QuickPick? _findAnyPick(List<String> ids) {
    for (final id in ids) {
      for (final p in widget.quickPicks) {
        if (p.id == id) return p;
      }
    }
    return null;
  }

  String _albumCover(List<Album> albums) {
    for (final a in albums) {
      if (a.coverArt.isNotEmpty) return a.coverArt;
      if (a.id.isNotEmpty) return a.id;
    }
    return '';
  }

  String _trackCover(List<Track> tracks) {
    for (final t in tracks) {
      final cid = trackCoverId(t);
      if (cid.isNotEmpty) return cid;
    }
    return '';
  }

  String _pickCover(QuickPick pick) {
    final seedCover = trackCoverId(pick.seedTrack);
    if (seedCover.isNotEmpty) return seedCover;
    if (pick.collageCoverIds.isNotEmpty) return pick.collageCoverIds.first;
    return _trackCover(pick.heuristicPool);
  }

  bool _trackMatchesCover(Track t, String coverId) {
    if (coverId.isEmpty) return false;
    if (trackCoverId(t) == coverId || t.coverArt == coverId) return true;
    if (t.albumId.isNotEmpty &&
        (t.albumId == coverId || 'al-${t.albumId}' == coverId)) {
      return true;
    }
    return false;
  }

  bool _albumMatchesCover(Album a, String coverId) {
    if (coverId.isEmpty) return false;
    return a.coverArt == coverId ||
        a.id == coverId ||
        'al-${a.id}' == coverId;
  }

  /// Ensures a track matching [coverId] sits at index 0 of [tracks] so tapping
  /// a mix tile always plays the displayed cover's song/album first.
  List<Track> _pinTrackForCover(List<Track> tracks, String coverId) {
    if (coverId.isEmpty || tracks.length <= 1) return tracks;
    final idx = tracks.indexWhere((t) => _trackMatchesCover(t, coverId));
    if (idx <= 0) return tracks;
    final out = List<Track>.of(tracks);
    final pinned = out.removeAt(idx);
    out.insert(0, pinned);
    return out;
  }

  List<Track> _curatedPickTracks(QuickPick pick, {String coverId = ''}) {
    final raw = [pick.seedTrack, ...pick.heuristicPool];
    final spread = capAndSpreadMixTracks(
      raw,
      maxPerAlbum: 3,
      maxPerArtist: 4,
      limit: 35,
    );
    final pinned = _pinTrackForCover(
      spread,
      coverId.isNotEmpty ? coverId : _pickCover(pick),
    );
    return pinned;
  }

  Future<List<Track>> _tracksFromAlbums(
    List<Album> albums, {
    int maxAlbums = 10,
    int maxPerAlbum = 3,
    String? pinnedCoverId,
  }) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || albums.isEmpty) return const [];
    final rng = Random();
    final candidates = List<Album>.of(albums);
    Album? pinnedAlbum;
    if (pinnedCoverId != null && pinnedCoverId.isNotEmpty) {
      final idx = candidates.indexWhere(
        (a) => _albumMatchesCover(a, pinnedCoverId),
      );
      if (idx >= 0) {
        pinnedAlbum = candidates.removeAt(idx);
      }
    }
    candidates.shuffle(rng);
    final sample = <Album>[
      ?pinnedAlbum,
      ...candidates.take(pinnedAlbum != null ? maxAlbums - 1 : maxAlbums),
    ];
    final fetched = await Future.wait<List<Track>>([
      for (final al in sample)
        al.songs.isNotEmpty
            ? Future.value(al.songs)
            : client
                  .getAlbum(al.id)
                  .then((full) => full.songs)
                  .catchError((_) => const <Track>[]),
    ]);
    final combined = <Track>[];
    for (final list in fetched) {
      if (list.isEmpty) continue;
      final copy = List<Track>.of(list)..shuffle(rng);
      combined.addAll(copy.take(maxPerAlbum));
    }
    final spread = capAndSpreadMixTracks(
      combined,
      maxPerAlbum: maxPerAlbum,
      maxPerArtist: 4,
      limit: 35,
      rng: rng,
    );
    return pinnedCoverId != null
        ? _pinTrackForCover(spread, pinnedCoverId)
        : spread;
  }

  Future<void> _playMix(_HomeMixRecipe mix) async {
    if (_loadingMixId != null) return;
    AppHaptics.light();
    setState(() => _loadingMixId = mix.id);
    try {
      final tracks = await mix.loadTracks();
      if (!mounted) return;
      if (tracks.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.brwNoTracksAvailableForMix(mix.title)),
          ),
        );
        return;
      }
      await ref
          .read(playbackControllerProvider)
          .playTracks(tracks, startIndex: 0);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.brwCouldNotStartMix(mix.title))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loadingMixId = null);
      }
    }
  }

  List<_HomeMixRecipe> _buildRecipes(
    BuildContext context,
    AppColors c,
    List<Track> starredSongs,
  ) {
    final l10n = context.l10n;
    final feed = widget.feed;
    final starredPick = _findAnyPick(const ['qp-starred']);
    final rewindPick = _findAnyPick(const ['qp-heavy-rotation', 'rewind']);
    final deepCutsPick = _findAnyPick(const [
      'qp-forgotten-favorites',
      'deep_cuts',
    ]);
    final freshPick = _findAnyPick(const [
      'qp-unplayed',
      'qp-recently-added',
      'fresh',
    ]);

    Track? favFeaturedTrack;
    for (final t in starredSongs) {
      if (trackCoverId(t).isNotEmpty) {
        favFeaturedTrack = t;
        break;
      }
    }
    favFeaturedTrack ??= starredSongs.isNotEmpty ? starredSongs.first : null;

    final String favCover;
    if (favFeaturedTrack != null) {
      favCover = trackCoverId(favFeaturedTrack);
    } else if (starredPick != null) {
      favCover = _pickCover(starredPick);
    } else if (feed.frequent.isNotEmpty) {
      favCover = _albumCover(feed.frequent);
    } else {
      favCover = _trackCover(feed.heroSongs);
    }

    final repeatAlbums = feed.frequent.isNotEmpty ? feed.frequent : feed.recent;
    final repeatCover = rewindPick != null
        ? _pickCover(rewindPick)
        : _albumCover(repeatAlbums);

    final forgottenCover = deepCutsPick != null
        ? _pickCover(deepCutsPick)
        : (feed.random.isNotEmpty
              ? _albumCover(feed.random)
              : _trackCover(feed.heroSongs));

    final newAlbums = feed.newest.isNotEmpty ? feed.newest : feed.recent;
    final newCover = freshPick != null
        ? _pickCover(freshPick)
        : _albumCover(newAlbums);

    return [
      _HomeMixRecipe(
        id: 'favorites_mix',
        title: l10n.brwMixFavoritesTitle,
        subtitle: starredSongs.isNotEmpty
            ? l10n.brwStarredTracksCount(starredSongs.length)
            : l10n.brwMixFavoritesSub,
        coverId: favCover,
        icon: LucideIcons.heart,
        tint: AppAccent.pink.color,
        loadTracks: () async {
          if (starredSongs.isNotEmpty) {
            final featured = favFeaturedTrack ?? starredSongs.first;
            final rest = [
              for (final t in starredSongs)
                if (t.id != featured.id) t,
            ]..shuffle(Random());
            final pool = capAndSpreadMixTracks(
              [featured, ...rest],
              maxPerAlbum: 3,
              maxPerArtist: 4,
              limit: 35,
            );
            return _pinTrackForCover(pool, favCover);
          }
          if (starredPick != null) {
            return _curatedPickTracks(starredPick, coverId: favCover);
          }
          if (feed.frequent.isNotEmpty) {
            final albumTracks = await _tracksFromAlbums(
              feed.frequent,
              pinnedCoverId: favCover,
            );
            if (!mounted) return const [];
            if (albumTracks.isNotEmpty) return albumTracks;
          }
          if (feed.heroSongs.isNotEmpty) {
            return _pinTrackForCover(
              dedupeMixTracks(feed.heroSongs, limit: 35),
              favCover,
            );
          }
          final client = ref.read(subsonicClientProvider);
          if (client == null) return const [];
          try {
            final starred = await client.getStarred2();
            if (starred.songs.isNotEmpty) {
              return capAndSpreadMixTracks(
                starred.songs,
                maxPerAlbum: 3,
                maxPerArtist: 4,
                limit: 35,
                rng: Random(),
              );
            }
          } catch (_) {}
          return capAndSpreadMixTracks(
            await client.getRandomSongs(size: 35),
            maxPerAlbum: 3,
            maxPerArtist: 4,
            limit: 35,
            rng: Random(),
          );
        },
      ),
      _HomeMixRecipe(
        id: 'on_repeat',
        title: l10n.brwMixOnRepeatTitle,
        subtitle: l10n.brwMixOnRepeatSub,
        coverId: repeatCover,
        icon: LucideIcons.repeat,
        tint: c.accent,
        loadTracks: () async {
          if (rewindPick != null) {
            return _curatedPickTracks(rewindPick, coverId: repeatCover);
          }
          final albumTracks = await _tracksFromAlbums(
            repeatAlbums,
            pinnedCoverId: repeatCover,
          );
          if (!mounted) return const [];
          if (albumTracks.isNotEmpty) return albumTracks;
          final client = ref.read(subsonicClientProvider);
          if (client == null) return const [];
          return capAndSpreadMixTracks(
            await client.getRandomSongs(size: 35),
            maxPerAlbum: 3,
            maxPerArtist: 4,
            limit: 35,
            rng: Random(),
          );
        },
      ),
      _HomeMixRecipe(
        id: 'forgotten_favorites',
        title: l10n.brwMixForgottenTitle,
        subtitle: l10n.brwMixForgottenSub,
        coverId: forgottenCover,
        icon: LucideIcons.sparkles,
        tint: AppAccent.purple.color,
        loadTracks: () async {
          if (deepCutsPick != null) {
            return _curatedPickTracks(deepCutsPick, coverId: forgottenCover);
          }
          if (feed.random.isNotEmpty) {
            final albumTracks = await _tracksFromAlbums(
              feed.random,
              pinnedCoverId: forgottenCover,
            );
            if (!mounted) return const [];
            if (albumTracks.isNotEmpty) {
              final sorted = List<Track>.of(albumTracks)
                ..sort((a, b) => a.playCount.compareTo(b.playCount));
              return _pinTrackForCover(sorted, forgottenCover);
            }
          }
          if (feed.heroSongs.isNotEmpty) {
            final sorted = List<Track>.of(feed.heroSongs)
              ..sort((a, b) => a.playCount.compareTo(b.playCount));
            return _pinTrackForCover(
              dedupeMixTracks(sorted, limit: 35),
              forgottenCover,
            );
          }
          final client = ref.read(subsonicClientProvider);
          if (client == null) return const [];
          final pool = await client.getRandomSongs(size: 40);
          pool.sort((a, b) => a.playCount.compareTo(b.playCount));
          return capAndSpreadMixTracks(
            pool,
            maxPerAlbum: 3,
            maxPerArtist: 4,
            limit: 35,
          );
        },
      ),
      _HomeMixRecipe(
        id: 'new_unplayed',
        title: l10n.brwMixNewUnplayedTitle,
        subtitle: l10n.brwMixNewUnplayedSub,
        coverId: newCover,
        icon: LucideIcons.disc3,
        tint: AppAccent.blue.color,
        loadTracks: () async {
          if (freshPick != null) {
            return _curatedPickTracks(freshPick, coverId: newCover);
          }
          final albumTracks = await _tracksFromAlbums(
            newAlbums,
            pinnedCoverId: newCover,
          );
          if (!mounted) return const [];
          if (albumTracks.isNotEmpty) {
            final sorted = List<Track>.of(albumTracks)
              ..sort((a, b) => a.playCount.compareTo(b.playCount));
            return _pinTrackForCover(sorted, newCover);
          }
          final client = ref.read(subsonicClientProvider);
          if (client == null) return const [];
          return capAndSpreadMixTracks(
            await client.getRandomSongs(size: 35),
            maxPerAlbum: 3,
            maxPerArtist: 4,
            limit: 35,
            rng: Random(),
          );
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final starredSongs = ref.watch(
      starredProvider.select(
        (a) => a.asData?.value.songs ?? const <Track>[],
      ),
    );
    final feed = widget.feed;
    final hasMixData =
        feed.heroSongs.isNotEmpty ||
        feed.recent.isNotEmpty ||
        feed.frequent.isNotEmpty ||
        feed.newest.isNotEmpty ||
        feed.random.isNotEmpty ||
        widget.quickPicks.isNotEmpty ||
        starredSongs.isNotEmpty;
    if (!hasMixData) return const SizedBox.shrink();

    final c = context.colors;
    final mixes = _buildRecipes(context, c, starredSongs);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceXl),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= AppLayoutClass.compactMax;
          final showPlayCircle = constraints.maxWidth >= 400;
          final gap = isWide ? AppTokens.spaceMd : AppTokens.spaceSm;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(
                title: context.l10n.brwMixesTitle,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.onRefresh != null) ...[
                      IconButton(
                        tooltip: context.l10n.commonRefresh,
                        visualDensity: VisualDensity.compact,
                        onPressed: widget.onRefresh,
                        icon: Icon(
                          LucideIcons.refreshCw,
                          size: 15,
                          color: c.dim,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    FilledButton.tonalIcon(
                      onPressed: () => _showQuickMixBuilder(context, ref),
                      icon: const Icon(LucideIcons.slidersHorizontal, size: 15),
                      label: Text(context.l10n.brwQuickMix),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _MixCompactTile(
                      mix: mixes[0],
                      showPlayCircle: showPlayCircle,
                      loading: _loadingMixId == mixes[0].id,
                      onPlay: () => unawaited(_playMix(mixes[0])),
                    ),
                  ),
                  SizedBox(width: gap),
                  Expanded(
                    child: _MixCompactTile(
                      mix: mixes[1],
                      showPlayCircle: showPlayCircle,
                      loading: _loadingMixId == mixes[1].id,
                      onPlay: () => unawaited(_playMix(mixes[1])),
                    ),
                  ),
                ],
              ),
              SizedBox(height: gap),
              Row(
                children: [
                  Expanded(
                    child: _MixCompactTile(
                      mix: mixes[2],
                      showPlayCircle: showPlayCircle,
                      loading: _loadingMixId == mixes[2].id,
                      onPlay: () => unawaited(_playMix(mixes[2])),
                    ),
                  ),
                  SizedBox(width: gap),
                  Expanded(
                    child: _MixCompactTile(
                      mix: mixes[3],
                      showPlayCircle: showPlayCircle,
                      loading: _loadingMixId == mixes[3].id,
                      onPlay: () => unawaited(_playMix(mixes[3])),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MixCompactTile extends StatelessWidget {
  const _MixCompactTile({
    required this.mix,
    required this.showPlayCircle,
    required this.loading,
    required this.onPlay,
  });

  final _HomeMixRecipe mix;
  final bool showPlayCircle;
  final bool loading;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 280;
        final isCompactTile = constraints.maxWidth < 190;
        final padH = isCompactTile ? 8.0 : (isWide ? 12.0 : 10.0);
        final padV = isWide ? 10.0 : 8.0;
        final artSize = isCompactTile ? 36.0 : (isWide ? 52.0 : 42.0);
        final gap = isCompactTile ? 6.0 : (isWide ? 12.0 : 8.0);
        final playSize = isWide ? 36.0 : 30.0;
        // Only show the trailing play circle when the tile's actual width
        // leaves comfortable room (>= 148dp) for the title & subtitle.
        const minTextWidth = 148.0;
        final canFitPlayCircle =
            showPlayCircle &&
            constraints.maxWidth >=
                (padH * 2 + artSize + gap + minTextWidth + 6 + playSize);

        return Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            onTap: onPlay,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.line),
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color.alphaBlend(
                      mix.tint.withValues(alpha: c.isLight ? 0.14 : 0.20),
                      c.elevated,
                    ),
                    c.elevated,
                  ],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: padH,
                  vertical: padV,
                ),
                child: Row(
                  children: [
                    CoverArtView(
                      coverIdOrUrl: mix.coverId,
                      size: artSize,
                      radius: AppTokens.radiusSm,
                      fallbackIcon: mix.icon,
                    ),
                    SizedBox(width: gap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            mix.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.text,
                              fontSize: isWide ? 14 : (isCompactTile ? 12.5 : 13),
                              letterSpacing: isCompactTile ? -0.2 : null,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            mix.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.dim,
                              fontSize: isWide ? 12 : 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canFitPlayCircle || loading) ...[
                      const SizedBox(width: 6),
                      Tooltip(
                        message: context.l10n.brwPlayItemTooltip(mix.title),
                        child: Container(
                          width: playSize,
                          height: playSize,
                          decoration: BoxDecoration(
                            color: mix.tint.withValues(
                              alpha: c.isLight ? 0.18 : 0.24,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: mix.tint.withValues(alpha: 0.45),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: loading
                              ? SizedBox(
                                  width: isWide ? 16 : 14,
                                  height: isWide ? 16 : 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: mix.tint,
                                  ),
                                )
                              : Icon(
                                  Icons.play_arrow_rounded,
                                  size: isWide ? 20 : 18,
                                  color: c.text,
                                ),
                        ),
                      ),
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

Future<void> _showQuickMixBuilder(BuildContext context, WidgetRef ref) async {
  final size = MediaQuery.sizeOf(context);
  final isCompact = size.width < AppLayoutClass.compactMax;
  if (isCompact) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.colors.elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
        ),
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: size.height * 0.88),
            child: const _QuickMixBuilderSheet(),
          ),
        ),
      ),
    );
  } else {
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: context.colors.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 460,
            maxHeight: size.height * 0.88,
          ),
          child: const _QuickMixBuilderSheet(),
        ),
      ),
    );
  }
}

class _QuickMixBuilderSheet extends ConsumerStatefulWidget {
  const _QuickMixBuilderSheet();

  @override
  ConsumerState<_QuickMixBuilderSheet> createState() =>
      _QuickMixBuilderSheetState();
}

class _QuickMixBuilderSheetState extends ConsumerState<_QuickMixBuilderSheet> {
  static const List<int> _trackCountOptions = [15, 25, 50, 100];

  final TextEditingController _genreCtrl = TextEditingController();
  final TextEditingController _fromYearCtrl = TextEditingController();
  final TextEditingController _toYearCtrl = TextEditingController();

  List<String> _serverGenres = const [];
  bool _loadingGenres = true;
  bool _favoritesOnly = false;
  int _trackCount = 25;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadGenres());
  }

  @override
  void dispose() {
    _genreCtrl.dispose();
    _fromYearCtrl.dispose();
    _toYearCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGenres() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    if (srv == null || client == null) {
      if (mounted) setState(() => _loadingGenres = false);
      return;
    }
    final cache = ref.read(serverCacheProvider);
    final cachedGenres = cache.get<List<String>>(srv.id, 'genres');
    if (cachedGenres != null) {
      if (mounted) {
        setState(() {
          _serverGenres = cachedGenres;
          _loadingGenres = false;
        });
      }
      return;
    }
    try {
      final env = await client.call('getGenres');
      final box = env['genres'] as Map<String, dynamic>? ?? const {};
      final raw = box['genre'] as List<dynamic>? ?? const [];
      final entries = <(String name, int count)>[];
      final seen = <String>{};
      for (final item in raw) {
        if (item is Map<String, dynamic>) {
          final name = (item['value'] ?? item['name'] ?? '').toString().trim();
          final count = (item['songCount'] as num?)?.toInt() ?? 0;
          if (name.isNotEmpty && seen.add(name.toLowerCase())) {
            entries.add((name, count));
          }
        }
      }
      entries.sort((a, b) => b.$2.compareTo(a.$2));
      final topGenres = [for (final e in entries.take(12)) e.$1];
      cache.set(srv.id, 'genres', topGenres, ttl: ServerCache.metadataTtl);
      if (!mounted) return;
      setState(() {
        _serverGenres = topGenres;
        _loadingGenres = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingGenres = false);
    }
  }

  Future<void> _playQuickMix() async {
    if (_submitting) return;
    final l10n = context.l10n;
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() => _error = l10n.brwNoActiveServerConnected);
      return;
    }
    final genre = _genreCtrl.text.trim();
    final fromYearText = _fromYearCtrl.text.trim();
    final toYearText = _toYearCtrl.text.trim();
    final fromYear = fromYearText.isEmpty ? null : int.tryParse(fromYearText);
    final toYear = toYearText.isEmpty ? null : int.tryParse(toYearText);

    if (fromYearText.isNotEmpty && fromYear == null) {
      setState(() => _error = l10n.brwInvalidStartYear);
      return;
    }
    if (toYearText.isNotEmpty && toYear == null) {
      setState(() => _error = l10n.brwInvalidEndYear);
      return;
    }
    if (fromYear != null && toYear != null && fromYear > toYear) {
      setState(() => _error = l10n.brwStartYearBeforeEndYear);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      List<Track> tracks;
      if (_favoritesOnly) {
        final starred = await client.getStarred2();
        final genreLower = genre.toLowerCase();
        tracks = starred.songs.where((t) {
          if (genreLower.isNotEmpty &&
              !t.genre.toLowerCase().contains(genreLower)) {
            return false;
          }
          if (fromYear != null && (t.year <= 0 || t.year < fromYear)) {
            return false;
          }
          if (toYear != null && (t.year <= 0 || t.year > toYear)) {
            return false;
          }
          return true;
        }).toList();
        tracks.shuffle();
        if (tracks.length > _trackCount) {
          tracks = tracks.sublist(0, _trackCount);
        }
      } else {
        final env = await client.call(
          'getRandomSongs',
          params: {
            'size': '$_trackCount',
            if (genre.isNotEmpty) 'genre': genre,
            if (fromYear != null) 'fromYear': '$fromYear',
            if (toYear != null) 'toYear': '$toYear',
          },
        );
        final box = env['randomSongs'] as Map<String, dynamic>? ?? const {};
        final raw = box['song'] as List<dynamic>? ?? const [];
        tracks = raw
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList();
      }

      if (!mounted) return;
      if (tracks.isEmpty) {
        setState(() {
          _submitting = false;
          _error = context.l10n.brwNoTracksMatchedFilters;
        });
        return;
      }

      await ref
          .read(playbackControllerProvider)
          .playTracks(tracks, startIndex: 0);
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = context.l10n.brwFailedBuildMix(e.toString());
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final selectedGenre = _genreCtrl.text.trim().toLowerCase();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceMd,
            AppTokens.spaceLg,
            AppTokens.spaceSm,
          ),
          child: Row(
            children: [
              Icon(LucideIcons.slidersHorizontal, size: 18, color: c.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.brwQuickMixBuilder,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.commonClose,
                visualDensity: VisualDensity.compact,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(LucideIcons.x, size: 18, color: c.dim),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              AppTokens.spaceSm,
              AppTokens.spaceLg,
              AppTokens.spaceMd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.brwGenreOptional,
                  style: TextStyle(
                    color: c.dim,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _genreCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l10n.brwAnyGenreHint,
                    filled: true,
                    fillColor: c.card,
                    suffixIcon: _genreCtrl.text.isNotEmpty
                        ? IconButton(
                            tooltip: l10n.brwClearGenre,
                            onPressed: () {
                              _genreCtrl.clear();
                              setState(() {});
                            },
                            icon: Icon(LucideIcons.x, size: 15, color: c.dim),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      borderSide: BorderSide(color: c.line),
                    ),
                  ),
                ),
                if (!_loadingGenres && _serverGenres.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final g in _serverGenres)
                        ChoiceChip(
                          label: Text(g, style: const TextStyle(fontSize: 12)),
                          visualDensity: VisualDensity.compact,
                          selected: selectedGenre == g.toLowerCase(),
                          onSelected: (sel) {
                            setState(() {
                              _genreCtrl.text = sel ? g : '';
                            });
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppTokens.spaceMd),
                Text(
                  l10n.brwYearRangeOptional,
                  style: TextStyle(
                    color: c.dim,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _fromYearCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          isDense: true,
                          counterText: '',
                          hintText: l10n.brwFromYear,
                          filled: true,
                          fillColor: c.card,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm,
                            ),
                            borderSide: BorderSide(color: c.line),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text('–', style: TextStyle(color: c.dim)),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _toYearCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: InputDecoration(
                          isDense: true,
                          counterText: '',
                          hintText: l10n.brwToYear,
                          filled: true,
                          fillColor: c.card,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusSm,
                            ),
                            borderSide: BorderSide(color: c.line),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceSm),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.brwFavoritesOnly),
                  subtitle: Text(
                    l10n.brwFavoritesOnlySub,
                    style: TextStyle(color: c.dim, fontSize: 12),
                  ),
                  value: _favoritesOnly,
                  onChanged: (v) => setState(() => _favoritesOnly = v),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                Text(
                  l10n.brwTrackCountLabel,
                  style: TextStyle(
                    color: c.dim,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final count in _trackCountOptions)
                      ChoiceChip(
                        label: Text(l10n.trackCountLabel(count)),
                        selected: _trackCount == count,
                        onSelected: (_) => setState(() => _trackCount = count),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Divider(color: c.line, height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceMd,
            AppTokens.spaceLg,
            AppTokens.spaceLg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(color: c.err, fontSize: 12.5),
                ),
                const SizedBox(height: AppTokens.spaceSm),
              ],
              FilledButton.icon(
                onPressed: _submitting ? null : () => unawaited(_playQuickMix()),
                icon: _submitting
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.onAccent,
                        ),
                      )
                    : const Icon(Icons.play_arrow_rounded, size: 20),
                label: Text(_submitting ? l10n.brwBuildingMix : l10n.brwPlayMix),
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
