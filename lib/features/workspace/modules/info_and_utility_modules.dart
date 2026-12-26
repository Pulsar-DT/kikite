import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/audio/playback_quality.dart';
import '../../../core/lifecycle/power_lifecycle.dart';
import '../../../core/theme/haptics.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/widgets.dart';
import '../../../shared/widgets/star_rating.dart';
import '../workspace_layout.dart';
import 'workspace_tile_colors.dart';

// ---------------------------------------------------------------------------
// 1. Up Next Preview Strip
// ---------------------------------------------------------------------------

/// Compact "Up Next" bar showing mini cover art, "UP NEXT" label, next track's
/// title & artist, and a tap-to-skip button (tap body to open queue).
class WorkspaceUpNextPreviewModule extends ConsumerWidget {
  const WorkspaceUpNextPreviewModule({
    super.key,
    required this.tileColors,
    this.onSwitchLayout,
  });

  final WorkspaceTileColors tileColors;
  final void Function(String targetLayoutId, {int backSteps})? onSwitchLayout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final upNext = ref.watch(playbackProvider.select((s) => s.queue.upNext));
    final nextTrack = upNext.isNotEmpty ? upNext.first.track : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        if (nextTrack == null) {
          return InkWell(
            onTap: () => unawaited(
              executeWorkspaceAction(
                context: context,
                ref: ref,
                actionId: 'queue',
                onSwitchLayout: onSwitchLayout,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.listEnd,
                    size: 14,
                    color: tileColors.faint,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.wsEndOfQueue,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: tileColors.dim),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final artSize = math.min(36.0, math.max(22.0, h - 10.0));
        final showArt = w >= 120 && h >= 28;
        final showEyebrow = h >= 38;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => unawaited(
              executeWorkspaceAction(
                context: context,
                ref: ref,
                actionId: 'queue',
                onSwitchLayout: onSwitchLayout,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                children: [
                  if (showArt) ...[
                    CoverArtView(
                      coverIdOrUrl: nextTrack.coverArt,
                      size: artSize,
                      radius: 6,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showEyebrow)
                          Text(
                            l10n.wsUpNextUpper,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                              color: tileColors.accent,
                            ),
                          ),
                        Text(
                          nextTrack.formattedArtist.isNotEmpty
                              ? '${nextTrack.title} · ${nextTrack.formattedArtist}'
                              : nextTrack.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: tileColors.fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (w >= 130)
                    IconButton(
                      tooltip: l10n.wsSkipToNextTrack,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        AppHaptics.light();
                        unawaited(ref.read(playbackControllerProvider).next());
                      },
                      icon: Icon(
                        LucideIcons.skipForward,
                        size: 16,
                        color: tileColors.iconColor,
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

// ---------------------------------------------------------------------------
// 2. Audio Signal Path (Roon-inspired live chain)
// ---------------------------------------------------------------------------

class WorkspaceSignalPathModule extends ConsumerWidget {
  const WorkspaceSignalPathModule({
    super.key,
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.colors;
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (
          track: s.currentTrack,
          effectiveQuality: s.effectiveQuality,
          measuredBitrate: s.measuredAudioBitrate,
          qualityChipLabel: s.qualityChipLabel,
          playbackSpeed: s.playbackSpeed,
        ),
      ),
    );
    final settings = ref.watch(
      settingsProvider.select(
        (s) => (
          replayGainMode: s.replayGainMode,
          eq: s.equalizerConfig,
        ),
      ),
    );

    final track = pb.track;
    final codec = (track != null && track.suffix.isNotEmpty
            ? track.suffix
            : pb.effectiveQuality?.effectiveFormat ?? 'AUDIO')
        .toUpperCase();
    final isLossless =
        codec == 'FLAC' ||
        codec == 'ALAC' ||
        codec == 'WAV' ||
        codec == 'AIFF' ||
        codec == 'DSD' ||
        codec == 'DSF';
    final srcBitrate = track != null && track.bitRate > 0
        ? '${track.bitRate} kbps'
        : pb.qualityChipLabel;
    final outBitrate =
        pb.measuredBitrate != null && pb.measuredBitrate! > 0
            ? '${pb.measuredBitrate!.round()} kbps'
            : pb.qualityChipLabel;

    final qualityColor = isLossless && !settings.eq.enabled
        ? c.ok
        : (isLossless ? tileColors.accent : c.warn);

    final nodes = <({IconData icon, String title, String detail})>[
      (
        icon: LucideIcons.disc3,
        title: l10n.wsSignalSource,
        detail: '$codec · $srcBitrate',
      ),
      if (settings.replayGainMode != ReplayGainMode.off)
        (
          icon: LucideIcons.gauge,
          title: l10n.settingsReplayGain,
          detail: track?.replayGain.trackGain != null
              ? '${settings.replayGainMode.label} (${track!.replayGain.trackGain! >= 0 ? '+' : ''}${track.replayGain.trackGain!.toStringAsFixed(1)} dB)'
              : settings.replayGainMode.label,
        ),
      if (settings.eq.enabled)
        (
          icon: LucideIcons.slidersVertical,
          title: l10n.wsSignalEq10Band,
          detail: settings.eq.presetName,
        ),
      if ((pb.playbackSpeed - 1.0).abs() > 0.01)
        (
          icon: LucideIcons.fastForward,
          title: l10n.wsSpeed,
          detail: '${pb.playbackSpeed.toStringAsFixed(2)}×',
        ),
      (icon: LucideIcons.speaker, title: l10n.wsSignalOutput, detail: outBitrate),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final isCompactHorizontal = h < 92;

        final qualityDot = Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: qualityColor,
            boxShadow: [
              BoxShadow(
                color: qualityColor.withValues(alpha: 0.55),
                blurRadius: 6,
                spreadRadius: 1,
              ),
            ],
          ),
        );

        if (isCompactHorizontal) {
          return Center(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  qualityDot,
                  const SizedBox(width: 8),
                  for (var i = 0; i < nodes.length; i++) ...[
                    if (i > 0) ...[
                      const SizedBox(width: 5),
                      Icon(
                        LucideIcons.chevronRight,
                        size: 12,
                        color: tileColors.faint,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: tileColors.fg.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: tileColors.fg.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            nodes[i].icon,
                            size: 11,
                            color: i == 0
                                ? qualityColor
                                : tileColors.iconColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            nodes[i].detail,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: tileColors.fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tile.showHeader) ...[
                Row(
                  children: [
                    qualityDot,
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        isLossless && !settings.eq.enabled
                            ? l10n.wsSignalPathLossless
                            : l10n.wsSignalPath,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: tileColors.dim,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              Expanded(
                child: ListView.separated(
                  itemCount: nodes.length,
                  separatorBuilder: (_, _) => Padding(
                    padding: const EdgeInsets.only(left: 7),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 1.5,
                        height: 8,
                        color: tileColors.fg.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                  itemBuilder: (_, i) {
                    final n = nodes[i];
                    return Row(
                      children: [
                        Icon(
                          n.icon,
                          size: 14,
                          color: i == 0 ? qualityColor : tileColors.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            n.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: tileColors.fg,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            n.detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 11,
                              color: tileColors.dim,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Interactive 5-Star Rating Bar
// ---------------------------------------------------------------------------

/// Session-scoped optimistic track ratings (`trackId -> 0..5`).
final workspaceTrackRatingsProvider =
    NotifierProvider<_WorkspaceTrackRatingsNotifier, Map<String, int>>(
      _WorkspaceTrackRatingsNotifier.new,
    );

class _WorkspaceTrackRatingsNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => const <String, int>{};

  void setRating(String trackId, int rating) {
    state = <String, int>{...state, trackId: rating.clamp(0, 5)};
  }
}

class WorkspaceRatingModule extends ConsumerWidget {
  const WorkspaceRatingModule({
    super.key,
    required this.tileColors,
  });

  final WorkspaceTileColors tileColors;

  Future<void> _applyRating(
    BuildContext context,
    WidgetRef ref,
    Track track,
    int targetStar,
    int currentRating,
  ) async {
    final ratingsNotifier = ref.read(workspaceTrackRatingsProvider.notifier);
    final nextRating = targetStar == currentRating ? 0 : targetStar;
    AppHaptics.selection();
    ratingsNotifier.setRating(track.id, nextRating);

    final ok = await submitItemRating(
      context,
      ref,
      itemId: track.id,
      rating: nextRating,
      isTrack: true,
      albumId: track.albumId.isNotEmpty ? track.albumId : null,
      artistId: track.artistId.isNotEmpty ? track.artistId : null,
      showToast: false,
    );
    if (!ok) {
      ratingsNotifier.setRating(track.id, currentRating);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        track != null &&
        activeSrv != null &&
        !usesPublicShareFor(activeSrv, publicShare, track.id);
    final ratings = ref.watch(workspaceTrackRatingsProvider);
    final currentRating = track == null
        ? 0
        : (ratings[track.id] ?? track.userRating ?? 0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxIcon = math
            .min(constraints.maxHeight * 0.62, constraints.maxWidth / 6.5)
            .clamp(14.0, 28.0);
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var star = 1; star <= 5; star++)
                    IconButton(
                      tooltip: star == currentRating
                          ? l10n.wsClearRating
                          : l10n.wsRateOfFive(star),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.all(2),
                      constraints: BoxConstraints(
                        minWidth: maxIcon + 8,
                        minHeight: maxIcon + 8,
                      ),
                      onPressed: (track == null || !hasAccount)
                          ? null
                          : () => unawaited(
                              _applyRating(
                                context,
                                ref,
                                track,
                                star,
                                currentRating,
                              ),
                            ),
                      icon: Icon(
                        star <= currentRating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: maxIcon,
                        color: star <= currentRating
                            ? tileColors.accent
                            : tileColors.iconDim,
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

// ---------------------------------------------------------------------------
// 4. Album Tracklist Module
// ---------------------------------------------------------------------------

class WorkspaceAlbumTracklistModule extends ConsumerWidget {
  const WorkspaceAlbumTracklistModule({
    super.key,
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (track: s.currentTrack, items: s.queue.items),
      ),
    );
    final currentTrack = pb.track;

    if (currentTrack == null) {
      return Center(
        child: Text(
          l10n.wsNoAlbumPlaying,
          style: TextStyle(fontSize: 12, color: tileColors.dim),
        ),
      );
    }

    // Instant fallback from same-album tracks in the active queue.
    final queueFallback = pb.items
        .map((e) => e.track)
        .where(
          (t) =>
              (currentTrack.albumId.isNotEmpty &&
                  t.albumId == currentTrack.albumId) ||
              (currentTrack.album.isNotEmpty && t.album == currentTrack.album),
        )
        .toList(growable: false);

    final List<Track> tracks;
    if (currentTrack.albumId.isNotEmpty) {
      final detailAsync = ref.watch(albumDetailProvider(currentTrack.albumId));
      final fetched = detailAsync.asData?.value.album.songs;
      tracks = (fetched != null && fetched.isNotEmpty)
          ? fetched
          : (queueFallback.isNotEmpty ? queueFallback : <Track>[currentTrack]);
    } else {
      tracks = queueFallback.isNotEmpty ? queueFallback : <Track>[currentTrack];
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final showHeader = tile.showHeader && constraints.maxHeight >= 90;
        final dense = tile.compactRows || constraints.maxHeight < 140;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHeader)
              Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: tileColors.fg.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.disc,
                      size: 13,
                      color: tileColors.iconDim,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        currentTrack.album.isNotEmpty
                            ? currentTrack.album.toUpperCase()
                            : l10n.wsAlbumTracksUpper,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.45,
                          color: tileColors.dim,
                        ),
                      ),
                    ),
                    Text(
                      '${tracks.length}',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: tileColors.faint,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: tracks.length,
                itemBuilder: (ctx, i) {
                  final t = tracks[i];
                  final isCurrent = t.id == currentTrack.id;
                  final trackNum = t.track > 0 ? '${t.track}' : '${i + 1}';
                  return InkWell(
                    onTap: () {
                      AppHaptics.light();
                      unawaited(
                        ref
                            .read(playbackControllerProvider)
                            .playTracks(tracks, startIndex: i),
                      );
                    },
                    child: Container(
                      color: isCurrent
                          ? tileColors.accent.withValues(alpha: 0.14)
                          : null,
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: dense ? 5 : 7,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            child: isCurrent
                                ? Icon(
                                    LucideIcons.volume2,
                                    size: 13,
                                    color: tileColors.accent,
                                  )
                                : Text(
                                    trackNum,
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: tileColors.faint,
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: dense ? 11.5 : 12.5,
                                fontWeight: isCurrent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isCurrent
                                    ? tileColors.accent
                                    : tileColors.fg,
                              ),
                            ),
                          ),
                          if (constraints.maxWidth >= 160 && t.duration > 0) ...[
                            const SizedBox(width: 8),
                            Text(
                              t.formattedDuration,
                              style: TextStyle(
                                fontSize: 11,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: tileColors.faint,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 5. Ambient Digital Clock Module
// ---------------------------------------------------------------------------

class WorkspaceClockModule extends StatefulWidget {
  const WorkspaceClockModule({
    super.key,
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

  @override
  State<WorkspaceClockModule> createState() => _WorkspaceClockModuleState();
}

class _WorkspaceClockModuleState extends State<WorkspaceClockModule> {
  late DateTime _now;
  LifecycleAwarePeriodicTimer? _timer;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = LifecycleAwarePeriodicTimer(
      foregroundInterval: const Duration(seconds: 20),
      fireOnResume: true,
      onTick: () {
        final next = DateTime.now();
        if (mounted &&
            (next.minute != _now.minute || next.hour != _now.hour)) {
          setState(() => _now = next);
        }
      },
    )..start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatTime(AppLocalizations l10n, DateTime dt) {
    final min = dt.minute.toString().padLeft(2, '0');
    if (widget.tile.clock24h) {
      final hr = dt.hour.toString().padLeft(2, '0');
      return '$hr:$min';
    }
    final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final suffix = dt.hour >= 12 ? l10n.wsClockPm : l10n.wsClockAm;
    return '$h12:$min $suffix';
  }

  String _formatDate(AppLocalizations l10n, DateTime dt) {
    final weekdays = <String>[
      l10n.wsWeekdayMon,
      l10n.wsWeekdayTue,
      l10n.wsWeekdayWed,
      l10n.wsWeekdayThu,
      l10n.wsWeekdayFri,
      l10n.wsWeekdaySat,
      l10n.wsWeekdaySun,
    ];
    final months = <String>[
      l10n.wsMonthJan,
      l10n.wsMonthFeb,
      l10n.wsMonthMar,
      l10n.wsMonthApr,
      l10n.wsMonthMay,
      l10n.wsMonthJun,
      l10n.wsMonthJul,
      l10n.wsMonthAug,
      l10n.wsMonthSep,
      l10n.wsMonthOct,
      l10n.wsMonthNov,
      l10n.wsMonthDec,
    ];
    final wd = weekdays[(dt.weekday - 1).clamp(0, 6)];
    final mo = months[(dt.month - 1).clamp(0, 11)];
    return l10n.wsClockDateFormat(wd, mo, dt.day);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, constraints) {
        final showDate =
            widget.tile.clockShowDate && constraints.maxHeight >= 46;
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(l10n, _now),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: widget.tileColors.fg,
                    ),
                  ),
                  if (showDate) ...[
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(l10n, _now),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: widget.tileColors.dim,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 6. Spacer / Divider / Glass Backdrop Card Module
// ---------------------------------------------------------------------------

class WorkspaceSpacerModule extends StatelessWidget {
  const WorkspaceSpacerModule({
    super.key,
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

  @override
  Widget build(BuildContext context) {
    switch (tile.spacerStyle) {
      case 'divider_h':
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Container(
              height: 1,
              width: double.infinity,
              color: tileColors.borderColor.withValues(alpha: 0.55),
            ),
          ),
        );
      case 'divider_v':
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Container(
              width: 1,
              height: double.infinity,
              color: tileColors.borderColor.withValues(alpha: 0.55),
            ),
          ),
        );
      case 'glass_card':
        final radius = tile.tileRadiusOverride ?? 16.0;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                tileColors.fg.withValues(alpha: 0.08),
                tileColors.accent.withValues(alpha: 0.06),
              ],
            ),
            border: Border.all(
              color: tileColors.borderColor.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
        );
      case 'empty':
      default:
        return const SizedBox.shrink();
    }
  }
}
