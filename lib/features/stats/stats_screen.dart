import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/cache/server_cache.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../player/player_widgets.dart';
import '../playlists/playlist_dialogs.dart';
import 'listening_history_screen.dart';

enum StatsSection {
  overview('Overview'),
  history('History'),
  activity('Live Activity');

  const StatsSection(this.label);
  final String label;

  static StatsSection fromId(String? raw) => values.firstWhere(
    (s) => s.name == raw,
    orElse: () => StatsSection.overview,
  );
}

enum _StatsRange {
  d7('7d', '7D', 'Last 7 days'),
  d30('30d', '30D', 'Last 30 days'),
  d90('90d', '90D', 'Last 90 days'),
  y1('1y', '1Y', 'Last year'),
  all('all', 'All', 'All time');

  const _StatsRange(this.wire, this.pill, this.description);
  final String wire;
  final String pill;
  final String description;
}

/// Listening Stats / Recap screen backed by `/rest/onzoku/stats`,
/// with integrated tabs for Listening History and Live Server Activity.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key, this.initialSection = StatsSection.overview});

  final StatsSection initialSection;

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  late StatsSection _section = widget.initialSection;
  _StatsRange _range = _StatsRange.d30;
  bool _loading = true;
  ListeningStats? _stats;
  String? _error;
  bool _unsupported = false;
  int _sectionRefreshNonce = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    if (srv == null || client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No active server connected.';
          _unsupported = false;
        });
      }
      return;
    }
    final targetRange = _range;
    final cache = ref.read(serverCacheProvider);
    final cacheKey = 'stats::${targetRange.wire}';
    if (!forceRefresh) {
      final cached = cache.get<ListeningStats>(srv.id, cacheKey);
      if (cached != null) {
        if (mounted) {
          setState(() {
            _stats = cached;
            _loading = false;
            _error = null;
            _unsupported = false;
          });
        }
        return;
      }
    }
    setState(() {
      _loading = true;
      _error = null;
      _unsupported = false;
    });
    try {
      final stats = await client.getStats(range: targetRange.wire, limit: 10);
      cache.set(srv.id, cacheKey, stats, ttl: ServerCache.statsTtl);
      if (!mounted || targetRange != _range) return;
      setState(() {
        _stats = stats;
        _loading = false;
      });
    } on SubsonicException catch (e) {
      if (!mounted || targetRange != _range) return;
      final lower = e.message.toLowerCase();
      final isUnsupported =
          e.code == 404 ||
          e.code == 405 ||
          e.code == 501 ||
          e.code == 30 ||
          lower.contains('not found') ||
          lower.contains('unsupported') ||
          lower.contains('not implemented') ||
          lower.contains('404');
      setState(() {
        _loading = false;
        _unsupported = isUnsupported;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted || targetRange != _range) return;
      setState(() {
        _loading = false;
        _unsupported = false;
        _error = e.toString();
      });
    }
  }

  void _selectRange(_StatsRange next) {
    if (next == _range) return;
    setState(() => _range = next);
    unawaited(_load());
  }

  List<Track> _toTracks(List<StatsTrack> raw) => [
    for (final st in raw)
      if (st.id.isNotEmpty)
        Track(
          id: st.id,
          title: st.title,
          artist: st.artist,
          album: st.album,
          duration: st.durationSec,
          coverArt: st.coverArt.isNotEmpty ? st.coverArt : st.id,
          playCount: st.playCount,
        ),
  ];

  Future<void> _playStatsTrackAt(List<StatsTrack> raw, int rawIndex) async {
    final target = raw[rawIndex];
    if (target.id.isEmpty) return;
    final tracks = _toTracks(raw);
    if (tracks.isEmpty) return;
    final mappedIndex = tracks.indexWhere((t) => t.id == target.id);
    await ref.read(playbackControllerProvider).playTracks(
      tracks,
      startIndex: mappedIndex < 0 ? 0 : mappedIndex,
    );
  }

  String _formatHours(int totalSec) {
    if (totalSec <= 0) return '0h';
    final hours = totalSec / 3600.0;
    if (hours < 1) {
      final mins = (totalSec / 60).round();
      return '${mins}m';
    }
    return hours >= 100
        ? '${hours.round()}h'
        : '${hours.toStringAsFixed(1)}h';
  }

  String _formatDurationShort(int totalSec) {
    if (totalSec <= 0) return '';
    final mins = (totalSec / 60).round();
    if (mins < 60) return '${mins}m';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final hPad = isWide ? AppTokens.spaceXl : AppTokens.spaceMd;

    return RefreshIndicator(
      onRefresh: () async {
        if (_section == StatsSection.overview) {
          await _load(forceRefresh: true);
        } else {
          setState(() => _sectionRefreshNonce++);
        }
      },
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: hPad,
          vertical: AppTokens.spaceLg,
        ),
        children: [
          Row(
            children: [
              if (GoRouter.maybeOf(context)?.canPop() ?? false) ...[
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => context.pop(),
                  icon: const Icon(LucideIcons.chevronLeft, size: 22),
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Listening Stats',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      switch (_section) {
                        StatsSection.overview => _range.description,
                        StatsSection.history => 'Recent scrobbles in chronological order',
                        StatsSection.activity => 'Currently playing across this server',
                      },
                      style: TextStyle(color: c.dim, fontSize: 13),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh stats',
                onPressed: (_section == StatsSection.overview && _loading)
                    ? null
                    : () {
                        if (_section == StatsSection.overview) {
                          unawaited(_load(forceRefresh: true));
                        } else {
                          setState(() => _sectionRefreshNonce++);
                        }
                      },
                icon: const Icon(LucideIcons.refreshCw, size: 18),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sec in StatsSection.values)
                ChoiceChip(
                  avatar: Icon(
                    switch (sec) {
                      StatsSection.overview => LucideIcons.chartColumn,
                      StatsSection.history => LucideIcons.history,
                      StatsSection.activity => LucideIcons.radio,
                    },
                    size: 14,
                    color: _section == sec ? c.accent : c.dim,
                  ),
                  label: Text(sec.label),
                  selected: _section == sec,
                  onSelected: (_) {
                    if (_section != sec) {
                      setState(() => _section = sec);
                    }
                  },
                ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
          if (_section == StatsSection.history)
            ListeningHistoryView(
              key: ValueKey('embedded-history-$_sectionRefreshNonce'),
              embedded: true,
            )
          else if (_section == StatsSection.activity)
            LiveActivityView(
              key: ValueKey('embedded-activity-$_sectionRefreshNonce'),
              embedded: true,
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in _StatsRange.values)
                  ChoiceChip(
                    label: Text(r.pill),
                    selected: _range == r,
                    onSelected: (_) => _selectRange(r),
                  ),
              ],
            ),
            const SizedBox(height: AppTokens.spaceLg),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 64),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_unsupported)
              _UnsupportedStatsCard(onRetry: _load)
            else if (_error != null)
              NetworkErrorView(
                message: _error!,
                onRetry: _load,
                onBrowseDownloads: () => context.go('/downloads'),
              )
            else if (_stats == null ||
                (_stats!.totalPlays == 0 &&
                    _stats!.topArtists.isEmpty &&
                    _stats!.topAlbums.isEmpty &&
                    _stats!.topTracks.isEmpty))
              _EmptyStatsCard(rangeLabel: _range.description)
            else
              _buildStatsBody(context, _stats!, isWide),
          ],
        ],
      ),
    );
  }

  Widget _buildStatsBody(
    BuildContext context,
    ListeningStats stats,
    bool isWide,
  ) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 680 ? 4 : 2;
            const gap = AppTokens.spaceMd;
            final itemWidth =
                (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _KpiCard(
                  width: itemWidth,
                  icon: LucideIcons.clock,
                  label: 'Hours Listened',
                  value: _formatHours(stats.totalDurationSec),
                  accent: c.accent,
                ),
                _KpiCard(
                  width: itemWidth,
                  icon: LucideIcons.play,
                  label: 'Total Plays',
                  value: '${stats.totalPlays}',
                  accent: c.ok,
                ),
                _KpiCard(
                  width: itemWidth,
                  icon: LucideIcons.micVocal,
                  label: 'Unique Artists',
                  value: '${stats.uniqueArtists}',
                  accent: c.warn,
                ),
                _KpiCard(
                  width: itemWidth,
                  icon: LucideIcons.disc3,
                  label: 'Unique Albums',
                  value: '${stats.uniqueAlbums}',
                  accent: c.accent,
                ),
              ],
            );
          },
        ),
        if (stats.topArtists.isNotEmpty) ...[
          const SizedBox(height: AppTokens.spaceXl),
          const SectionHeader(title: 'Top Artists'),
          const SizedBox(height: AppTokens.spaceSm),
          _StatsPanel(
            children: [
              for (var i = 0; i < stats.topArtists.length; i++)
                _RankedItemTile(
                  rank: i + 1,
                  coverArt: stats.topArtists[i].coverArt,
                  title: stats.topArtists[i].name,
                  subtitle: _formatDurationShort(stats.topArtists[i].durationSec),
                  trailing: '${stats.topArtists[i].playCount} plays',
                  circular: true,
                  onTap: stats.topArtists[i].id.isNotEmpty
                      ? () => context.push('/artist/${stats.topArtists[i].id}')
                      : null,
                  onContextMenu: stats.topArtists[i].id.isNotEmpty
                      ? (pos) => showArtistContextMenu(
                          context,
                          ref,
                          Artist(
                            id: stats.topArtists[i].id,
                            name: stats.topArtists[i].name,
                            coverArt: stats.topArtists[i].coverArt,
                          ),
                          pos,
                        )
                      : null,
                ),
            ],
          ),
        ],
        if (stats.topAlbums.isNotEmpty) ...[
          const SizedBox(height: AppTokens.spaceXl),
          const SectionHeader(title: 'Top Albums'),
          const SizedBox(height: AppTokens.spaceSm),
          _StatsPanel(
            children: [
              for (var i = 0; i < stats.topAlbums.length; i++)
                _RankedItemTile(
                  rank: i + 1,
                  coverArt: stats.topAlbums[i].coverArt.isNotEmpty
                      ? stats.topAlbums[i].coverArt
                      : stats.topAlbums[i].id,
                  title: stats.topAlbums[i].name,
                  subtitle: stats.topAlbums[i].artist,
                  trailing: '${stats.topAlbums[i].playCount} plays',
                  onTap: stats.topAlbums[i].id.isNotEmpty
                      ? () => context.push('/album/${stats.topAlbums[i].id}')
                      : null,
                  onContextMenu: stats.topAlbums[i].id.isNotEmpty
                      ? (pos) => showAlbumContextMenu(
                          context,
                          ref,
                          Album(
                            id: stats.topAlbums[i].id,
                            name: stats.topAlbums[i].name,
                            artist: stats.topAlbums[i].artist,
                            coverArt: stats.topAlbums[i].coverArt.isNotEmpty
                                ? stats.topAlbums[i].coverArt
                                : stats.topAlbums[i].id,
                            playCount: stats.topAlbums[i].playCount,
                          ),
                          pos,
                        )
                      : null,
                ),
            ],
          ),
        ],
        if (stats.topTracks.isNotEmpty) ...[
          const SizedBox(height: AppTokens.spaceXl),
          Builder(
            builder: (context) {
              final topTracks = _toTracks(stats.topTracks);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(
                    title: 'Top Tracks',
                    trailing: topTracks.isEmpty
                        ? null
                        : OutlinedButton.icon(
                            onPressed: () => showCreatePlaylistDialog(
                              context,
                              ref,
                              initialSongIds: [for (final t in topTracks) t.id],
                            ),
                            icon: const Icon(LucideIcons.listPlus, size: 15),
                            label: const Text('Save Top Tracks as Playlist'),
                          ),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  _StatsPanel(
                    children: [
                      for (var i = 0; i < stats.topTracks.length; i++)
                        _RankedItemTile(
                          rank: i + 1,
                          coverArt: stats.topTracks[i].coverArt.isNotEmpty
                              ? stats.topTracks[i].coverArt
                              : stats.topTracks[i].id,
                          title: stats.topTracks[i].title,
                          subtitle: stats.topTracks[i].album.isNotEmpty
                              ? '${stats.topTracks[i].artist} · ${stats.topTracks[i].album}'
                              : stats.topTracks[i].artist,
                          trailing: '${stats.topTracks[i].playCount} plays',
                          showPlayIcon: true,
                          onTap: stats.topTracks[i].id.isNotEmpty
                              ? () => unawaited(
                                  _playStatsTrackAt(stats.topTracks, i),
                                )
                              : null,
                          onContextMenu: stats.topTracks[i].id.isNotEmpty
                              ? (pos) {
                                  final trackIdx = topTracks.indexWhere(
                                    (t) => t.id == stats.topTracks[i].id,
                                  );
                                  if (trackIdx < 0) return;
                                  unawaited(
                                    showTrackContextMenuAt(
                                      context: context,
                                      ref: ref,
                                      track: topTracks[trackIdx],
                                      globalPos: pos,
                                      trackList: topTracks,
                                      listIndex: trackIdx,
                                    ),
                                  );
                                }
                              : null,
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
        if (stats.topGenres.isNotEmpty) ...[
          const SizedBox(height: AppTokens.spaceXl),
          const SectionHeader(title: 'Top Genres'),
          const SizedBox(height: AppTokens.spaceSm),
          _GenreBreakdownCard(genres: stats.topGenres),
        ],
        const SizedBox(height: AppTokens.space2xl),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(AppTokens.spaceMd),
        decoration: BoxDecoration(
          color: c.elevated,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          border: Border.all(color: c.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.dim,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, color: c.line),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _RankedItemTile extends StatelessWidget {
  const _RankedItemTile({
    required this.rank,
    required this.coverArt,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.circular = false,
    this.showPlayIcon = false,
    this.onTap,
    this.onContextMenu,
  });

  final int rank;
  final String coverArt;
  final String title;
  final String subtitle;
  final String trailing;
  final bool circular;
  final bool showPlayIcon;
  final VoidCallback? onTap;
  final ValueChanged<Offset>? onContextMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: onContextMenu != null
          ? (d) => onContextMenu!(d.globalPosition)
          : null,
      onLongPressStart: onContextMenu != null
          ? (d) => onContextMenu!(d.globalPosition)
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: 10,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '$rank',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: rank <= 3 ? c.accent : c.dim,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              CoverArtView(
                coverIdOrUrl: coverArt,
                size: CoverSizes.row,
                radius: circular ? CoverSizes.row / 2 : AppTokens.radiusSm,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.dim, fontSize: 12.5),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                trailing,
                style: TextStyle(
                  color: c.dim,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (showPlayIcon && onTap != null) ...[
                const SizedBox(width: 6),
                Icon(Icons.play_arrow_rounded, size: 18, color: c.accent),
              ],
              if (onContextMenu != null)
                Builder(
                  builder: (btnCtx) => IconButton(
                    tooltip: 'More options',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: () {
                      final box = btnCtx.findRenderObject() as RenderBox?;
                      final pos = box != null
                          ? box.localToGlobal(box.size.center(Offset.zero))
                          : Offset.zero;
                      onContextMenu!(pos);
                    },
                    icon: Icon(
                      LucideIcons.ellipsisVertical,
                      size: 15,
                      color: c.dim,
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

class _GenreBreakdownCard extends StatelessWidget {
  const _GenreBreakdownCard({required this.genres});

  final List<StatsGenre> genres;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final maxCount = genres.fold<int>(
      1,
      (prev, g) => g.playCount > prev ? g.playCount : prev,
    );
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < genres.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    genres[i].genre.isNotEmpty ? genres[i].genre : 'Unknown',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${genres[i].playCount} plays',
                  style: TextStyle(
                    color: c.dim,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (genres[i].playCount / maxCount).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: c.line.withValues(alpha: 0.45),
                valueColor: AlwaysStoppedAnimation<Color>(c.accent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UnsupportedStatsCard extends StatelessWidget {
  const _UnsupportedStatsCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.chartColumn, size: 36, color: c.dim),
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            'Listening Stats unavailable on this server',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your current Subsonic server does not expose /rest/onzoku/stats. Connect to an Onzoku server to view your listening recap.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.dim, fontSize: 13),
          ),
          const SizedBox(height: AppTokens.spaceMd),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 15),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _EmptyStatsCard extends StatelessWidget {
  const _EmptyStatsCard({required this.rangeLabel});

  final String rangeLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceXl),
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: c.line),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.headphones, size: 36, color: c.dim),
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            'No listening history for $rangeLabel',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Play some tracks and come back to see your top artists, albums, tracks, and genres.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.dim, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
