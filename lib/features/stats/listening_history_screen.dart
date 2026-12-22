import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../player/player_widgets.dart';

/// Formats a timestamp into a human-friendly relative label such as
/// `"Just now"`, `"5m ago"`, `"2h ago"`, `"Yesterday 14:20"`, or `"Mar 12, 14:20"`.
String formatRelativeTimestamp(
  DateTime? timestamp, {
  DateTime? now,
  AppLocalizations? l10n,
}) {
  if (timestamp == null) return '';
  final local = timestamp.toLocal();
  final refNow = (now ?? DateTime.now()).toLocal();
  final diff = refNow.difference(local);

  if (diff.isNegative) {
    return _formatDateTimeShort(local, refNow);
  }
  if (diff.inSeconds < 45) {
    return l10n?.miscTimeJustNow ?? 'Just now';
  }
  if (diff.inMinutes < 60) {
    return l10n?.miscTimeMinutesAgo(diff.inMinutes) ?? '${diff.inMinutes}m ago';
  }
  if (diff.inHours < 24 &&
      local.year == refNow.year &&
      local.month == refNow.month &&
      local.day == refNow.day) {
    return l10n?.miscTimeHoursAgo(diff.inHours) ?? '${diff.inHours}h ago';
  }
  final todayStart = DateTime(refNow.year, refNow.month, refNow.day);
  final yesterdayStart = todayStart.subtract(const Duration(days: 1));
  if (!local.isBefore(yesterdayStart) && local.isBefore(todayStart)) {
    final time = '${_pad2(local.hour)}:${_pad2(local.minute)}';
    return l10n?.miscTimeYesterdayAt(time) ?? 'Yesterday $time';
  }
  return _formatDateTimeShort(local, refNow);
}

String _pad2(int n) => n < 10 ? '0$n' : '$n';

String _formatDateTimeShort(DateTime local, DateTime refNow) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final month = months[(local.month - 1).clamp(0, 11)];
  final time = '${_pad2(local.hour)}:${_pad2(local.minute)}';
  if (local.year != refNow.year) {
    return '$month ${local.day}, ${local.year}';
  }
  return '$month ${local.day}, $time';
}

/// Standalone route screen (`/history`) for chronological Listening History.
class ListeningHistoryScreen extends StatelessWidget {
  const ListeningHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ListeningHistoryView(embedded: false);
  }
}

/// Standalone route screen (`/activity`) for Live Server Activity.
class LiveActivityScreen extends StatelessWidget {
  const LiveActivityScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LiveActivityView(embedded: false);
  }
}

/// Chronological Listening History view backed by `getScrobbles.view`.
class ListeningHistoryView extends ConsumerStatefulWidget {
  const ListeningHistoryView({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<ListeningHistoryView> createState() =>
      _ListeningHistoryViewState();
}

class _ListeningHistoryViewState extends ConsumerState<ListeningHistoryView> {
  static const int _pageSize = 50;

  final List<ScrobbleEntry> _entries = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  bool _noActiveServer = false;
  bool _unsupported = false;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load(reset: true));
  }

  Future<void> _load({required bool reset}) async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
          _error = null;
          _noActiveServer = true;
          _unsupported = false;
        });
      }
      return;
    }

    if (!reset && (_loadingMore || !_hasMore)) return;

    final epoch = reset ? ++_epoch : _epoch;
    final offset = reset ? 0 : _entries.length;
    setState(() {
      if (reset) {
        _loading = _entries.isEmpty;
        _error = null;
        _noActiveServer = false;
        _unsupported = false;
      } else {
        _loadingMore = true;
      }
    });

    try {
      final page = await client.getScrobbles(
        count: _pageSize,
        offset: offset,
      );
      if (!mounted || epoch != _epoch) return;
      setState(() {
        if (reset) {
          _entries
            ..clear()
            ..addAll(page);
        } else {
          _entries.addAll(page);
        }
        _hasMore = page.length >= _pageSize;
        _loading = false;
        _loadingMore = false;
        _error = null;
        _unsupported = false;
      });
    } on SubsonicException catch (e) {
      if (!mounted || epoch != _epoch) return;
      final lower = e.message.toLowerCase();
      final isUnsupported =
          e.code == 404 ||
          e.code == 405 ||
          e.code == 501 ||
          e.code == 30 ||
          lower.contains('not found') ||
          lower.contains('unsupported') ||
          lower.contains('not implemented');
      setState(() {
        _loading = false;
        _loadingMore = false;
        _unsupported = isUnsupported;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _unsupported = false;
        _error = e.toString();
      });
    }
  }

  List<Track> _playableTracks() => [
    for (final e in _entries)
      if (e.entry != null && e.entry!.id.isNotEmpty) e.entry!,
  ];

  Future<void> _playEntry(ScrobbleEntry item) async {
    final track = item.entry;
    if (track != null && track.id.isNotEmpty) {
      final list = _playableTracks();
      final idx = list.indexWhere((t) => t.id == track.id);
      await ref.read(playbackControllerProvider).playTracks(
        list.isEmpty ? [track] : list,
        startIndex: idx < 0 ? 0 : idx,
      );
      return;
    }
    if (item.mediaFileId.isEmpty) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    try {
      final fetched = await client.getSong(item.mediaFileId);
      if (!mounted) return;
      await ref.read(playbackControllerProvider).playTrack(fetched);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscCouldNotPlayTrack('$e'))),
      );
    }
  }

  void _openContextMenu(BuildContext context, ScrobbleEntry item, Offset pos) {
    final track = item.entry;
    if (track == null || track.id.isEmpty) return;
    final list = _playableTracks();
    final idx = list.indexWhere((t) => t.id == track.id);
    unawaited(
      showTrackContextMenuAt(
        context: context,
        ref: ref,
        track: track,
        globalPos: pos,
        trackList: list.isEmpty ? [track] : list,
        listIndex: idx < 0 ? 0 : idx,
        includeAlbumAction: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final effectiveError =
        _error ?? (_noActiveServer ? l10n.miscNoActiveServerConnected : null);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final hPad = widget.embedded
        ? 0.0
        : (isWide ? AppTokens.spaceXl : AppTokens.spaceMd);

    final children = <Widget>[
      if (!widget.embedded) ...[
        Row(
          children: [
            if (GoRouter.maybeOf(context)?.canPop() ?? false) ...[
              IconButton(
                tooltip: l10n.commonBack,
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
                    l10n.miscListeningHistoryTitle,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.miscListeningHistorySubtitle,
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.miscRefreshHistoryTooltip,
              onPressed: _loading ? null : () => unawaited(_load(reset: true)),
              icon: const Icon(LucideIcons.refreshCw, size: 18),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceLg),
      ],
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 64),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_unsupported)
        _InfoEmptyCard(
          icon: LucideIcons.history,
          title: l10n.miscHistoryUnavailableTitle,
          subtitle: l10n.miscHistoryUnavailableSubtitle,
          actionLabel: l10n.commonRetry,
          onAction: () => unawaited(_load(reset: true)),
        )
      else if (effectiveError != null)
        NetworkErrorView(
          message: effectiveError,
          onRetry: () => unawaited(_load(reset: true)),
          onBrowseDownloads: () => context.go('/downloads'),
        )
      else if (_entries.isEmpty)
        _InfoEmptyCard(
          icon: LucideIcons.history,
          title: l10n.miscNoListeningHistoryYet,
          subtitle: l10n.miscNoListeningHistoryHint,
        )
      else ...[
        Container(
          decoration: BoxDecoration(
            color: c.elevated,
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            border: Border.all(color: c.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < _entries.length; i++) ...[
                if (i > 0) Divider(height: 1, color: c.line),
                _ScrobbleRow(
                  entry: _entries[i],
                  onTap: () => unawaited(_playEntry(_entries[i])),
                  onContextMenu: _entries[i].entry != null
                      ? (pos) => _openContextMenu(context, _entries[i], pos)
                      : null,
                ),
              ],
            ],
          ),
        ),
        if (_hasMore) ...[
          const SizedBox(height: AppTokens.spaceMd),
          Center(
            child: OutlinedButton.icon(
              onPressed: _loadingMore
                  ? null
                  : () => unawaited(_load(reset: false)),
              icon: _loadingMore
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.chevronDown, size: 16),
              label: Text(
                _loadingMore ? l10n.commonLoading : l10n.miscLoadMore,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppTokens.space2xl),
      ],
    ];

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: hPad,
          vertical: AppTokens.spaceLg,
        ),
        children: children,
      ),
    );
  }
}

class _ScrobbleRow extends StatelessWidget {
  const _ScrobbleRow({
    required this.entry,
    required this.onTap,
    this.onContextMenu,
  });

  final ScrobbleEntry entry;
  final VoidCallback onTap;
  final ValueChanged<Offset>? onContextMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final track = entry.entry;
    final title = (track?.title.isNotEmpty ?? false)
        ? track!.title
        : (entry.mediaFileId.isNotEmpty
            ? entry.mediaFileId
            : l10n.miscUnknownTrack);
    final artist = track?.formattedArtist ?? '';
    final album = track?.album ?? '';
    final subtitle = artist.isNotEmpty && album.isNotEmpty
        ? '$artist · $album'
        : (artist.isNotEmpty ? artist : album);
    final coverArt = track != null
        ? (track.coverArt.isNotEmpty ? track.coverArt : track.id)
        : '';
    final relTime = formatRelativeTimestamp(entry.playedAt, l10n: l10n);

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
              CoverArtView(
                coverIdOrUrl: coverArt,
                size: CoverSizes.row,
                radius: AppTokens.radiusSm,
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
              if (relTime.isNotEmpty) ...[
                const SizedBox(width: 10),
                Text(
                  relTime,
                  style: TextStyle(
                    color: c.dim,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              if (onContextMenu != null)
                Builder(
                  builder: (btnCtx) => IconButton(
                    tooltip: btnCtx.l10n.miscMoreOptions,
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

/// Live Server Activity view backed by `getNowPlaying.view`.
class LiveActivityView extends ConsumerStatefulWidget {
  const LiveActivityView({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<LiveActivityView> createState() => _LiveActivityViewState();
}

class _LiveActivityViewState extends ConsumerState<LiveActivityView> {
  List<NowPlayingEntry> _entries = const [];
  bool _loading = true;
  String? _error;
  bool _noActiveServer = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = null;
          _noActiveServer = true;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _noActiveServer = false;
    });
    try {
      final list = await client.getNowPlaying();
      if (!mounted) return;
      setState(() {
        _entries = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  String _minutesAgoLabel(AppLocalizations l10n, int minutesAgo) {
    if (minutesAgo <= 0) return l10n.miscTimeJustNow;
    if (minutesAgo < 60) return l10n.miscTimeMinutesAgo(minutesAgo);
    final h = minutesAgo ~/ 60;
    final m = minutesAgo % 60;
    return m == 0
        ? l10n.miscTimeHoursAgo(h)
        : l10n.miscTimeHoursMinutesAgo(h, m);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final effectiveError =
        _error ?? (_noActiveServer ? l10n.miscNoActiveServerConnected : null);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final hPad = widget.embedded
        ? 0.0
        : (isWide ? AppTokens.spaceXl : AppTokens.spaceMd);

    final children = <Widget>[
      if (!widget.embedded) ...[
        Row(
          children: [
            if (GoRouter.maybeOf(context)?.canPop() ?? false) ...[
              IconButton(
                tooltip: l10n.commonBack,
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
                    l10n.miscLiveActivityTitle,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.miscLiveActivitySubtitle,
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.miscRefreshLiveActivityTooltip,
              onPressed: _loading ? null : () => unawaited(_load()),
              icon: const Icon(LucideIcons.refreshCw, size: 18),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceLg),
      ] else ...[
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.miscActiveListenersCount(_entries.length),
                style: TextStyle(
                  color: c.dim,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _loading ? null : () => unawaited(_load()),
              icon: const Icon(LucideIcons.refreshCw, size: 14),
              label: Text(l10n.commonRefresh),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceMd),
      ],
      if (_loading)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 64),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (effectiveError != null)
        NetworkErrorView(
          message: effectiveError,
          onRetry: () => unawaited(_load()),
          onBrowseDownloads: () => context.go('/downloads'),
        )
      else if (_entries.isEmpty)
        _InfoEmptyCard(
          icon: LucideIcons.radio,
          title: l10n.miscNoActiveListenersTitle,
          subtitle: l10n.miscNoActiveListenersSubtitle,
          actionLabel: l10n.commonRefresh,
          onAction: () => unawaited(_load()),
        )
      else ...[
        Container(
          decoration: BoxDecoration(
            color: c.elevated,
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            border: Border.all(color: c.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < _entries.length; i++) ...[
                if (i > 0) Divider(height: 1, color: c.line),
                _NowPlayingRow(
                  entry: _entries[i],
                  minutesAgoText: _minutesAgoLabel(l10n, _entries[i].minutesAgo),
                  onTap: () => unawaited(
                    ref
                        .read(playbackControllerProvider)
                        .playTrack(_entries[i].track),
                  ),
                  onContextMenu: (pos) => unawaited(
                    showTrackContextMenuAt(
                      context: context,
                      ref: ref,
                      track: _entries[i].track,
                      globalPos: pos,
                      trackList: [for (final e in _entries) e.track],
                      listIndex: i,
                      includeAlbumAction: true,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space2xl),
      ],
    ];

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: hPad,
          vertical: AppTokens.spaceLg,
        ),
        children: children,
      ),
    );
  }
}

class _NowPlayingRow extends StatelessWidget {
  const _NowPlayingRow({
    required this.entry,
    required this.minutesAgoText,
    required this.onTap,
    required this.onContextMenu,
  });

  final NowPlayingEntry entry;
  final String minutesAgoText;
  final VoidCallback onTap;
  final ValueChanged<Offset> onContextMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final track = entry.track;
    final coverArt = track.coverArt.isNotEmpty ? track.coverArt : track.id;
    final listenerParts = <String>[
      if (entry.username.isNotEmpty) entry.username,
      if (entry.playerName.isNotEmpty) entry.playerName,
    ];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: (d) => onContextMenu(d.globalPosition),
      onLongPressStart: (d) => onContextMenu(d.globalPosition),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: 12,
          ),
          child: Row(
            children: [
              CoverArtView(
                coverIdOrUrl: coverArt,
                size: CoverSizes.row + 4,
                radius: AppTokens.radiusSm,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title.isNotEmpty
                          ? track.title
                          : context.l10n.miscUnknownTrack,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.album.isNotEmpty
                          ? '${track.formattedArtist} · ${track.album}'
                          : track.formattedArtist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                    if (listenerParts.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentDim,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: c.accentLine),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.headphones,
                                  size: 11,
                                  color: c.accent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  listenerParts.join(' · '),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    minutesAgoText,
                    style: TextStyle(
                      color: c.dim,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Icon(Icons.play_arrow_rounded, size: 18, color: c.accent),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoEmptyCard extends StatelessWidget {
  const _InfoEmptyCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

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
          Icon(icon, size: 36, color: c.dim),
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: c.dim, fontSize: 13),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppTokens.spaceMd),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(LucideIcons.refreshCw, size: 15),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
