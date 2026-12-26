import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/core/utils/formatters.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_quality.dart';
import '../../core/audio/queue_engine.dart';
import '../../core/desktop/window_controls.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/web/web_platform.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/star_rating.dart';
import '../library/tag_editor_dialog.dart';
import '../media/bookmarks_screen.dart';
import '../playlists/playlist_dialogs.dart';
import '../playlists/smart_playlist_dialog.dart';
import '../sessions/sessions_sheet.dart';
import '../shares/shares_sheet.dart';
import 'expanded_player_screen.dart';
import 'sonic_path_dialog.dart';
import 'track_info_sheet.dart';

/// Native window fullscreen bridge for desktop and web targets.
abstract final class WindowFullscreen {
  static Future<void> setFullscreen(bool fullscreen) async {
    if (kIsWeb) {
      await setWebFullscreen(fullscreen);
      return;
    }
    await DesktopWindow.setFullscreen(fullscreen);
  }
}

/// Derives a cover art ID for a [Track], falling back to its album cover ID.
String trackCoverId(Track track) => track.coverArt.isNotEmpty
    ? track.coverArt
    : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');

/// Formats a [Duration] into `m:ss` (or `h:mm:ss` when >= 1 hour).
String formatPlayerDuration(Duration d) => formatDuration(d);

/// Formats a [Duration] for seekbar hover scrub previews as `MM:SS`
/// (or `H:MM:SS` when >= 1 hour).
String formatSeekPreviewDuration(Duration d) {
  final totalSeconds = d.isNegative ? 0 : d.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final minStr = minutes.toString().padLeft(2, '0');
  final secStr = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:$minStr:$secStr';
  }
  return '$minStr:$secStr';
}

/// Fetches the active server's bookmarks for rendering subtle tick markers on
/// player seekbars. Overridable in tests.
final playerBookmarksProvider = FutureProvider<List<Bookmark>>((ref) async {
  final server = ref.watch(activeServerProvider);
  if (server == null || server.isLocal) return const [];
  final client = ref.watch(subsonicClientProvider);
  if (client == null) return const [];
  try {
    return await client.getBookmarks();
  } catch (_) {
    return const [];
  }
});

/// Localized tooltip/label for [RepeatMode].
String localizedRepeatLabel(BuildContext context, RepeatMode mode) =>
    switch (mode) {
      RepeatMode.off => context.l10n.playerRepeatOff,
      RepeatMode.all => context.l10n.playerRepeatAll,
      RepeatMode.one => context.l10n.playerRepeatOne,
    };

class QualityChip extends ConsumerWidget {
  const QualityChip({super.key, this.dense = false, this.accentColor});

  final bool dense;
  final Color? accentColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final rawLabel = ref.watch(
      playbackProvider.select((s) => s.qualityChipLabel),
    );
    final isLocal = ref.watch(
      activeServerProvider.select((s) => s?.isLocal ?? false),
    );
    final isHiResOrOffline =
        rawLabel == 'MAX' || rawLabel == 'DOWNLOADED' || rawLabel == 'LOCAL';
    final label = (isLocal && rawLabel == 'DOWNLOADED')
        ? context.l10n.plrQualityLocalBadge
        : rawLabel;
    final chipAccent = accentColor ?? c.accent;
    final tintWithAccent = isHiResOrOffline || accentColor != null;

    return Material(
      color: tintWithAccent
          ? (accentColor != null
                ? chipAccent.withValues(alpha: isHiResOrOffline ? 0.18 : 0.10)
                : c.accentDim)
          : c.elevated,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: isLocal ? null : () => showQualityPicker(context, ref),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 7 : 9,
            vertical: dense ? 2 : 3,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: tintWithAccent
                  ? chipAccent.withValues(alpha: isHiResOrOffline ? 0.60 : 0.45)
                  : c.line,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: dense ? 9.5 : 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              height: 1.1,
              color: tintWithAccent ? chipAccent : c.text,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the quick streaming quality / ReplayGain picker directly from the quality chip.
Future<void> showQualityPicker(BuildContext context, WidgetRef ref) async {
  final width = MediaQuery.sizeOf(context).width;
  if (width < AppLayoutClass.compactMax) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.85,
          ),
          child: const SingleChildScrollView(child: _QualityPickerContent()),
        ),
      ),
    );
  } else {
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => Dialog(
        backgroundColor: dlgCtx.colors.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 420,
            maxHeight: MediaQuery.sizeOf(dlgCtx).height * 0.85,
          ),
          child: const SingleChildScrollView(child: _QualityPickerContent()),
        ),
      ),
    );
  }
}

class _QualityPickerContent extends ConsumerWidget {
  const _QualityPickerContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final activeInfo = ref.watch(
      playbackProvider.select(
        (s) => (
          track: s.currentTrack,
          quality: s.effectiveQuality,
          chipLabel: s.qualityChipLabel,
          measuredKbps: s.measuredAudioBitrate,
        ),
      ),
    );
    final activeTrack = activeInfo.track;
    final eq = activeInfo.quality;
    final measuredKbps =
        activeInfo.measuredKbps != null && activeInfo.measuredKbps! > 0
            ? activeInfo.measuredKbps!.round()
            : 0;
    final streamFormat =
        eq != null && eq.effectiveFormat.isNotEmpty && eq.effectiveFormat != 'raw'
            ? eq.effectiveFormat.toUpperCase()
            : (activeTrack?.suffix.isNotEmpty == true
                  ? activeTrack!.suffix.toUpperCase()
                  : context.l10n.plrQualityOriginalBadge);
    final streamBitrate = measuredKbps > 0
        ? measuredKbps
        : (eq != null && eq.effectiveBitrate > 0
              ? eq.effectiveBitrate
              : (activeTrack?.bitRate ?? 0));
    final isTranscoding =
        eq != null && eq.requestFormat != null && eq.requestFormat!.isNotEmpty;
    final isAdaptive = settings.adaptiveQuality;
    final isMobileAdaptive =
        isAdaptive && settings.networkCondition == NetworkCondition.cellular;
    final activePreset = isMobileAdaptive
        ? settings.mobileAudioQuality
        : settings.audioQuality;
    final activeServerProfile = isMobileAdaptive
        ? settings.mobileServerTranscodeProfile
        : settings.serverTranscodeProfile;

    return Padding(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.audioLines, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.l10n.plrStreamingQuality,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (isAdaptive) ...[
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isMobileAdaptive
                                ? LucideIcons.signal
                                : LucideIcons.wifi,
                            size: 12,
                            color: isMobileAdaptive ? c.accent : c.dim,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isMobileAdaptive
                                ? context.l10n.plrMobileDataAdaptive
                                : context.l10n.plrWifiAdaptive,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: isMobileAdaptive ? c.accent : c.dim,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: context.l10n.commonClose,
                visualDensity:
                    MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax ||
                        isMobilePlatform
                    ? VisualDensity.standard
                    : VisualDensity.compact,
                constraints:
                    MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax ||
                        isMobilePlatform
                    ? const BoxConstraints(minWidth: 48, minHeight: 48)
                    : null,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
          if (activeTrack != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTranscoding
                        ? (streamBitrate > 0
                              ? context.l10n.plrTranscodingFormatBitrate(
                                  streamFormat,
                                  streamBitrate,
                                )
                              : context.l10n.plrTranscodingFormat(streamFormat))
                        : (streamBitrate > 0
                              ? context.l10n.plrDirectStreamFormatBitrate(
                                  streamFormat,
                                  streamBitrate,
                                )
                              : context.l10n.plrDirectStreamFormat(
                                  streamFormat,
                                )),
                    style: TextStyle(
                      color: c.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (isTranscoding && activeTrack.suffix.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      activeTrack.bitRate > 0
                          ? context.l10n.plrSourceFormatBitrate(
                              activeTrack.suffix.toUpperCase(),
                              activeTrack.bitRate,
                            )
                          : context.l10n.plrSourceFormat(
                              activeTrack.suffix.toUpperCase(),
                            ),
                      style: TextStyle(color: c.dim, fontSize: 11.5),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Text(
                    isMobileAdaptive
                        ? context.l10n.plrEditingMobileQuality(
                            activeServerProfile?.label ?? activePreset.label,
                          )
                        : isAdaptive
                        ? context.l10n.plrEditingWifiQuality(
                            activeServerProfile?.label ?? activePreset.label,
                          )
                        : context.l10n.plrQualityAppliesNextTrack,
                    style: TextStyle(color: c.dim, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTokens.spaceMd),
          for (final preset in AudioQualityPreset.values) ...[
            _QualityOptionTile(
              preset: preset,
              selected: activeServerProfile == null && activePreset == preset,
              onTap: () async {
                final notifier = ref.read(settingsProvider.notifier);
                if (isMobileAdaptive) {
                  await notifier.setMobileAudioQuality(preset);
                } else {
                  await notifier.setAudioQuality(preset);
                }
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
            const SizedBox(height: 4),
          ],
          const SizedBox(height: AppTokens.spaceSm),
          Divider(color: c.line, height: 1),
          const SizedBox(height: AppTokens.spaceSm),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceSm,
            children: [
              Text(
                context.l10n.settingsReplayGain,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: c.text,
                ),
              ),
              SegmentedButton<ReplayGainMode>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                segments: [
                  for (final rg in ReplayGainMode.values)
                    ButtonSegment(value: rg, label: Text(rg.label)),
                ],
                selected: {settings.replayGainMode},
                onSelectionChanged: (sel) => ref
                    .read(settingsProvider.notifier)
                    .setReplayGainMode(sel.first),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QualityOptionTile extends StatelessWidget {
  const _QualityOptionTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final AudioQualityPreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.accentDim : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      preset.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected ? c.accent : c.text,
                      ),
                    ),
                    Text(
                      preset.subtitle,
                      style: TextStyle(fontSize: 11, color: c.dim),
                    ),
                  ],
                ),
              ),
              if (selected) Icon(LucideIcons.check, size: 16, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Desktop persistent bottom mini player bar.
class MiniPlayerBar extends ConsumerWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final hasQueue = ref.watch(
      playbackProvider.select((s) => s.queue.items.isNotEmpty),
    );
    final playing = ref.watch(playbackProvider.select((s) => s.playing));
    final showMiniPlayer = track != null || hasQueue || playing;
    final buffering = ref.watch(playbackProvider.select((s) => s.buffering));
    final shuffled = ref.watch(playbackProvider.select((s) => s.queue.shuffled));
    final repeatMode = ref.watch(
      playbackProvider.select((s) => s.queue.repeatMode),
    );
    final hasNext = ref.watch(playbackProvider.select((s) => s.queue.hasNext));
    final volume = ref.watch(playbackProvider.select((s) => s.volume));
    final lastError = ref.watch(playbackProvider.select((s) => s.lastError));
    final retryAttempt = ref.watch(
      playbackProvider.select((s) => s.retryAttempt),
    );
    final rightPanelOpen = ref.watch(
      settingsProvider.select((s) => s.rightPanelOpen),
    );
    final swipeDownToDismiss = ref.watch(
      settingsProvider.select((s) => s.miniPlayerSwipeDownToDismiss),
    );
    final width = MediaQuery.sizeOf(context).width;
    final s = AppScale.uiScaleForWidth(width);
    final iconDensity = s >= 1.15
        ? VisualDensity.standard
        : VisualDensity.compact;
    final coverSize = (CoverSizes.miniPlayer * s).roundToDouble();
    final isWideDesktop = AppLayoutClass.fromWidth(width).isDesktopShell;
    final isTouchTarget = width < AppLayoutClass.mediumMax || isMobilePlatform;
    final ctrl = ref.read(playbackControllerProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lastError != null)
          _PlayerErrorBanner(
            message: lastError,
            onDismiss: ctrl.dismissError,
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: showMiniPlayer
              ? _MiniPlayerSwipeDownDismiss(
                  key: const Key('mini-player-bar-swipe-dismiss'),
                  enabled: swipeDownToDismiss && track != null,
                  onDismissed: () => unawaited(ctrl.stopAndClearQueue()),
                  child: Container(
            constraints: BoxConstraints(
              minHeight: isTouchTarget
                  ? 104
                  : (AppTokens.miniBarHeight * s).roundToDouble(),
            ),
            padding: EdgeInsets.symmetric(horizontal: (16 * s).roundToDouble()),
            decoration: BoxDecoration(
              color: c.shellSurface,
              border: Border(top: BorderSide(color: c.line)),
            ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onSecondaryTapDown: track == null
                      ? null
                      : (d) => unawaited(
                            showTrackContextMenuAt(
                              context: context,
                              ref: ref,
                              track: track,
                              globalPos: d.globalPosition,
                              includePlay: false,
                              includeAlbumAction: track.albumId.isNotEmpty,
                            ),
                          ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    onTap: track != null
                        ? () => ref
                              .read(playerSurfaceProvider.notifier)
                              .openExpanded()
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          if (track != null)
                            CoverArtView(
                              coverIdOrUrl: trackCoverId(track),
                              size: coverSize,
                              radius: AppTokens.radiusSm,
                            )
                          else
                            Container(
                              width: coverSize,
                              height: coverSize,
                              decoration: BoxDecoration(
                                color: c.elevated,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusSm,
                                ),
                              ),
                              child: Icon(
                                LucideIcons.disc3,
                                size: 18 * s,
                                color: c.faint,
                              ),
                            ),
                          SizedBox(width: 12 * s),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: MarqueeText(
                                        track?.title ??
                                            context.l10n.plrReadyToPlay,
                                        style: TextStyle(
                                          fontSize: 14 * s,
                                          fontWeight: FontWeight.w600,
                                          color: c.text,
                                        ),
                                        trailing: track != null && track.isExplicit
                                            ? const ExplicitBadge(compact: true)
                                            : null,
                                        trailingWidth: track != null && track.isExplicit
                                            ? ExplicitBadge.boxSizeFor(compact: true)
                                            : 0.0,
                                        trailingSpacing: 6.0,
                                      ),
                                    ),
                                    if (track != null) ...[
                                      const SizedBox(width: 8),
                                      const QualityChip(dense: true),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                MarqueeText(
                                  retryAttempt > 0
                                      ? context.l10n.plrRetryingStream(
                                          retryAttempt,
                                        )
                                      : (track != null
                                            ? track.formattedArtist
                                            : context.l10n.plrPickAnyMusic),
                                  style: TextStyle(
                                    fontSize: 12.5 * s,
                                    color: retryAttempt > 0 ? c.warn : c.dim,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (track != null)
                            Builder(
                              builder: (btnCtx) => IconButton(
                                tooltip: context.l10n.detailTrackOptions,
                                visualDensity: iconDensity,
                                onPressed: () {
                                  final box =
                                      btnCtx.findRenderObject() as RenderBox?;
                                  final pos = box == null
                                      ? Offset.zero
                                      : box.localToGlobal(
                                          box.size.center(Offset.zero),
                                        );
                                  unawaited(
                                    showTrackContextMenuAt(
                                      context: context,
                                      ref: ref,
                                      track: track,
                                      globalPos: pos,
                                      includePlay: false,
                                      includeAlbumAction:
                                          track.albumId.isNotEmpty,
                                    ),
                                  );
                                },
                                icon: Icon(
                                  LucideIcons.ellipsisVertical,
                                  size: 16 * s,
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
              Expanded(
                flex: 4,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: shuffled
                              ? context.l10n.playerShuffleOn
                              : context.l10n.playerShuffleOff,
                          visualDensity: iconDensity,
                          onPressed: track != null ? ctrl.toggleShuffle : null,
                          icon: Icon(
                            LucideIcons.shuffle,
                            size: 16 * s,
                            color: shuffled ? c.accent : c.dim,
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.commonPrevious,
                          visualDensity: iconDensity,
                          onPressed: track != null ? ctrl.previous : null,
                          icon: Icon(
                            LucideIcons.skipBack,
                            size: 18 * s,
                            color: track != null ? c.text : c.faint,
                          ),
                        ),
                        SizedBox(width: 4 * s),
                        Semantics(
                          label: playing
                              ? context.l10n.commonPause
                              : context.l10n.commonPlay,
                          button: true,
                          child: Tooltip(
                            message: playing
                                ? context.l10n.commonPause
                                : context.l10n.commonPlay,
                            excludeFromSemantics: true,
                            child: FilledButton(
                              onPressed:
                                  track != null ? ctrl.togglePlayPause : null,
                              style: FilledButton.styleFrom(
                                shape: const CircleBorder(),
                                padding: EdgeInsets.zero,
                                minimumSize: Size(42 * s, 42 * s),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: buffering && track != null
                                  ? SizedBox(
                                      width: 16 * s,
                                      height: 16 * s,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: c.onAccent,
                                      ),
                                    )
                                  : Icon(
                                      playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 22 * s,
                                    ),
                            ),
                          ),
                        ),
                        SizedBox(width: 4 * s),
                        IconButton(
                          tooltip: context.l10n.commonNext,
                          visualDensity: iconDensity,
                          onPressed: track != null && hasNext
                              ? () => ctrl.next()
                              : null,
                          icon: Icon(
                            LucideIcons.skipForward,
                            size: 18 * s,
                            color: track != null && hasNext ? c.text : c.faint,
                          ),
                        ),
                        IconButton(
                          tooltip: localizedRepeatLabel(context, repeatMode),
                          visualDensity: iconDensity,
                          onPressed: track != null ? ctrl.cycleRepeatMode : null,
                          icon: Icon(
                            repeatMode == RepeatMode.one
                                ? LucideIcons.repeat1
                                : LucideIcons.repeat,
                            size: 16 * s,
                            color: repeatMode != RepeatMode.off
                                ? c.accent
                                : c.dim,
                          ),
                        ),
                      ],
                    ),
                    _MiniBarSeekRow(track: track),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _MiniBarStarButton(track: track),
                    IconButton(
                      tooltip: volume > 0
                          ? context.l10n.playerMute
                          : context.l10n.playerUnmute,
                      visualDensity: iconDensity,
                      onPressed: () {
                        final target = volume > 0 ? 0.0 : 1.0;
                        unawaited(ctrl.setVolume(target));
                        unawaited(
                          ref.read(settingsProvider.notifier).setVolume(target),
                        );
                      },
                      icon: Icon(
                        volume == 0
                            ? LucideIcons.volumeX
                            : (volume < 0.5
                                  ? LucideIcons.volume1
                                  : LucideIcons.volume2),
                        size: 16 * s,
                        color: c.dim,
                      ),
                    ),
                    Flexible(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 108 * s),
                        child: SliderTheme(
                          data: _compactSliderTheme(
                            context,
                            touchFriendly: !isWideDesktop || isMobilePlatform,
                            scale: s,
                          ),
                          child: Semantics(
                            label: context.l10n.playerVolume,
                            child: Slider(
                              value: volume,
                              semanticFormatterCallback: (v) =>
                                  '${(v * 100).round()}%',
                              onChanged: ctrl.setVolume,
                              onChangeEnd: (v) => ref
                                  .read(settingsProvider.notifier)
                                  .setVolume(v),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 4 * s),
                    Consumer(
                      builder: (context, ref, _) {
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
                        if (!sessionInfo.supported && !sessionInfo.isGuest) {
                          return IconButton(
                            tooltip: context.l10n.sessionJoinAsGuestTitle,
                            visualDensity: iconDensity,
                            onPressed: () =>
                                unawaited(showSessionsSheet(context, ref)),
                            icon: Icon(
                              LucideIcons.monitorSpeaker,
                              size: 16 * s,
                              color: c.dim,
                            ),
                          );
                        }
                        return IconButton(
                          tooltip: sessionInfo.isRemote &&
                                  sessionInfo.remoteName != null
                              ? context.l10n.plrControllingDevice(
                                  sessionInfo.remoteName!,
                                )
                              : context.l10n.sessionTitle,
                          visualDensity: iconDensity,
                          onPressed: () =>
                              unawaited(showSessionsSheet(context, ref)),
                          icon: Icon(
                            LucideIcons.monitorSpeaker,
                            size: 16 * s,
                            color: sessionInfo.highlight ? c.accent : c.dim,
                          ),
                        );
                      },
                    ),
                    IconButton(
                      tooltip: isWideDesktop
                          ? (rightPanelOpen
                                ? context.l10n.plrHideQueuePanelShortcut
                                : context.l10n.plrShowQueuePanelShortcut)
                          : context.l10n.plrPlayQueueShortcut,
                      visualDensity: iconDensity,
                      onPressed: () {
                        if (isWideDesktop) {
                          unawaited(
                            ref
                                .read(settingsProvider.notifier)
                                .setRightPanelOpen(!rightPanelOpen),
                          );
                        } else {
                          unawaited(showDesktopQueuePopover(context));
                        }
                      },
                      icon: Icon(
                        LucideIcons.listMusic,
                        size: 16 * s,
                        color: isWideDesktop && rightPanelOpen
                            ? c.accent
                            : (track != null ? c.dim : c.faint),
                      ),
                    ),
                    IconButton(
                      tooltip: '${context.l10n.playerExpand} (F)',
                      visualDensity: iconDensity,
                      onPressed: track != null
                          ? () => ref
                                .read(playerSurfaceProvider.notifier)
                                .openExpanded()
                          : null,
                      icon: Icon(
                        LucideIcons.maximize2,
                        size: 16 * s,
                        color: track != null ? c.dim : c.faint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        )
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }
}

VoidCallback? _closeDesktopQueuePopover;

/// Opens or toggles the floating desktop play queue popover above the mini player bar.
Future<void> showDesktopQueuePopover(BuildContext context) async {
  if (_closeDesktopQueuePopover != null) {
    _closeDesktopQueuePopover!();
    return;
  }
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.l10n.plrCloseQueue,
    barrierColor: Colors.black26,
    transitionDuration: AppTokens.uiMotion,
    pageBuilder: (dialogCtx, _, _) {
      _closeDesktopQueuePopover = () {
        if (dialogCtx.mounted) {
          Navigator.of(dialogCtx).pop();
        }
      };
      final c = dialogCtx.colors;
      final size = MediaQuery.sizeOf(dialogCtx);
      final panelWidth = (size.width * 0.36).clamp(360.0, 480.0);
      final panelHeight = (size.height * 0.64).clamp(340.0, 560.0);
      return Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            16,
            16,
            AppTokens.miniBarHeight + 12,
          ),
          child: Material(
            color: c.elevated,
            elevation: 18,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusXl),
              side: BorderSide(color: c.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: panelWidth,
              height: panelHeight,
              child: QueuePanel(
                onClose: () => Navigator.of(dialogCtx).pop(),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, anim, _, child) => FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  ).whenComplete(() {
    _closeDesktopQueuePopover = null;
  });
}

class _MiniBarStarButton extends ConsumerStatefulWidget {
  const _MiniBarStarButton({required this.track});

  final Track? track;

  @override
  ConsumerState<_MiniBarStarButton> createState() => _MiniBarStarButtonState();
}

class _MiniBarStarButtonState extends ConsumerState<_MiniBarStarButton> {
  bool? _starredOverride;
  bool _pending = false;

  @override
  void didUpdateWidget(covariant _MiniBarStarButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track?.id != widget.track?.id ||
        oldWidget.track?.starred != widget.track?.starred) {
      _starredOverride = null;
    }
  }

  Future<void> _toggle() async {
    final track = widget.track;
    if (track == null || _pending) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final ctrl = ref.read(playbackControllerProvider);
    AppHaptics.medium();
    final current = _starredOverride ?? track.starred.isNotEmpty;
    final next = !current;
    setState(() {
      _starredOverride = next;
      _pending = true;
    });
    ctrl.updateTrackStarred(track.id, next);
    try {
      if (next) {
        await client.star(id: track.id);
      } else {
        await client.unstar(id: track.id);
      }
      if (!mounted) return;
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        final cache = ref.read(serverCacheProvider);
        cache.invalidate(srv.id, 'starred');
        cache.invalidate(srv.id, 'libraryOverview');
      }
      ref.invalidate(starredProvider);
      ref.invalidate(libraryOverviewProvider);
    } catch (e) {
      ctrl.updateTrackStarred(track.id, current);
      if (!mounted) return;
      if (widget.track?.id == track.id) {
        setState(() => _starredOverride = current);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.plrCouldNotUpdateFavorite('$e')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _pending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = AppScale.of(context);
    final track = widget.track;
    final hasClient = ref.watch(subsonicClientProvider) != null;
    final enabled = track != null && hasClient;
    final isStarred =
        track != null && (_starredOverride ?? track.starred.isNotEmpty);
    return IconButton(
      tooltip: isStarred
          ? context.l10n.plrRemoveFavorite
          : context.l10n.plrFavoriteTrack,
      visualDensity: s >= 1.15 ? VisualDensity.standard : VisualDensity.compact,
      onPressed: enabled ? _toggle : null,
      icon: Icon(
        isStarred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        size: 16 * s,
        color: !enabled ? c.faint : (isStarred ? c.accent : c.dim),
      ),
    );
  }
}

class _MiniBarSeekRow extends ConsumerStatefulWidget {
  const _MiniBarSeekRow({required this.track});

  final Track? track;

  @override
  ConsumerState<_MiniBarSeekRow> createState() => _MiniBarSeekRowState();
}

class _MiniBarSeekRowState extends ConsumerState<_MiniBarSeekRow> {
  double? _dragSeconds;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pos = ref.watch(playbackProvider.select((s) => s.position));
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final buffer = ref.watch(playbackProvider.select((s) => s.buffer));
    final (abLoopStart, abLoopEnd) = ref.watch(
      playbackProvider.select((s) => (s.abLoopStart, s.abLoopEnd)),
    );
    final trackId = widget.track?.id;
    final bookmarks = ref.watch(
      playerBookmarksProvider.select((async) {
        final list = async.asData?.value;
        if (list == null || list.isEmpty || trackId == null) {
          return const <Bookmark>[];
        }
        return list
            .where((b) => b.entry.id == trackId && b.position >= 0)
            .toList(growable: false);
      }),
    );
    final ctrl = ref.read(playbackControllerProvider);

    final durSecs = dur.inSeconds > 0
        ? dur.inSeconds.toDouble()
        : (widget.track?.duration ?? 0).toDouble();
    final maxSecs = durSecs > 0 ? durSecs : 1.0;
    final posSecs = (_dragSeconds ?? pos.inMilliseconds / 1000.0).clamp(
      0.0,
      maxSecs,
    );
    final bufSecs = (buffer.inMilliseconds / 1000.0).clamp(0.0, maxSecs);

    final width = MediaQuery.sizeOf(context).width;
    final s = AppScale.uiScaleForWidth(width);
    final isTouchTarget = width < AppLayoutClass.mediumMax || isMobilePlatform;

    return SizedBox(
      height: isTouchTarget ? 48 : (26 * s),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: 42 * s),
            child: Text(
              formatPlayerDuration(
                Duration(milliseconds: (posSecs * 1000).round()),
              ),
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 11 * s, color: c.faint),
            ),
          ),
          Expanded(
            child: PlayerSeekBar(
              valueSeconds: durSecs > 0 ? posSecs : 0,
              bufferedSeconds: durSecs > 0 && bufSecs > posSecs ? bufSecs : null,
              durationSeconds: durSecs,
              accentColor: c.accent,
              sliderTheme: _compactSliderTheme(
                context,
                touchFriendly: isTouchTarget,
                scale: s,
              ),
              horizontalInset: isTouchTarget ? 12.0 : 8.0,
              compact: true,
              abLoopStart: abLoopStart,
              abLoopEnd: abLoopEnd,
              bookmarks: bookmarks,
              onChanged: widget.track != null && durSecs > 0
                  ? (v) => setState(() => _dragSeconds = v)
                  : null,
              onChangeEnd: widget.track != null && durSecs > 0
                  ? (v) async {
                      setState(() => _dragSeconds = null);
                      await ctrl.seek(
                        Duration(milliseconds: (v * 1000).round()),
                      );
                    }
                  : null,
              onSeekTo: widget.track != null && durSecs > 0
                  ? (d) => unawaited(ctrl.seek(d))
                  : null,
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(minWidth: 42 * s),
            child: Text(
              formatPlayerDuration(Duration(seconds: durSecs.round())),
              style: TextStyle(fontSize: 11 * s, color: c.faint),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive player seekbar with desktop/pointer hover scrub preview (`MM:SS`),
/// subtle bookmark tick markers, and A-B loop range brackets/highlight.
class PlayerSeekBar extends StatefulWidget {
  const PlayerSeekBar({
    super.key,
    required this.valueSeconds,
    required this.durationSeconds,
    required this.accentColor,
    required this.sliderTheme,
    this.bufferedSeconds,
    this.horizontalInset = 0.0,
    this.compact = false,
    this.abLoopStart,
    this.abLoopEnd,
    this.bookmarks = const [],
    this.onChangeStart,
    this.onChanged,
    this.onChangeEnd,
    this.onSeekTo,
  });

  final double valueSeconds;
  final double? bufferedSeconds;
  final double durationSeconds;
  final Color accentColor;
  final SliderThemeData sliderTheme;
  final double horizontalInset;
  final bool compact;
  final Duration? abLoopStart;
  final Duration? abLoopEnd;
  final List<Bookmark> bookmarks;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final ValueChanged<Duration>? onSeekTo;

  @override
  State<PlayerSeekBar> createState() => _PlayerSeekBarState();
}

class _PlayerSeekBarState extends State<PlayerSeekBar> {
  final LayerLink _layerLink = LayerLink();
  final OverlayPortalController _tooltipController = OverlayPortalController();

  double? _hoverFraction;
  double _lastWidth = 0;

  void _updateHover(PointerHoverEvent event) {
    if (widget.durationSeconds <= 0 || _lastWidth <= 0) {
      _clearHover();
      return;
    }
    final trackLeft = widget.horizontalInset;
    final trackWidth = math.max(1.0, _lastWidth - widget.horizontalInset * 2);
    final frac = ((event.localPosition.dx - trackLeft) / trackWidth).clamp(
      0.0,
      1.0,
    );
    if (!_tooltipController.isShowing) {
      _tooltipController.show();
    }
    if (_hoverFraction != frac) {
      setState(() => _hoverFraction = frac);
    }
  }

  void _clearHover() {
    if (_tooltipController.isShowing) {
      _tooltipController.hide();
    }
    if (_hoverFraction != null) {
      setState(() => _hoverFraction = null);
    }
  }

  Bookmark? _nearestBookmark(double frac) {
    if (widget.bookmarks.isEmpty || widget.durationSeconds <= 0) return null;
    final totalMs = widget.durationSeconds * 1000.0;
    Bookmark? best;
    double bestDist = 0.025; // ~2.5% of track width snap radius
    for (final b in widget.bookmarks) {
      final bFrac = (b.position / totalMs).clamp(0.0, 1.0);
      final dist = (bFrac - frac).abs();
      if (dist <= bestDist) {
        bestDist = dist;
        best = b;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final durSecs = widget.durationSeconds;
    final maxSecs = durSecs > 0 ? durSecs : 1.0;
    final totalMs = durSecs * 1000.0;
    final accent = widget.accentColor;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
        _lastWidth = width;
        final inset = widget.horizontalInset;
        final trackWidth = math.max(1.0, width - inset * 2);
        final trackHeight = widget.sliderTheme.trackHeight ?? 4.0;

        final abStart = widget.abLoopStart;
        final abEnd = widget.abLoopEnd;
        final hasAbStart = abStart != null && durSecs > 0;
        final hasAbRange = hasAbStart && abEnd != null && abEnd > abStart;
        final startFrac = hasAbStart
            ? (abStart.inMilliseconds / totalMs).clamp(0.0, 1.0)
            : 0.0;
        final endFrac = hasAbRange
            ? (abEnd.inMilliseconds / totalMs).clamp(0.0, 1.0)
            : 0.0;

        return CompositedTransformTarget(
          link: _layerLink,
          child: OverlayPortal(
            controller: _tooltipController,
            overlayChildBuilder: (overlayCtx) {
              final frac = _hoverFraction;
              if (frac == null || durSecs <= 0 || width <= 0) {
                return const SizedBox.shrink();
              }
              final hoverDur = Duration(
                milliseconds: (frac * totalMs).round(),
              );
              final label = formatSeekPreviewDuration(hoverDur);
              final nearBookmark = _nearestBookmark(frac);
              final anchorX = (inset + frac * trackWidth)
                  .clamp(24.0, math.max(24.0, width - 24.0))
                  .toDouble();
              return CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topLeft,
                followerAnchor: Alignment.bottomCenter,
                offset: Offset(anchorX, -6),
                child: IgnorePointer(
                  child: Material(
                    key: const Key('seekbar-hover-tooltip'),
                    color: c.elevated.withValues(alpha: 0.96),
                    elevation: 6,
                    shadowColor: Colors.black.withValues(alpha: 0.45),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      side: BorderSide(
                        color: accent.withValues(alpha: 0.45),
                        width: 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (nearBookmark != null) ...[
                            Icon(
                              LucideIcons.bookmark,
                              size: 11,
                              color: accent,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: c.text,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          if (nearBookmark != null &&
                              nearBookmark.comment.trim().isNotEmpty) ...[
                            const SizedBox(width: 5),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: Text(
                                nearBookmark.comment.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: c.dim,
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
            child: MouseRegion(
              cursor: durSecs > 0
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              onHover: _updateHover,
              onExit: (_) => _clearHover(),
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // A-B loop highlighted range band behind the thumb.
                  if (hasAbRange && width > 0)
                    Positioned(
                      left: inset + startFrac * trackWidth,
                      width: math.max(
                        2.0,
                        (endFrac - startFrac) * trackWidth,
                      ),
                      child: IgnorePointer(
                        child: Container(
                          key: const Key('seekbar-ab-loop-range'),
                          height: trackHeight + 4,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.30),
                            borderRadius: BorderRadius.circular(trackHeight),
                            border: Border.symmetric(
                              horizontal: BorderSide(
                                color: accent.withValues(alpha: 0.65),
                                width: 0.75,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Base interactive slider.
                  SliderTheme(
                    data: widget.sliderTheme,
                    child: Semantics(
                      label: context.l10n.plrPlaybackPosition,
                      child: Slider(
                        padding: EdgeInsets.symmetric(horizontal: inset),
                        value: durSecs > 0
                            ? widget.valueSeconds.clamp(0.0, maxSecs)
                            : 0,
                        secondaryTrackValue: widget.bufferedSeconds,
                        max: maxSecs,
                        semanticFormatterCallback: (v) => formatDuration(
                          Duration(milliseconds: (v * 1000).round()),
                        ),
                        onChangeStart: widget.onChangeStart,
                        onChanged: widget.onChanged,
                        onChangeEnd: widget.onChangeEnd,
                      ),
                    ),
                  ),
                  // Subtle bookmark tick markers along the track.
                  if (durSecs > 0 && width > 0 && widget.bookmarks.isNotEmpty)
                    for (final b in widget.bookmarks)
                      _buildBookmarkTick(
                        bookmark: b,
                        x: inset +
                            (b.position / totalMs).clamp(0.0, 1.0) * trackWidth,
                        accent: accent,
                        textColor: c.text,
                      ),
                  // A-B loop start bracket `[`
                  if (hasAbStart && width > 0)
                    Positioned(
                      left: (inset + startFrac * trackWidth - 5).clamp(
                        0.0,
                        math.max(0.0, width - 10),
                      ),
                      child: IgnorePointer(
                        child: _AbLoopBracketMarker(
                          key: const Key('seekbar-ab-loop-a'),
                          isStart: true,
                          color: accent,
                          compact: widget.compact,
                        ),
                      ),
                    ),
                  // A-B loop end bracket `]`
                  if (hasAbRange && width > 0)
                    Positioned(
                      left: (inset + endFrac * trackWidth - 5).clamp(
                        0.0,
                        math.max(0.0, width - 10),
                      ),
                      child: IgnorePointer(
                        child: _AbLoopBracketMarker(
                          key: const Key('seekbar-ab-loop-b'),
                          isStart: false,
                          color: accent,
                          compact: widget.compact,
                        ),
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

  Widget _buildBookmarkTick({
    required Bookmark bookmark,
    required double x,
    required Color accent,
    required Color textColor,
  }) {
    final tickWidth = widget.compact ? 10.0 : 12.0;
    final tickHeight = widget.compact ? 14.0 : 18.0;
    final posDur = Duration(milliseconds: bookmark.position);
    return Positioned(
      left: (x - tickWidth / 2).clamp(0.0, math.max(0.0, _lastWidth - tickWidth)),
      child: GestureDetector(
        key: Key('seekbar-bookmark-tick-${bookmark.position}'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onSeekTo != null
            ? () {
                AppHaptics.selection();
                widget.onSeekTo!(posDur);
              }
            : null,
        child: SizedBox(
          width: tickWidth,
          height: tickHeight,
          child: Center(
            child: Container(
              width: 2.5,
              height: widget.compact ? 9 : 12,
              decoration: BoxDecoration(
                color: textColor.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 2,
                  ),
                ],
                border: Border.all(
                  color: accent.withValues(alpha: 0.7),
                  width: 0.5,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AbLoopBracketMarker extends StatelessWidget {
  const _AbLoopBracketMarker({
    super.key,
    required this.isStart,
    required this.color,
    required this.compact,
  });

  final bool isStart;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final h = compact ? 14.0 : 18.0;
    return SizedBox(
      width: 10,
      height: h,
      child: CustomPaint(
        painter: _AbBracketPainter(isStart: isStart, color: color),
      ),
    );
  }
}

class _AbBracketPainter extends CustomPainter {
  const _AbBracketPainter({required this.isStart, required this.color});

  final bool isStart;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final midX = size.width / 2;
    const arm = 3.5;
    const topY = 1.5;
    final bottomY = size.height - 1.5;

    final path = Path();
    if (isStart) {
      path
        ..moveTo(midX + arm, topY)
        ..lineTo(midX, topY)
        ..lineTo(midX, bottomY)
        ..lineTo(midX + arm, bottomY);
    } else {
      path
        ..moveTo(midX - arm, topY)
        ..lineTo(midX, topY)
        ..lineTo(midX, bottomY)
        ..lineTo(midX - arm, bottomY);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_AbBracketPainter oldDelegate) =>
      oldDelegate.isStart != isStart || oldDelegate.color != color;
}

/// Wraps expanded player artwork with touch gestures:
/// - Horizontal swipe left -> next track, swipe right -> previous track,
///   with damped drag visual feedback and spring-back animation.
/// - Double-tap left third / right third -> seek `-10s` / `+10s` with a brief
///   ripple and badge feedback overlay.
///
/// Only registers horizontal drag and double-tap recognizers so vertical
/// swipe-to-dismiss on the enclosing player sheet works without conflict.
class ExpandedArtworkGestures extends ConsumerStatefulWidget {
  const ExpandedArtworkGestures({
    super.key,
    required this.child,
    this.enableSwipe = true,
    this.enableDoubleTapSeek = true,
    this.seekDelta = const Duration(seconds: 10),
    this.accentColor,
    this.borderRadius = AppTokens.radiusXl,
  });

  final Widget child;
  final bool enableSwipe;
  final bool enableDoubleTapSeek;
  final Duration seekDelta;
  final Color? accentColor;
  final double borderRadius;

  @override
  ConsumerState<ExpandedArtworkGestures> createState() =>
      _ExpandedArtworkGesturesState();
}

class _ExpandedArtworkGesturesState
    extends ConsumerState<ExpandedArtworkGestures>
    with SingleTickerProviderStateMixin {
  static const double _kTriggerDistance = 56.0;
  static const double _kTriggerVelocity = 320.0;
  static const double _kMaxDragVisual = 72.0;

  late final AnimationController _springController;
  Animation<double>? _springAnimation;

  double _dragOffsetX = 0.0;
  Offset? _lastDoubleTapLocalPos;
  int _seekFeedbackDir = 0; // -1 backward, +1 forward
  bool _seekFeedbackVisible = false;
  Timer? _feedbackTimer;

  @override
  void initState() {
    super.initState();
    _springController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        final anim = _springAnimation;
        if (anim != null && mounted) {
          setState(() => _dragOffsetX = anim.value);
        }
      });
  }

  @override
  void dispose() {
    _feedbackTimer?.cancel();
    _springController.dispose();
    super.dispose();
  }

  void _animateSpringBack() {
    if (_dragOffsetX == 0.0) return;
    _springAnimation = Tween<double>(begin: _dragOffsetX, end: 0.0).animate(
      CurvedAnimation(parent: _springController, curve: Curves.easeOutBack),
    );
    _springController.forward(from: 0.0);
  }

  void _handleHorizontalDragStart(DragStartDetails details) {
    _springController.stop();
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    final state = ref.read(playbackProvider);
    if (state.currentTrack == null) return;
    final canNext =
        state.queue.hasNext || state.queue.repeatMode == RepeatMode.all;
    final delta = details.delta.dx;
    final resistedDelta = (delta < 0 && !canNext) ? delta * 0.25 : delta * 0.65;
    final next = (_dragOffsetX + resistedDelta).clamp(
      -_kMaxDragVisual,
      _kMaxDragVisual,
    );
    if (next != _dragOffsetX) {
      setState(() => _dragOffsetX = next);
    }
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    final state = ref.read(playbackProvider);
    final ctrl = ref.read(playbackControllerProvider);
    final velocity = details.primaryVelocity ?? 0.0;
    final offset = _dragOffsetX;
    _animateSpringBack();

    if (state.currentTrack == null) return;
    final canNext =
        state.queue.hasNext || state.queue.repeatMode == RepeatMode.all;

    if (offset <= -_kTriggerDistance || velocity <= -_kTriggerVelocity) {
      if (canNext) {
        AppHaptics.selection();
        unawaited(ctrl.next());
      }
    } else if (offset >= _kTriggerDistance || velocity >= _kTriggerVelocity) {
      AppHaptics.selection();
      unawaited(ctrl.previous());
    }
  }

  void _handleDoubleTapDown(TapDownDetails details) {
    _lastDoubleTapLocalPos = details.localPosition;
  }

  void _handleDoubleTap() {
    final localPos = _lastDoubleTapLocalPos;
    final box = context.findRenderObject() as RenderBox?;
    if (localPos == null || box == null || box.size.width <= 0) return;

    final width = box.size.width;
    final int direction;
    if (localPos.dx < width / 3) {
      direction = -1;
    } else if (localPos.dx > width * 2 / 3) {
      direction = 1;
    } else {
      return;
    }

    final state = ref.read(playbackProvider);
    final track = state.currentTrack;
    if (track == null) return;

    final dur = state.duration > Duration.zero
        ? state.duration
        : Duration(seconds: track.duration);
    final rawTarget = state.position + (widget.seekDelta * direction);
    final Duration target;
    if (rawTarget < Duration.zero) {
      target = Duration.zero;
    } else if (dur > Duration.zero && rawTarget > dur) {
      target = dur;
    } else {
      target = rawTarget;
    }

    AppHaptics.light();
    unawaited(ref.read(playbackControllerProvider).seek(target));

    _feedbackTimer?.cancel();
    setState(() {
      _seekFeedbackDir = direction;
      _seekFeedbackVisible = true;
    });
    _feedbackTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) {
        setState(() => _seekFeedbackVisible = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = widget.accentColor ?? c.accent;
    final dragProgress = (_dragOffsetX.abs() / _kTriggerDistance).clamp(
      0.0,
      1.0,
    );
    final scale = 1.0 - dragProgress * 0.03;

    return GestureDetector(
      key: const Key('expanded-artwork-gestures'),
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart:
          widget.enableSwipe ? _handleHorizontalDragStart : null,
      onHorizontalDragUpdate:
          widget.enableSwipe ? _handleHorizontalDragUpdate : null,
      onHorizontalDragEnd:
          widget.enableSwipe ? _handleHorizontalDragEnd : null,
      onHorizontalDragCancel:
          widget.enableSwipe ? _animateSpringBack : null,
      onDoubleTapDown:
          widget.enableDoubleTapSeek ? _handleDoubleTapDown : null,
      onDoubleTap: widget.enableDoubleTapSeek ? _handleDoubleTap : null,
      child: Transform.translate(
        offset: Offset(_dragOffsetX, 0),
        child: Transform.scale(
          scale: scale,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              widget.child,
              if (_dragOffsetX.abs() > 4.0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(widget.borderRadius),
                      child: Align(
                        alignment: _dragOffsetX < 0
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Opacity(
                            opacity: dragProgress,
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.58),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: accent.withValues(alpha: 0.65),
                                ),
                              ),
                              child: Icon(
                                _dragOffsetX < 0
                                    ? LucideIcons.skipForward
                                    : LucideIcons.skipBack,
                                size: 22,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: _seekFeedbackVisible && _seekFeedbackDir != 0
                          ? _ArtworkSeekFeedbackOverlay(
                              key: Key(
                                _seekFeedbackDir < 0
                                    ? 'artwork-seek-feedback-backward'
                                    : 'artwork-seek-feedback-forward',
                              ),
                              isForward: _seekFeedbackDir > 0,
                              seconds: widget.seekDelta.inSeconds,
                              accent: accent,
                            )
                          : const SizedBox.shrink(),
                    ),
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

class _ArtworkSeekFeedbackOverlay extends StatelessWidget {
  const _ArtworkSeekFeedbackOverlay({
    super.key,
    required this.isForward,
    required this.seconds,
    required this.accent,
  });

  final bool isForward;
  final int seconds;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final label = isForward ? '+${seconds}s' : '-${seconds}s';
    return Align(
      alignment: isForward ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.45,
        heightFactor: 1.0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: isForward ? Alignment.centerRight : Alignment.centerLeft,
              radius: 1.15,
              colors: [
                accent.withValues(alpha: 0.34),
                Colors.black.withValues(alpha: 0.24),
                Colors.transparent,
              ],
            ),
          ),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.68),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: accent.withValues(alpha: 0.6)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isForward ? LucideIcons.rotateCw : LucideIcons.rotateCcw,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Directional queue-synced `PageView` that reveals adjacent tracks on drag and
/// smoothly slides in the incoming track on Next/Prev or natural advance.
class QueueTrackPager extends ConsumerStatefulWidget {
  const QueueTrackPager({
    super.key,
    required this.itemBuilder,
    this.emptyBuilder,
    this.enableSwipe = true,
    this.clipBehavior = Clip.hardEdge,
  });

  final Widget Function(BuildContext context, QueueItem item) itemBuilder;
  final WidgetBuilder? emptyBuilder;
  final bool enableSwipe;
  final Clip clipBehavior;

  @override
  ConsumerState<QueueTrackPager> createState() => _QueueTrackPagerState();
}

class _QueueTrackPagerState extends ConsumerState<QueueTrackPager> {
  PageController? _controller;
  int _syncedPage = 0;
  int _syncedCount = 0;
  bool _hasActiveUserDrag = false;
  bool _wasTickerEnabled = true;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  PageController _ensureController(int initialPage) {
    final existing = _controller;
    if (existing != null) return existing;
    _syncedPage = initialPage;
    final ctrl = PageController(initialPage: initialPage, keepPage: false);
    _controller = ctrl;
    return ctrl;
  }

  @override
  Widget build(BuildContext context) {
    final pagerWindow = ref.watch(
      playbackProvider.select((s) {
        final items = s.queue.items;
        if (items.isEmpty) {
          return (
            isEmpty: true,
            safeIndex: 0,
            canSwipe: false,
            prevUid: null as String?,
            currUid: null as String?,
            nextUid: null as String?,
          );
        }
        final idx = s.queue.currentIndex.clamp(0, items.length - 1);
        return (
          isEmpty: false,
          safeIndex: idx,
          canSwipe: items.length > 1,
          prevUid: idx > 0 ? items[idx - 1].uid : null,
          currUid: items[idx].uid,
          nextUid: idx + 1 < items.length ? items[idx + 1].uid : null,
        );
      }),
    );
    final queue = ref.read(playbackProvider).queue;
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    ref.listen<QueueState>(playbackProvider.select((s) => s.queue), (
      prev,
      next,
    ) {
      if (next.items.isEmpty) {
        _syncedCount = 0;
        _syncedPage = 0;
        _hasActiveUserDrag = false;
        return;
      }
      final target = next.currentIndex.clamp(0, next.items.length - 1);
      final sameLength = next.items.length == _syncedCount;
      _syncedCount = next.items.length;

      final ctrl = _controller;
      if (ctrl == null || !ctrl.hasClients) {
        _syncedPage = target;
        _hasActiveUserDrag = false;
        return;
      }
      if (target == _syncedPage) return;

      final prevPage = _syncedPage;
      final sameQueue =
          prev != null &&
          sameLength &&
          prevPage >= 0 &&
          prevPage < prev.items.length &&
          prevPage < next.items.length &&
          prev.items[prevPage].uid == next.items[prevPage].uid;
      _syncedPage = target;
      _hasActiveUserDrag = false;

      final activeTicker = mounted && TickerMode.valuesOf(context).enabled;
      final routeCurrent =
          mounted && (ModalRoute.of(context)?.isCurrent ?? true);
      if (activeTicker &&
          routeCurrent &&
          sameQueue &&
          (target - prevPage).abs() == 1) {
        unawaited(
          ctrl.animateToPage(
            target,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          ),
        );
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ctrl.hasClients) {
            ctrl.jumpToPage(target);
          }
        });
      }
    });

    if (pagerWindow.isEmpty || queue.items.isEmpty) {
      _syncedCount = 0;
      _syncedPage = 0;
      _hasActiveUserDrag = false;
      _wasTickerEnabled = tickerEnabled;
      return widget.emptyBuilder?.call(context) ?? const SizedBox.shrink();
    }

    final safeIndex = pagerWindow.safeIndex.clamp(0, queue.items.length - 1);
    final needsInitialSnap = _syncedCount == 0 || _syncedPage != safeIndex;
    _syncedCount = queue.items.length;
    final controller = _ensureController(safeIndex);

    // When a background MiniPlayerCard wakes back up (TickerMode false -> true),
    // or when the pager remounts after an empty queue, snap straight to the
    // authoritative queue index with no catch-up animation.
    if ((tickerEnabled && !_wasTickerEnabled) || needsInitialSnap) {
      _hasActiveUserDrag = false;
      _syncedPage = safeIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !controller.hasClients) return;
        if (controller.page?.round() != safeIndex) {
          controller.jumpToPage(safeIndex);
        }
      });
    }
    _wasTickerEnabled = tickerEnabled;

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification) {
          _hasActiveUserDrag = notification.dragDetails != null;
        } else if (notification is ScrollEndNotification) {
          _hasActiveUserDrag = false;
        }
        return false;
      },
      child: PageView.builder(
        controller: controller,
        clipBehavior: widget.clipBehavior,
        physics: widget.enableSwipe && pagerWindow.canSwipe
            ? const PageScrollPhysics()
            : const NeverScrollableScrollPhysics(),
        itemCount: queue.items.length,
        onPageChanged: (page) {
          if (!_hasActiveUserDrag) return;
          final routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
          if (!routeCurrent || !TickerMode.valuesOf(context).enabled) {
            _hasActiveUserDrag = false;
            return;
          }
          if (page == _syncedPage) return;
          _syncedPage = page;
          AppHaptics.selection();
          unawaited(ref.read(playbackControllerProvider).jumpToQueueIndex(page));
        },
        itemBuilder: (context, idx) {
          final items = ref.read(playbackProvider).queue.items;
          if (idx < 0 || idx >= items.length) {
            return const SizedBox.shrink();
          }
          return widget.itemBuilder(context, items[idx]);
        },
      ),
    );
  }
}

/// Mobile / tablet floating mini player card.
class MiniPlayerCard extends ConsumerWidget {
  const MiniPlayerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final hasQueue = ref.watch(
      playbackProvider.select((s) => s.queue.items.isNotEmpty),
    );
    final playing = ref.watch(playbackProvider.select((s) => s.playing));
    final showMiniPlayer = track != null || hasQueue || playing;
    final lastError = ref.watch(playbackProvider.select((s) => s.lastError));
    final retryAttempt = ref.watch(
      playbackProvider.select((s) => s.retryAttempt),
    );
    final swipeDownToDismiss = ref.watch(
      settingsProvider.select((s) => s.miniPlayerSwipeDownToDismiss),
    );
    final ctrl = ref.read(playbackControllerProvider);

    Widget buildTrackRow(Track? rowTrack) => Row(
      children: [
        if (rowTrack != null)
          CoverArtView(
            coverIdOrUrl: trackCoverId(rowTrack),
            size: CoverSizes.miniPlayer,
            radius: AppTokens.radiusSm,
          )
        else
          Container(
            width: CoverSizes.miniPlayer,
            height: CoverSizes.miniPlayer,
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
            child: Icon(
              LucideIcons.disc3,
              size: 18,
              color: c.faint,
            ),
          ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: MarqueeText(
                      rowTrack?.title ?? context.l10n.plrReadyToPlay,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                      trailing: rowTrack != null && rowTrack.isExplicit
                          ? const ExplicitBadge(compact: true)
                          : null,
                      trailingWidth: rowTrack != null && rowTrack.isExplicit
                          ? ExplicitBadge.boxSizeFor(compact: true)
                          : 0.0,
                      trailingSpacing: 5.0,
                    ),
                  ),
                  if (rowTrack != null) ...[
                    const SizedBox(width: 6),
                    const QualityChip(dense: true),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              MarqueeText(
                retryAttempt > 0
                    ? context.l10n.plrRetryingStream(retryAttempt)
                    : (rowTrack != null
                          ? rowTrack.formattedArtist
                          : context.l10n.plrTapAnyTrackToPlay),
                style: TextStyle(
                  fontSize: 12.5,
                  color: retryAttempt > 0 ? c.warn : c.dim,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (lastError != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: _PlayerErrorBanner(
              message: lastError,
              onDismiss: ctrl.dismissError,
            ),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: showMiniPlayer
              ? _MiniPlayerSwipeDownDismiss(
                  key: const Key('mini-player-card-swipe-dismiss'),
                  enabled: swipeDownToDismiss && track != null,
                  margin: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                  onDismissed: () => unawaited(ctrl.stopAndClearQueue()),
                  child: Container(
            height: AppTokens.miniCardHeight,
            decoration: BoxDecoration(
              color: c.elevated,
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              border: Border.all(color: c.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: track != null
                  ? () {
                      AppHaptics.light();
                      ref.read(playerSurfaceProvider.notifier).openExpanded();
                    }
                  : null,
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12, right: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: QueueTrackPager(
                              emptyBuilder: (_) => buildTrackRow(null),
                              itemBuilder: (_, item) =>
                                  buildTrackRow(item.track),
                            ),
                          ),
                          IconButton(
                            tooltip: playing
                                ? context.l10n.commonPause
                                : context.l10n.commonPlay,
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: track != null
                                ? () {
                                    AppHaptics.light();
                                    unawaited(ctrl.togglePlayPause());
                                  }
                                : null,
                            icon: Icon(
                              playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 26,
                              color: track != null ? c.text : c.faint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _MiniCardProgressStrip(track: track),
                ],
              ),
            ),
          ),
        )
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }
}

/// Interactive slide-down wrapper for the mini player (Finamp-style).
/// Dragging downward past the threshold stops playback and clears the queue.
class _MiniPlayerSwipeDownDismiss extends StatefulWidget {
  const _MiniPlayerSwipeDownDismiss({
    super.key,
    required this.enabled,
    required this.onDismissed,
    required this.child,
    this.margin = EdgeInsets.zero,
    this.borderRadius = BorderRadius.zero,
  });

  final bool enabled;
  final VoidCallback onDismissed;
  final Widget child;
  final EdgeInsetsGeometry margin;
  final BorderRadius borderRadius;

  @override
  State<_MiniPlayerSwipeDownDismiss> createState() =>
      _MiniPlayerSwipeDownDismissState();
}

class _MiniPlayerSwipeDownDismissState
    extends State<_MiniPlayerSwipeDownDismiss> {
  static const double _kDismissThreshold = 32.0;
  static const double _kMaxDragOffset = 72.0;
  static const double _kFlingVelocity = 420.0;

  double _dragOffset = 0.0;
  bool _dragging = false;
  bool _crossedThreshold = false;

  void _handleDragStart(DragStartDetails _) {
    setState(() {
      _dragging = true;
      _crossedThreshold = false;
    });
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final next = (_dragOffset + details.delta.dy).clamp(0.0, _kMaxDragOffset);
    final crossed = next >= _kDismissThreshold;
    if (crossed && !_crossedThreshold) {
      AppHaptics.selection();
    }
    setState(() {
      _dragOffset = next;
      _crossedThreshold = crossed;
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final shouldDismiss =
        _dragOffset >= _kDismissThreshold || velocity >= _kFlingVelocity;
    setState(() {
      _dragging = false;
      _dragOffset = 0.0;
      _crossedThreshold = false;
    });
    if (shouldDismiss) {
      AppHaptics.medium();
      widget.onDismissed();
    }
  }

  void _handleDragCancel() {
    setState(() {
      _dragging = false;
      _dragOffset = 0.0;
      _crossedThreshold = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return Padding(padding: widget.margin, child: widget.child);
    }

    final c = context.colors;
    final progress = (_dragOffset / _kDismissThreshold).clamp(0.0, 1.0);
    final active = _dragOffset > 1.0;

    return Padding(
      padding: widget.margin,
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: _handleDragStart,
        onVerticalDragUpdate: _handleDragUpdate,
        onVerticalDragEnd: _handleDragEnd,
        onVerticalDragCancel: _handleDragCancel,
        child: ClipRRect(
          borderRadius: widget.borderRadius,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (active)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: (_crossedThreshold ? c.err : c.accent)
                          .withValues(alpha: 0.14 * progress),
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.circleStop,
                              size: 14,
                              color: _crossedThreshold ? c.err : c.dim,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _crossedThreshold
                                  ? context.l10n.plrReleaseToStopClearQueue
                                  : context.l10n.plrSwipeDownToStop,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _crossedThreshold ? c.err : c.dim,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              AnimatedSlide(
                offset: Offset(0, _dragOffset / 64.0),
                duration: _dragging
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: (1.0 - (_dragOffset / 110.0)).clamp(0.45, 1.0),
                  duration: _dragging
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: widget.child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniCardProgressStrip extends ConsumerWidget {
  const _MiniCardProgressStrip({required this.track});

  final Track? track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pos = ref.watch(playbackProvider.select((s) => s.position));
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final buffer = ref.watch(playbackProvider.select((s) => s.buffer));
    final durMs = dur.inMilliseconds > 0
        ? dur.inMilliseconds
        : ((track?.duration ?? 0) * 1000);
    final progress = durMs > 0
        ? (pos.inMilliseconds / durMs).clamp(0.0, 1.0)
        : 0.0;
    final bufProgress = durMs > 0
        ? (buffer.inMilliseconds / durMs).clamp(0.0, 1.0)
        : 0.0;

    return SizedBox(
      height: 2,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: c.line),
          if (bufProgress > progress)
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: bufProgress,
              child: ColoredBox(color: c.accent.withValues(alpha: 0.36)),
            ),
          if (progress > 0)
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: progress,
              child: ColoredBox(color: c.accent),
            ),
        ],
      ),
    );
  }
}

class _PlayerErrorBanner extends StatelessWidget {
  const _PlayerErrorBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.err.withValues(alpha: 0.16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(
          children: [
            Icon(LucideIcons.circleAlert, size: 15, color: c.err),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: c.text),
              ),
            ),
            IconButton(
              tooltip: context.l10n.plrDismiss,
              visualDensity:
                  MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax ||
                      isMobilePlatform
                  ? VisualDensity.standard
                  : VisualDensity.compact,
              constraints:
                  MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax ||
                      isMobilePlatform
                  ? const BoxConstraints(minWidth: 48, minHeight: 48)
                  : null,
              onPressed: onDismiss,
              icon: Icon(LucideIcons.x, size: 14, color: c.dim),
            ),
          ],
        ),
      ),
    );
  }
}

SliderThemeData _compactSliderTheme(
  BuildContext context, {
  bool touchFriendly = false,
  double scale = 1.0,
}) {
  final c = context.colors;
  return SliderThemeData(
    trackHeight: touchFriendly ? 4 : 3 * scale,
    thumbShape: RoundSliderThumbShape(
      enabledThumbRadius: touchFriendly ? 7 : 5.5 * scale,
    ),
    overlayShape: RoundSliderOverlayShape(
      overlayRadius: touchFriendly ? 24 : 11 * scale,
    ),
    activeTrackColor: c.accent,
    secondaryActiveTrackColor: c.accent.withValues(alpha: 0.42),
    inactiveTrackColor: c.line,
    thumbColor: c.text,
  );
}

RelativeRect _menuPositionAt(BuildContext context, Offset globalPos) {
  final overlay =
      Overlay.of(context, rootOverlay: true).context.findRenderObject()
          as RenderBox;
  final local = overlay.globalToLocal(globalPos);
  return RelativeRect.fromRect(
    Rect.fromPoints(local, local),
    Offset.zero & overlay.size,
  );
}

class _AdaptiveMenuAction {
  const _AdaptiveMenuAction({
    required this.value,
    required this.label,
    required this.icon,
    this.destructive = false,
  });

  final String value;
  final String label;
  final IconData icon;
  final bool destructive;
}

Future<String?> _showAdaptiveActionMenu({
  required BuildContext context,
  required Offset globalPos,
  required String title,
  String? subtitle,
  String? coverId,
  bool circularCover = false,
  IconData? fallbackIcon,
  required List<_AdaptiveMenuAction> actions,
}) async {
  final width = MediaQuery.sizeOf(context).width;
  if (width >= AppLayoutClass.compactMax) {
    final c = context.colors;
    return showMenu<String>(
      context: context,
      useRootNavigator: true,
      position: _menuPositionAt(context, globalPos),
      items: [
        for (final a in actions)
          PopupMenuItem<String>(
            value: a.value,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  a.icon,
                  size: 16,
                  color: a.destructive ? c.err : c.dim,
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    a.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: a.destructive ? TextStyle(color: c.err) : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  final c = context.colors;
  AppHaptics.medium();
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: c.elevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.spaceLg,
                  AppTokens.spaceMd,
                  AppTokens.spaceSm,
                  AppTokens.spaceSm,
                ),
                child: Row(
                  children: [
                    if (coverId != null || fallbackIcon != null) ...[
                      CoverArtView(
                        coverIdOrUrl: coverId ?? '',
                        size: 44,
                        radius: AppTokens.radiusMd,
                        isCircular: circularCover,
                        fallbackIcon: fallbackIcon ?? LucideIcons.disc3,
                      ),
                      const SizedBox(width: AppTokens.spaceMd),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(sheetCtx).textTheme.titleMedium,
                          ),
                          if (subtitle != null && subtitle.isNotEmpty)
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.dim, fontSize: 12),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: sheetCtx.l10n.commonClose,
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(LucideIcons.x, size: 18),
                    ),
                  ],
                ),
              ),
              Divider(color: c.line, height: 1),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final a in actions)
                      ListTile(
                        leading: Icon(
                          a.icon,
                          size: 19,
                          color: a.destructive ? c.err : c.text,
                        ),
                        title: Text(
                          a.label,
                          style: a.destructive
                              ? TextStyle(color: c.err)
                              : null,
                        ),
                        onTap: () => Navigator.of(sheetCtx).pop(a.value),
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

Future<void> showTrackContextMenuAt({
  required BuildContext context,
  required WidgetRef ref,
  required Track track,
  required Offset globalPos,
  List<Track> trackList = const [],
  int listIndex = 0,
  bool includePlay = true,
  bool includeAlbumAction = false,
  VoidCallback? onNavigateAway,
}) async {
  final ctrl = ref.read(playbackControllerProvider);
  final dm = ref.read(downloadManagerProvider);
  final activeSrv = ref.read(activeServerProvider);
  final publicShare = ref.read(publicShareSessionProvider);
  final hasAccount =
      activeSrv != null && !usesPublicShareFor(activeSrv, publicShare, track.id);
  final canEditTags =
      hasAccount && activeSrv.isOnzoku && !track.id.startsWith('fed:');
  final dlState = ref.read(downloadsProvider);
  final isTrackOffline = dlState.isTrackQueuedOrDone(track.id);
  final canPlayFromList = includePlay && trackList.isNotEmpty;
  final starred = hasAccount && isTrackStarred(ref, track);
  final pbSnapshot = ref.read(playbackProvider);
  final canBookmark =
      hasAccount &&
      !track.id.startsWith('radio:') &&
      pbSnapshot.currentTrack?.id == track.id;
  final selected = await _showAdaptiveActionMenu(
    context: context,
    globalPos: globalPos,
    title: track.title,
    subtitle: track.formattedArtist,
    coverId: trackCoverId(track),
    fallbackIcon: LucideIcons.music,
    actions: [
      if (canPlayFromList)
        _AdaptiveMenuAction(
          value: 'play',
          label: context.l10n.commonPlay,
          icon: LucideIcons.play,
        ),
      _AdaptiveMenuAction(
        value: 'next',
        label: context.l10n.actionPlayNext,
        icon: LucideIcons.listStart,
      ),
      _AdaptiveMenuAction(
        value: 'queue',
        label: context.l10n.actionAddToQueue,
        icon: LucideIcons.listPlus,
      ),
      if (hasAccount) ...[
        _AdaptiveMenuAction(
          value: 'star',
          label: starred ? context.l10n.plrRemoveStar : context.l10n.plrStar,
          icon: starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        ),
        _AdaptiveMenuAction(
          value: 'rate',
          label: track.userRating != null && track.userRating! > 0
              ? context.l10n.plrRateWithStars(track.userRating!)
              : context.l10n.plrRateEllipsis,
          icon: Icons.star_outline_rounded,
        ),
      ],
      if (hasAccount && DownloadStorage.isSupported)
        _AdaptiveMenuAction(
          value: 'download',
          label: isTrackOffline
              ? context.l10n.plrRemoveDownload
              : context.l10n.commonDownload,
          icon: isTrackOffline ? LucideIcons.trash2 : LucideIcons.download,
          destructive: isTrackOffline,
        ),
      if (hasAccount) ...[
        _AdaptiveMenuAction(
          value: 'playlist',
          label: '${context.l10n.actionAddToPlaylist}…',
          icon: LucideIcons.listMusic,
        ),
        if (canBookmark)
          _AdaptiveMenuAction(
            value: 'bookmark',
            label: context.l10n.plrSaveBookmarkEllipsis,
            icon: LucideIcons.bookmarkPlus,
          ),
        _AdaptiveMenuAction(
          value: 'radio',
          label: context.l10n.actionStartRadio,
          icon: LucideIcons.radio,
        ),
        if (activeSrv.isOnzoku && !track.id.startsWith('fed:'))
          _AdaptiveMenuAction(
            value: 'sonic_path',
            label: context.l10n.plrBuildAcousticBridgeEllipsis,
            icon: LucideIcons.waypoints,
          ),
        _AdaptiveMenuAction(
          value: 'share',
          label: '${context.l10n.commonShare}…',
          icon: LucideIcons.share2,
        ),
      ],
      _AdaptiveMenuAction(
        value: 'info',
        label: context.l10n.trackInfoTitle,
        icon: LucideIcons.info,
      ),
      if (canEditTags)
        _AdaptiveMenuAction(
          value: 'edit_tags',
          label: '${context.l10n.actionEditTags}…',
          icon: LucideIcons.tags,
        ),
      if (hasAccount && includeAlbumAction && track.albumId.isNotEmpty)
        _AdaptiveMenuAction(
          value: 'album',
          label: context.l10n.actionGoToAlbum,
          icon: LucideIcons.disc3,
        ),
      if (hasAccount && track.navigableArtists.any((a) => a.id.isNotEmpty))
        _AdaptiveMenuAction(
          value: 'artist',
          label: context.l10n.actionGoToArtist,
          icon: LucideIcons.user,
        ),
    ],
  );
  switch (selected) {
    case 'play':
      if (canPlayFromList) {
        await ctrl.playTracks(trackList, startIndex: listIndex);
      }
    case 'next':
      await ctrl.playNext([track]);
    case 'queue':
      await ctrl.addToQueue([track]);
    case 'star':
      if (context.mounted) {
        await toggleTrackStar(context, ref, track, currentStarred: starred);
      }
    case 'rate':
      if (context.mounted) {
        await showRatingDialog(
          context,
          ref,
          itemId: track.id,
          title: track.title,
          subtitle: track.formattedArtist,
          initialRating: track.userRating ?? 0,
          isTrack: true,
          albumId: track.albumId.isNotEmpty ? track.albumId : null,
          artistId: track.artistId.isNotEmpty ? track.artistId : null,
        );
      }
    case 'info':
      if (context.mounted) {
        await showTrackInfoSheet(
          context,
          ref,
          track,
          onNavigateAway: onNavigateAway,
        );
      }
    case 'download':
      if (isTrackOffline) {
        await dm.removeTrackDownload(track.id);
      } else {
        await dm.enqueueTracks([track]);
      }
    case 'playlist':
      if (context.mounted) {
        await showAddToPlaylistDialog(
          context,
          ref,
          songIds: [track.id],
          itemLabel: track.title,
        );
      }
    case 'bookmark':
      if (context.mounted) {
        final saved = await showSaveBookmarkDialog(
          context,
          ref,
          track: track,
          position: ref.read(playbackProvider).position,
        );
        if (saved) ref.invalidate(playerBookmarksProvider);
      }
    case 'radio':
      await ctrl.startRadio(track, fallbackPool: trackList);
    case 'sonic_path':
      if (context.mounted) {
        await showSonicPathDialog(context, ref, startTrack: track);
      }
    case 'share':
      if (context.mounted) {
        await showCreateShareDialog(
          context,
          ref,
          itemIds: [track.id],
          itemLabel: track.title,
          kind: ShareKind.track,
        );
      }
    case 'edit_tags':
      if (context.mounted) {
        await showSongTagEditorDialog(
          context,
          ref,
          songId: track.id,
          initialTitle: track.title,
          albumId: track.albumId.isNotEmpty ? track.albumId : null,
          artistId: track.artistId.isNotEmpty ? track.artistId : null,
        );
      }
    case 'album':
      if (context.mounted && track.albumId.isNotEmpty) {
        onNavigateAway?.call();
        unawaited(
          context.push('/album/${Uri.encodeComponent(track.albumId)}'),
        );
      }
    case 'artist':
      if (context.mounted && track.navigableArtists.any((a) => a.id.isNotEmpty)) {
        await navigateToArtistOrPick(
          context,
          track.navigableArtists,
          onBeforeNavigate: onNavigateAway,
        );
      }
  }
}

class PlayableTrackRow extends ConsumerWidget {
  const PlayableTrackRow({
    super.key,
    required this.track,
    required this.trackList,
    required this.listIndex,
    this.displayIndex,
    this.showCover = false,
    this.includeAlbumAction = false,
  });

  final Track track;
  final List<Track> trackList;
  final int listIndex;
  final int? displayIndex;
  final bool showCover;
  final bool includeAlbumAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isActive = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id == track.id),
    );
    final isPlaying = ref.watch(
      playbackProvider.select(
        (s) => s.currentTrack?.id == track.id && s.playing,
      ),
    );
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        activeSrv != null &&
        !usesPublicShareFor(activeSrv, publicShare, track.id);
    final ctrl = ref.read(playbackControllerProvider);

    Future<void> showMenuAt(Offset globalPos) => showTrackContextMenuAt(
      context: context,
      ref: ref,
      track: track,
      globalPos: globalPos,
      trackList: trackList,
      listIndex: listIndex,
      includeAlbumAction: includeAlbumAction,
    );

    return GestureDetector(
      onSecondaryTapDown: (d) => showMenuAt(d.globalPosition),
      onLongPressStart: (d) => showMenuAt(d.globalPosition),
      child: TrackRowTile(
        track: track,
        index: displayIndex,
        showCover: showCover,
        isActive: isActive,
        isPlaying: isPlaying,
        onTap: isActive
            ? ctrl.togglePlayPause
            : () => ctrl.playTracks(trackList, startIndex: listIndex),
        onPlayNext: () => ctrl.playNext([track]),
        onAddToQueue: () => ctrl.addToQueue([track]),
        onOpenAlbum:
            hasAccount && includeAlbumAction && track.albumId.isNotEmpty
            ? () =>
                  context.push('/album/${Uri.encodeComponent(track.albumId)}')
            : null,
        onMenuPressed: showMenuAt,
      ),
    );
  }
}

Widget buildPlayableTrackRow({
  required BuildContext context,
  required WidgetRef ref,
  required Track track,
  required List<Track> trackList,
  required int listIndex,
  int? displayIndex,
  bool showCover = false,
  bool includeAlbumAction = false,
}) => PlayableTrackRow(
  track: track,
  trackList: trackList,
  listIndex: listIndex,
  displayIndex: displayIndex,
  showCover: showCover,
  includeAlbumAction: includeAlbumAction,
);

/// Adaptive QAM for Albums across Home, Search, Library, and Artist detail.
Future<void> showAlbumContextMenu(
  BuildContext context,
  WidgetRef ref,
  Album album,
  Offset globalPos, {
  VoidCallback? onNavigateAway,
}) async {
  final dm = ref.read(downloadManagerProvider);
  final ctrl = ref.read(playbackControllerProvider);
  final activeSrv = ref.read(activeServerProvider);
  final canEditTags =
      activeSrv?.isOnzoku == true && !album.id.startsWith('fed:');
  final isAlbumSaved = ref
      .read(downloadsProvider)
      .albums
      .any((a) => a.id == album.id);
  final starred = isAlbumStarred(ref, album);
  final selected = await _showAdaptiveActionMenu(
    context: context,
    globalPos: globalPos,
    title: album.name,
    subtitle: album.formattedArtist,
    coverId: album.coverArt,
    fallbackIcon: LucideIcons.disc3,
    actions: [
      _AdaptiveMenuAction(
        value: 'play',
        label: context.l10n.commonPlay,
        icon: LucideIcons.play,
      ),
      _AdaptiveMenuAction(
        value: 'shuffle',
        label: context.l10n.commonShuffle,
        icon: LucideIcons.shuffle,
      ),
      _AdaptiveMenuAction(
        value: 'next',
        label: context.l10n.actionPlayNext,
        icon: LucideIcons.listStart,
      ),
      _AdaptiveMenuAction(
        value: 'queue',
        label: context.l10n.actionAddToQueue,
        icon: LucideIcons.listPlus,
      ),
      _AdaptiveMenuAction(
        value: 'star',
        label: starred ? context.l10n.plrRemoveStar : context.l10n.plrStar,
        icon: starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      ),
      _AdaptiveMenuAction(
        value: 'rate',
        label: album.userRating > 0
            ? context.l10n.plrRateWithStars(album.userRating)
            : context.l10n.plrRateEllipsis,
        icon: Icons.star_outline_rounded,
      ),
      if (DownloadStorage.isSupported)
        _AdaptiveMenuAction(
          value: 'download',
          label: isAlbumSaved
              ? context.l10n.plrRemoveDownload
              : context.l10n.plrDownloadAlbum,
          icon: isAlbumSaved ? LucideIcons.trash2 : LucideIcons.download,
          destructive: isAlbumSaved,
        ),
      _AdaptiveMenuAction(
        value: 'playlist',
        label: '${context.l10n.actionAddToPlaylist}…',
        icon: LucideIcons.listMusic,
      ),
      _AdaptiveMenuAction(
        value: 'radio',
        label: context.l10n.actionStartRadio,
        icon: LucideIcons.radio,
      ),
      _AdaptiveMenuAction(
        value: 'share',
        label: '${context.l10n.commonShare}…',
        icon: LucideIcons.share2,
      ),
      if (canEditTags)
        _AdaptiveMenuAction(
          value: 'edit_tags',
          label: '${context.l10n.actionEditTags}…',
          icon: LucideIcons.tags,
        ),
      _AdaptiveMenuAction(
        value: 'open',
        label: context.l10n.actionGoToAlbum,
        icon: LucideIcons.arrowUpRight,
      ),
    ],
  );
  if (selected == null) return;
  if (selected == 'star') {
    if (context.mounted) {
      await toggleAlbumStar(context, ref, album, currentStarred: starred);
    }
    return;
  }
  if (selected == 'rate') {
    if (context.mounted) {
      await showRatingDialog(
        context,
        ref,
        itemId: album.id,
        title: album.name,
        subtitle: album.formattedArtist,
        initialRating: album.userRating,
        albumId: album.id,
        artistId: album.artistId.isNotEmpty ? album.artistId : null,
      );
    }
    return;
  }
  if (selected == 'edit_tags') {
    if (context.mounted) {
      await showAlbumTagEditorDialog(
        context,
        ref,
        albumId: album.id,
        initialName: album.name,
      );
    }
    return;
  }
  if (selected == 'open') {
    if (context.mounted) {
      onNavigateAway?.call();
      unawaited(context.push('/album/${Uri.encodeComponent(album.id)}'));
    }
    return;
  }
  if (selected == 'download' && isAlbumSaved) {
    await dm.removeContainerDownload('album', album.id);
    return;
  }
  final List<Track> tracks;
  if (album.songs.isNotEmpty) {
    tracks = album.songs;
  } else {
    if (!context.mounted) return;
    tracks = (await ref.read(albumDetailProvider(album.id).future)).album.songs;
  }
  if (tracks.isEmpty) return;
  switch (selected) {
    case 'play':
      await ctrl.playTracks(tracks, startIndex: 0);
    case 'shuffle':
      await ctrl.playTracks(tracks, shuffle: true, pickRandomStart: true);
    case 'next':
      await ctrl.playNext(tracks);
    case 'queue':
      await ctrl.addToQueue(tracks);
    case 'download':
      await dm.enqueueAlbum(album, tracks);
    case 'playlist':
      if (context.mounted) {
        await showAddToPlaylistDialog(
          context,
          ref,
          songIds: [for (final t in tracks) t.id],
          itemLabel: album.name,
        );
      }
    case 'radio':
      await ctrl.startRadio(tracks.first, fallbackPool: tracks);
    case 'share':
      if (context.mounted) {
        await showCreateShareDialog(
          context,
          ref,
          itemIds: [for (final t in tracks) t.id],
          itemLabel: album.name,
          kind: ShareKind.album,
        );
      }
  }
}

/// Adaptive QAM for Playlists.
Future<void> showPlaylistContextMenu(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
  Offset globalPos,
) async {
  final dm = ref.read(downloadManagerProvider);
  final ctrl = ref.read(playbackControllerProvider);
  final isOnzoku = ref.read(activeServerProvider)?.isOnzoku == true;
  final isPlaylistSaved = ref
      .read(downloadsProvider)
      .playlists
      .any((p) => p.id == playlist.id);
  final selected = await _showAdaptiveActionMenu(
    context: context,
    globalPos: globalPos,
    title: playlist.name,
    subtitle: context.l10n.trackCountLabel(playlist.songCount),
    coverId: playlist.displayCoverArt,
    fallbackIcon: LucideIcons.listMusic,
    actions: [
      _AdaptiveMenuAction(
        value: 'play',
        label: context.l10n.commonPlay,
        icon: LucideIcons.play,
      ),
      _AdaptiveMenuAction(
        value: 'shuffle',
        label: context.l10n.commonShuffle,
        icon: LucideIcons.shuffle,
      ),
      _AdaptiveMenuAction(
        value: 'next',
        label: context.l10n.actionPlayNext,
        icon: LucideIcons.listStart,
      ),
      _AdaptiveMenuAction(
        value: 'queue',
        label: context.l10n.actionAddToQueue,
        icon: LucideIcons.listPlus,
      ),
      if (DownloadStorage.isSupported)
        _AdaptiveMenuAction(
          value: 'download',
          label: isPlaylistSaved
              ? context.l10n.plrRemoveDownload
              : context.l10n.plrDownloadPlaylist,
          icon: isPlaylistSaved ? LucideIcons.trash2 : LucideIcons.download,
          destructive: isPlaylistSaved,
        ),
      _AdaptiveMenuAction(
        value: 'edit',
        label: context.l10n.plrRenameEditEllipsis,
        icon: LucideIcons.pencil,
      ),
      if (isOnzoku)
        _AdaptiveMenuAction(
          value: 'export_m3u8',
          label: context.l10n.plrExportM3u8Ellipsis,
          icon: LucideIcons.fileDown,
        ),
      _AdaptiveMenuAction(
        value: 'share',
        label: '${context.l10n.commonShare}…',
        icon: LucideIcons.share2,
      ),
      _AdaptiveMenuAction(
        value: 'open',
        label: context.l10n.plrGoToPlaylist,
        icon: LucideIcons.arrowUpRight,
      ),
      _AdaptiveMenuAction(
        value: 'delete',
        label: context.l10n.actionDeletePlaylist,
        icon: LucideIcons.trash2,
        destructive: true,
      ),
    ],
  );
  if (selected == null) return;
  if (selected == 'open') {
    if (context.mounted) {
      unawaited(context.push('/playlist/${Uri.encodeComponent(playlist.id)}'));
    }
    return;
  }
  if (selected == 'download' && isPlaylistSaved) {
    await dm.removeContainerDownload('playlist', playlist.id);
    return;
  }
  if (selected == 'edit') {
    if (context.mounted) await editPlaylistOrSmart(context, ref, playlist);
    return;
  }
  if (selected == 'export_m3u8') {
    if (context.mounted) await exportPlaylistM3U8Action(context, ref, playlist);
    return;
  }
  if (selected == 'delete') {
    if (context.mounted) await deletePlaylistOrSmart(context, ref, playlist);
    return;
  }
  final Playlist full;
  if (playlist.entries.isNotEmpty) {
    full = playlist;
  } else {
    if (!context.mounted) return;
    full = await ref.read(playlistDetailProvider(playlist.id).future);
  }
  if (full.entries.isEmpty) return;
  switch (selected) {
    case 'play':
      await ctrl.playTracks(full.entries, startIndex: 0);
    case 'shuffle':
      await ctrl.playTracks(full.entries, shuffle: true, pickRandomStart: true);
    case 'next':
      await ctrl.playNext(full.entries);
    case 'queue':
      await ctrl.addToQueue(full.entries);
    case 'download':
      await dm.enqueuePlaylist(full, full.entries);
    case 'share':
      if (context.mounted) {
        await showCreateShareDialog(
          context,
          ref,
          itemIds: [for (final t in full.entries) t.id],
          itemLabel: playlist.name,
          kind: ShareKind.playlist,
        );
      }
  }
}

void _invalidatePlaylistCachesWithContainer(
  ProviderContainer container, {
  String? playlistId,
}) {
  final srv = container.read(activeServerProvider);
  if (srv != null) {
    final cache = container.read(serverCacheProvider);
    cache.invalidate(srv.id, 'playlists');
    cache.invalidate(srv.id, 'homeFeed');
    cache.invalidate(srv.id, 'libraryOverview');
    if (playlistId != null && playlistId.isNotEmpty) {
      cache.invalidate(srv.id, 'playlist::$playlistId');
    }
  }
  unawaited(container.read(playlistsProvider.notifier).revalidate());
  unawaited(container.read(homeFeedProvider.notifier).revalidate());
  unawaited(container.read(libraryOverviewProvider.notifier).revalidate());
  if (playlistId != null && playlistId.isNotEmpty) {
    container.invalidate(playlistDetailProvider(playlistId));
  }
}

/// Edits a regular playlist or smart playlist (`smart:*`) via the appropriate API.
Future<void> editPlaylistOrSmart(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
) async {
  if (!playlist.id.startsWith('smart:')) {
    await showEditPlaylistDialog(context, ref, playlist);
    return;
  }
  final container = ProviderScope.containerOf(context, listen: false);
  final client = ref.read(subsonicClientProvider);
  if (client == null) return;
  try {
    final smartList = await client.getSmartPlaylists();
    if (!context.mounted) return;
    final rawId = playlist.id.substring('smart:'.length);
    final existing = smartList
        .where((sp) => sp.id == playlist.id || sp.id == rawId)
        .firstOrNull;
    if (existing == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.plrSmartPlaylistNotFound)),
      );
      return;
    }
    await showSmartPlaylistDialog(context, ref, existing: existing);
    _invalidatePlaylistCachesWithContainer(container, playlistId: playlist.id);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.plrFailedLoadSmartPlaylist('$e')),
        ),
      );
    }
  }
}

/// Confirms and deletes a regular playlist or smart playlist (`smart:*`).
Future<bool> deletePlaylistOrSmart(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
) async {
  if (!playlist.id.startsWith('smart:')) {
    return confirmDeletePlaylist(context, ref, playlist);
  }
  final container = ProviderScope.containerOf(context, listen: false);
  final c = context.colors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: c.elevated,
      title: Text(ctx.l10n.plrDeleteSmartPlaylistTitle),
      content: Text(ctx.l10n.plrDeleteSmartPlaylistBody(playlist.name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(ctx.l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: c.err,
            foregroundColor: AppAccent.onAccentFor(c.err),
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(ctx.l10n.commonDelete),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  final client = container.read(subsonicClientProvider);
  if (client == null) return false;
  try {
    final rawId = playlist.id.substring('smart:'.length);
    await client.deleteSmartPlaylist(rawId);
    _invalidatePlaylistCachesWithContainer(container, playlistId: playlist.id);
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.plrDeletedPlaylist(playlist.name))),
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.plrFailedDeleteSmartPlaylist('$e')),
        ),
      );
    }
    return false;
  }
}

/// Adaptive QAM for Artists.
Future<void> showArtistContextMenu(
  BuildContext context,
  WidgetRef ref,
  Artist artist,
  Offset globalPos, {
  VoidCallback? onNavigateAway,
}) async {
  final ctrl = ref.read(playbackControllerProvider);
  final activeSrv = ref.read(activeServerProvider);
  final canEditTags =
      activeSrv?.isOnzoku == true && !artist.id.startsWith('fed:');
  final starred = isArtistStarred(ref, artist);
  final l10n = context.l10n;
  final selected = await _showAdaptiveActionMenu(
    context: context,
    globalPos: globalPos,
    title: artist.name,
    subtitle: l10n.plrArtistReleaseCount(artist.albumCount),
    coverId: artist.preferredCoverId,
    circularCover: true,
    fallbackIcon: LucideIcons.user,
    actions: [
      _AdaptiveMenuAction(
        value: 'play',
        label: l10n.plrPlayTopSongs,
        icon: LucideIcons.play,
      ),
      _AdaptiveMenuAction(
        value: 'shuffle',
        label: l10n.plrShuffleTopSongs,
        icon: LucideIcons.shuffle,
      ),
      _AdaptiveMenuAction(
        value: 'queue',
        label: l10n.plrAddTopSongsToQueue,
        icon: LucideIcons.listPlus,
      ),
      _AdaptiveMenuAction(
        value: 'radio',
        label: l10n.plrStartArtistRadio,
        icon: LucideIcons.radio,
      ),
      if (DownloadStorage.isSupported)
        _AdaptiveMenuAction(
          value: 'download',
          label: l10n.plrDownloadArtist,
          icon: LucideIcons.download,
        ),
      _AdaptiveMenuAction(
        value: 'star',
        label: starred ? l10n.plrRemoveStar : l10n.plrStar,
        icon: starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      ),
      _AdaptiveMenuAction(
        value: 'rate',
        label: artist.userRating != null && artist.userRating! > 0
            ? l10n.plrRateWithStars(artist.userRating!)
            : l10n.plrRateEllipsis,
        icon: Icons.star_outline_rounded,
      ),
      if (canEditTags)
        _AdaptiveMenuAction(
          value: 'edit_tags',
          label: '${context.l10n.actionEditTags}…',
          icon: LucideIcons.tags,
        ),
      _AdaptiveMenuAction(
        value: 'open',
        label: context.l10n.actionGoToArtist,
        icon: LucideIcons.arrowUpRight,
      ),
    ],
  );
  if (selected == null) return;
  if (selected == 'star') {
    if (context.mounted) {
      await toggleArtistStar(context, ref, artist, currentStarred: starred);
    }
    return;
  }
  if (selected == 'rate') {
    if (context.mounted) {
      await showRatingDialog(
        context,
        ref,
        itemId: artist.id,
        title: artist.name,
        initialRating: artist.userRating ?? 0,
        artistId: artist.id,
      );
    }
    return;
  }
  if (selected == 'edit_tags') {
    if (context.mounted) {
      await showArtistTagEditorDialog(
        context,
        ref,
        artistId: artist.id,
        initialName: artist.name,
      );
    }
    return;
  }
  if (selected == 'open') {
    if (context.mounted) {
      onNavigateAway?.call();
      unawaited(context.push('/artist/${Uri.encodeComponent(artist.id)}'));
    }
    return;
  }
  if (!context.mounted) return;
  final bundle = await ref.read(artistDetailProvider(artist.id).future);
  if (!context.mounted) return;
  if (selected == 'download') {
    final dm = ref.read(downloadManagerProvider);
    final client = ref.read(subsonicClientProvider);
    var totalTracks = 0;
    final seenIds = <String>{};
    if (client != null && bundle.artist.albums.isNotEmpty) {
      for (final album in bundle.artist.albums) {
        try {
          final full = await client.getAlbum(album.id);
          if (full.songs.isNotEmpty) {
            await dm.enqueueAlbum(full, full.songs);
            for (final t in full.songs) {
              if (seenIds.add(t.id)) totalTracks++;
            }
          }
        } catch (_) {}
      }
    }
    final remainingTop = [
      for (final t in bundle.topSongs)
        if (seenIds.add(t.id)) t,
    ];
    if (remainingTop.isNotEmpty) {
      await dm.enqueueTracks(remainingTop);
      totalTracks += remainingTop.length;
    }
    if (totalTracks == 0) {
      if (!context.mounted) return;
      final fallback = await resolveArtistAllTracks(ref, bundle);
      if (fallback.isNotEmpty) {
        await dm.enqueueTracks(fallback);
        totalTracks = fallback.length;
      }
    }
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            totalTracks > 0
                ? context.l10n.plrArtistDownloadQueued(totalTracks, artist.name)
                : context.l10n.plrArtistNoDownloadableTracks(artist.name),
          ),
        ),
      );
    }
    return;
  }
  final tracks = await resolveArtistAllTracks(ref, bundle);
  if (!context.mounted || tracks.isEmpty) return;
  switch (selected) {
    case 'play':
      await ctrl.playTracks(tracks, startIndex: 0);
    case 'shuffle':
      await ctrl.playTracks(tracks, shuffle: true, pickRandomStart: true);
    case 'queue':
      await ctrl.addToQueue(tracks);
    case 'radio':
      await ctrl.startRadio(tracks.first, fallbackPool: tracks);
  }
}

/// Adaptive QAM for Queue entries inside the player.
Future<void> showQueueItemContextMenu(
  BuildContext context,
  WidgetRef ref,
  Track track,
  int index,
  int currentIndex,
  Offset globalPos, {
  VoidCallback? onBeforeNavigate,
}) async {
  final activeSrv = ref.read(activeServerProvider);
  final publicShare = ref.read(publicShareSessionProvider);
  final hasAccount =
      activeSrv != null && !usesPublicShareFor(activeSrv, publicShare, track.id);
  final canMoveUp = index > 0 && index > currentIndex + 1;
  final starred = hasAccount && isTrackStarred(ref, track);
  final pbSnapshot = ref.read(playbackProvider);
  final ctrl = ref.read(playbackControllerProvider);
  final surfaceNotifier = ref.read(playerSurfaceProvider.notifier);
  final canBookmark =
      hasAccount &&
      !track.id.startsWith('radio:') &&
      pbSnapshot.currentTrack?.id == track.id;
  final selected = await _showAdaptiveActionMenu(
    context: context,
    globalPos: globalPos,
    title: track.title,
    subtitle: track.formattedArtist,
    coverId: trackCoverId(track),
    fallbackIcon: LucideIcons.music,
    actions: [
      _AdaptiveMenuAction(
        value: 'jump',
        label: context.l10n.plrPlayNow,
        icon: LucideIcons.play,
      ),
      _AdaptiveMenuAction(
        value: 'next',
        label: context.l10n.actionPlayNext,
        icon: LucideIcons.listStart,
      ),
      if (canMoveUp)
        _AdaptiveMenuAction(
          value: 'move_next',
          label: context.l10n.plrMoveToNext,
          icon: LucideIcons.arrowUp,
        ),
      if (hasAccount) ...[
        _AdaptiveMenuAction(
          value: 'star',
          label: starred ? context.l10n.plrRemoveStar : context.l10n.plrStar,
          icon: starred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        ),
        _AdaptiveMenuAction(
          value: 'rate',
          label: track.userRating != null && track.userRating! > 0
              ? context.l10n.plrRateWithStars(track.userRating!)
              : context.l10n.plrRateEllipsis,
          icon: Icons.star_outline_rounded,
        ),
        _AdaptiveMenuAction(
          value: 'playlist',
          label: '${context.l10n.actionAddToPlaylist}…',
          icon: LucideIcons.listMusic,
        ),
        if (canBookmark)
          _AdaptiveMenuAction(
            value: 'bookmark',
            label: context.l10n.plrSaveBookmarkEllipsis,
            icon: LucideIcons.bookmarkPlus,
          ),
        _AdaptiveMenuAction(
          value: 'radio',
          label: context.l10n.actionStartRadio,
          icon: LucideIcons.radio,
        ),
        if (activeSrv.isOnzoku && !track.id.startsWith('fed:'))
          _AdaptiveMenuAction(
            value: 'sonic_path',
            label: context.l10n.plrBuildAcousticBridgeEllipsis,
            icon: LucideIcons.waypoints,
          ),
        _AdaptiveMenuAction(
          value: 'share',
          label: '${context.l10n.commonShare}…',
          icon: LucideIcons.share2,
        ),
      ],
      _AdaptiveMenuAction(
        value: 'info',
        label: context.l10n.trackInfoTitle,
        icon: LucideIcons.info,
      ),
      if (hasAccount && track.albumId.isNotEmpty)
        _AdaptiveMenuAction(
          value: 'album',
          label: context.l10n.actionGoToAlbum,
          icon: LucideIcons.disc3,
        ),
      if (hasAccount && track.navigableArtists.any((a) => a.id.isNotEmpty))
        _AdaptiveMenuAction(
          value: 'artist',
          label: context.l10n.actionGoToArtist,
          icon: LucideIcons.user,
        ),
      _AdaptiveMenuAction(
        value: 'remove',
        label: context.l10n.plrRemoveFromQueue,
        icon: LucideIcons.trash2,
        destructive: true,
      ),
    ],
  );
  if (selected == null) return;
  switch (selected) {
    case 'jump':
      await ctrl.jumpToQueueIndex(index);
    case 'next':
      await ctrl.playNext([track]);
    case 'move_next':
      await ctrl.reorderQueue(index, currentIndex + 1);
    case 'star':
      if (context.mounted) {
        await toggleTrackStar(context, ref, track, currentStarred: starred);
      }
    case 'rate':
      if (context.mounted) {
        await showRatingDialog(
          context,
          ref,
          itemId: track.id,
          title: track.title,
          subtitle: track.formattedArtist,
          initialRating: track.userRating ?? 0,
          isTrack: true,
          albumId: track.albumId.isNotEmpty ? track.albumId : null,
          artistId: track.artistId.isNotEmpty ? track.artistId : null,
        );
      }
    case 'info':
      if (context.mounted) {
        await showTrackInfoSheet(
          context,
          ref,
          track,
          onNavigateAway: () {
            onBeforeNavigate?.call();
            surfaceNotifier.collapseToMini();
          },
        );
      }
    case 'bookmark':
      if (context.mounted) {
        final saved = await showSaveBookmarkDialog(
          context,
          ref,
          track: track,
          position: ref.read(playbackProvider).position,
        );
        if (saved) ref.invalidate(playerBookmarksProvider);
      }
    case 'radio':
      await ctrl.startRadio(track);
    case 'sonic_path':
      if (context.mounted) {
        await showSonicPathDialog(context, ref, startTrack: track);
      }
    case 'playlist':
      if (context.mounted) {
        await showAddToPlaylistDialog(
          context,
          ref,
          songIds: [track.id],
          itemLabel: track.title,
        );
      }
    case 'share':
      if (context.mounted) {
        await showCreateShareDialog(
          context,
          ref,
          itemIds: [track.id],
          itemLabel: track.title,
          kind: ShareKind.track,
        );
      }
    case 'remove':
      await ctrl.removeQueueItem(index);
    case 'album':
      if (context.mounted && track.albumId.isNotEmpty) {
        final router = GoRouter.of(context);
        onBeforeNavigate?.call();
        surfaceNotifier.collapseToMini();
        unawaited(router.push('/album/${Uri.encodeComponent(track.albumId)}'));
      }
    case 'artist':
      if (context.mounted && track.navigableArtists.any((a) => a.id.isNotEmpty)) {
        await navigateToArtistOrPick(
          context,
          track.navigableArtists,
          onBeforeNavigate: () {
            onBeforeNavigate?.call();
            surfaceNotifier.collapseToMini();
          },
        );
      }
  }
}

bool isTextInputFocused() {
  final focus = FocusManager.instance.primaryFocus;
  final ctx = focus?.context;
  if (ctx == null) return false;
  return ctx.widget is EditableText ||
      ctx.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// Player surface mode matching the 3-state model (mini / expanded / fullscreen).
enum PlayerSurfaceMode { mini, expanded, fullscreen }

class PlayerSurfaceNotifier extends Notifier<PlayerSurfaceMode> {
  @override
  PlayerSurfaceMode build() => PlayerSurfaceMode.mini;

  void openExpanded() {
    state = PlayerSurfaceMode.expanded;
    unawaited(WindowFullscreen.setFullscreen(false));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

  void openFullscreen() {
    state = PlayerSurfaceMode.fullscreen;
    unawaited(WindowFullscreen.setFullscreen(true));
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
  }

  void collapseToMini() {
    state = PlayerSurfaceMode.mini;
    unawaited(WindowFullscreen.setFullscreen(false));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

  void toggleFullscreen() {
    if (state == PlayerSurfaceMode.fullscreen) {
      openExpanded();
    } else {
      openFullscreen();
    }
  }

  /// Desktop `F` key cycles mini -> expanded -> fullscreen -> mini.
  void cycleDesktopMode({required bool hasTrack}) {
    switch (state) {
      case PlayerSurfaceMode.mini:
        if (hasTrack) openExpanded();
      case PlayerSurfaceMode.expanded:
        openFullscreen();
      case PlayerSurfaceMode.fullscreen:
        collapseToMini();
    }
  }
}

final playerSurfaceProvider =
    NotifierProvider<PlayerSurfaceNotifier, PlayerSurfaceMode>(
      PlayerSurfaceNotifier.new,
    );
