import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/mix/mix_engine.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../player/player_widgets.dart';

/// Home screen: single vertically scrollable page of horizontal rows.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String _lastHeroCoverKey = '';

  void _syncHeroAmbienceByCoverId(String coverId, ServerConfig? srv) {
    if (coverId.isEmpty || srv == null) return;
    final key = '${srv.id}:$coverId';
    if (key == _lastHeroCoverKey) return;
    _lastHeroCoverKey = key;

    final uri = buildCoverArtUri(srv, coverId, size: 128);
    if (uri == null) return;
    unawaited(
      ref
          .read(ambienceExtractorProvider)
          .extract(
            key,
            NetworkImage(uri.toString()),
            imageUrl: uri.toString(),
          )
          .then((palette) {
            if (mounted && palette != null) {
              ref.read(ambiencePaletteProvider.notifier).setPalette(palette);
            }
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final feedAsync = ref.watch(homeFeedProvider);

    if (srv == null) {
      return Center(
        child: FilledButton.icon(
          onPressed: () => context.push('/auth'),
          icon: const Icon(LucideIcons.server, size: 18),
          label: const Text('Choose a server'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.read(serverCacheProvider).invalidate(srv.id, 'homeFeed');
        ref.invalidate(homeFeedProvider);
      },
      child: feedAsync.when(
        loading: () => ListView(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          children: const [
            SectionHeader(title: 'Recently played'),
            SkeletonCardRow(),
            SizedBox(height: AppTokens.spaceLg),
            SectionHeader(title: 'Newly added'),
            SkeletonCardRow(),
            SizedBox(height: AppTokens.spaceLg),
            SectionHeader(title: 'Most played'),
            SkeletonCardRow(),
          ],
        ),
        error: (err, _) => NetworkErrorView(
          message: err.toString(),
          onRetry: () {
            ref.read(serverCacheProvider).invalidate(srv.id, 'homeFeed');
            ref.invalidate(homeFeedProvider);
          },
          onBrowseDownloads: () => context.go('/downloads'),
        ),
        data: (feed) {
          final width = MediaQuery.sizeOf(context).width;
          final isWide = width >= AppLayoutClass.compactMax;
          final cardSize = responsiveCardSize(width);
          final hPad = isWide ? AppTokens.spaceXl : AppTokens.spaceMd;
          final heroAlbum = feed.heroAlbum;
          if (feed.heroSongs.isNotEmpty) {
            final t = feed.heroSongs.first;
            final cid = t.coverArt.isNotEmpty
                ? t.coverArt
                : (t.albumId.isNotEmpty ? 'al-${t.albumId}' : t.id);
            _syncHeroAmbienceByCoverId(cid, srv);
          } else if (heroAlbum != null) {
            final cid = heroAlbum.coverArt.isNotEmpty
                ? heroAlbum.coverArt
                : heroAlbum.id;
            _syncHeroAmbienceByCoverId(cid, srv);
          }
          final quickPicks = ref.watch(quickPicksProvider).asData?.value ?? const [];

          void refreshFeed() {
            ref.read(serverCacheProvider).invalidate(srv.id, 'homeFeed');
            ref.invalidate(homeFeedProvider);
          }

          return ListView(
            scrollCacheExtent: const ScrollCacheExtent.pixels(640),
            padding: EdgeInsets.symmetric(
              horizontal: hPad,
              vertical: AppTokens.spaceLg,
            ),
            children: [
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
              if (quickPicks.isNotEmpty) ...[
                _QuickPicksSection(
                  picks: quickPicks,
                  cardSize: cardSize,
                  onRefresh: () => ref.invalidate(quickPicksProvider),
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.recent.isNotEmpty) ...[
                _AlbumRowSection(
                  title: 'Recently played',
                  albums: feed.recent,
                  cardSize: cardSize,
                  onRefresh: refreshFeed,
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.frequent.isNotEmpty) ...[
                _AlbumRowSection(
                  title: 'Most played',
                  albums: feed.frequent,
                  cardSize: cardSize,
                  onRefresh: refreshFeed,
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.newest.isNotEmpty) ...[
                _AlbumRowSection(
                  title: 'Newly added',
                  albums: feed.newest,
                  cardSize: cardSize,
                  onRefresh: refreshFeed,
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.random.isNotEmpty) ...[
                _AlbumRowSection(
                  title: 'Random picks',
                  albums: feed.random,
                  cardSize: cardSize,
                  onRefresh: refreshFeed,
                ),
                const SizedBox(height: AppTokens.spaceXl),
              ],
              if (feed.playlists.isNotEmpty) ...[
                _HorizontalCarouselSection(
                  title: 'Playlists',
                  itemCount: feed.playlists.length,
                  height: cardSize + 54,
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
                          onTap: () => context.push('/playlist/${pl.id}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CoverArtView(
                                coverIdOrUrl: pl.displayCoverArt,
                                size: cardSize,
                                fallbackIcon: LucideIcons.listMusic,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                pl.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.text,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${pl.songCount} tracks',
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
                    child: Text(
                      'No library items returned by server yet.',
                      style: TextStyle(color: c.dim),
                    ),
                  ),
                ),
            ],
          );
        },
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
  Timer? _autoTimer;
  int _index = 0;
  bool _tickersEnabled = true;

  int get _slideCount => widget.songs.isNotEmpty
      ? widget.songs.length
      : (widget.fallbackAlbum != null ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _restartAutoScroll();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled;
    if (enabled != _tickersEnabled) {
      _tickersEnabled = enabled;
      if (enabled) {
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
    if (_slideCount <= 1 || !_tickersEnabled) return;
    _autoTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageCtrl.hasClients || _slideCount <= 1) return;
      final next = (_index + 1) % _slideCount;
      unawaited(
        _pageCtrl.animateToPage(
          next,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        ),
      );
    });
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
    final isWide = MediaQuery.sizeOf(context).width >= AppLayoutClass.compactMax;
    final count = _slideCount;
    if (count == 0) return const SizedBox.shrink();
    final bannerHeight = isWide ? 228.0 : 194.0;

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
                          : (t.albumId.isNotEmpty ? 'al-${t.albumId}' : t.id);
                      widget.onActiveCoverChanged?.call(cid);
                    }
                  },
                  itemBuilder: (context, idx) {
                    if (widget.songs.isNotEmpty) {
                      return _HeroSongSlide(track: widget.songs[idx], isWide: isWide);
                    }
                    return _HeroAlbumSlide(
                      album: widget.fallbackAlbum!,
                      isWide: isWide,
                    );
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
                        tooltip: 'Refresh featured picks',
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
                          tooltip: 'Previous slide',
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
                          tooltip: 'Next slide',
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
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                GestureDetector(
                  onTap: () => _goToPage(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 20 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: i == _index
                          ? c.accent
                          : c.dim.withValues(alpha: 0.35),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _HeroSongSlide extends ConsumerWidget {
  const _HeroSongSlide({required this.track, required this.isWide});

  final Track track;
  final bool isWide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final coverId = track.coverArt.isNotEmpty
        ? track.coverArt
        : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : track.id);

    Future<void> startMix({required bool shuffle}) async {
      final client = ref.read(subsonicClientProvider);
      List<Track> sim = const [];
      if (client != null) {
        try {
          sim = await client.getSimilarSongs2(track.id, count: 20);
        } catch (_) {}
      }
      final rest = sim.where((t) => t.id != track.id).toList();
      if (shuffle) rest.shuffle();
      await ref.read(playbackControllerProvider).playTracks([track, ...rest]);
    }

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
            ? () => context.push('/album/${track.albumId}')
            : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: c.line),
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              LayoutBuilder(
                builder: (context, box) => FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: CoverArtView(
                    coverIdOrUrl: coverId,
                    size: box.maxWidth,
                    radius: 0,
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.84),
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
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (isWide) ...[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(AppTokens.radiusMd),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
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
                    ],
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.accent.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: c.accent.withValues(alpha: 0.55),
                              ),
                            ),
                            child: Text(
                              'FEATURED PICK',
                              style: TextStyle(
                                fontSize: 10,
                                letterSpacing: 0.9,
                                fontWeight: FontWeight.w700,
                                color: c.accent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          MarqueeText(
                            track.title,
                            style: (isWide
                                    ? Theme.of(context).textTheme.headlineMedium
                                    : Theme.of(context).textTheme.titleLarge)
                                ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            track.album.isNotEmpty
                                ? '${track.formattedArtist} · ${track.album}'
                                : track.formattedArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.80),
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTokens.spaceMd),
                    IconButton(
                      tooltip: 'Play instant mix',
                      onPressed: () => unawaited(startMix(shuffle: false)),
                      style: IconButton.styleFrom(
                        backgroundColor: c.accent,
                        foregroundColor: c.onAccent,
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 28),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Shuffle instant mix',
                      onPressed: () => unawaited(startMix(shuffle: true)),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(44, 44),
                      ),
                      icon: const Icon(LucideIcons.shuffle, size: 19),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroAlbumSlide extends ConsumerWidget {
  const _HeroAlbumSlide({required this.album, required this.isWide});

  final Album album;
  final bool isWide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final coverSize = isWide ? 124.0 : 88.0;
    final coverId = album.coverArt.isNotEmpty ? album.coverArt : album.id;

    Future<void> playAlbum({required bool shuffle}) async {
      final b = await ref.read(albumDetailProvider(album.id).future);
      if (b.album.songs.isNotEmpty) {
        await ref
            .read(playbackControllerProvider)
            .playTracks(b.album.songs, shuffle: shuffle);
      }
    }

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
          onTap: () => context.push('/album/${album.id}'),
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
                        'JUMP BACK IN',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.0,
                          fontWeight: FontWeight.w700,
                          color: c.accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        album.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: isWide
                            ? Theme.of(context).textTheme.headlineMedium
                            : Theme.of(context).textTheme.titleLarge,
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
                    label: const Text('Play'),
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
                    label: const Text('Shuffle'),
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
                    tooltip: 'Play album',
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: widget.title,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onRefresh != null)
                IconButton(
                  tooltip: 'Refresh ${widget.title}',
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
              IconButton(
                tooltip: 'Scroll left',
                visualDensity: VisualDensity.compact,
                onPressed: _canLeft ? () => _scrollBy(-1) : null,
                icon: Icon(
                  LucideIcons.chevronLeft,
                  size: 18,
                  color: _canLeft ? c.text : c.faint.withValues(alpha: 0.45),
                ),
              ),
              IconButton(
                tooltip: 'Scroll right',
                visualDensity: VisualDensity.compact,
                onPressed: _canRight ? () => _scrollBy(1) : null,
                icon: Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: _canRight ? c.text : c.faint.withValues(alpha: 0.45),
                ),
              ),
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
      height: cardSize + 54,
      onRefresh: onRefresh,
      itemBuilder: (context, idx) {
        final alb = albums[idx];
        return AlbumCard(
          album: alb,
          coverSize: cardSize,
          onTap: () => context.push('/album/${alb.id}'),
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
    return _HorizontalCarouselSection(
      title: 'Quick picks',
      itemCount: picks.length,
      height: cardSize + 54,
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
                  onStartRadio: () => unawaited(
                    ref.read(playbackControllerProvider).startRadio(
                          pick.seedTrack,
                          fallbackPool: pick.heuristicPool,
                        ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  pick.title,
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
                  pick.subtitle,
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
              right: 8,
              bottom: 8,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onStartRadio,
                child: Tooltip(
                  message: 'Start radio',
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
                    child: Icon(LucideIcons.radio, size: 17, color: c.onAccent),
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
