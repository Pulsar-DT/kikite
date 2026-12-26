import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../../app/providers.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/audio/playback_controller.dart';
import '../../../core/audio/playback_quality.dart';
import '../../../core/audio/queue_engine.dart';
import '../../../core/theme/haptics.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/widgets.dart';
import '../../player/cast_sheet.dart';
import '../../player/equalizer_sheet.dart';
import '../../player/expanded_player_screen.dart';
import '../../player/lyrics_view.dart';
import '../../player/player_widgets.dart';
import '../../playlists/playlist_dialogs.dart';
import '../../sessions/sessions_sheet.dart';
import '../../shares/shares_sheet.dart';
import '../workspace_layout.dart';

/// Resolved per-tile color overrides derived from [WorkspaceTile] hex fields
/// (`fgColorHex`, `accentColorHex`, `iconColorHex`, `borderColorHex`) layered
/// over the workspace's resolved [AppColors].
@immutable
class WorkspaceTileColors {
  const WorkspaceTileColors({
    required this.fg,
    required this.dim,
    required this.faint,
    required this.accent,
    required this.onAccent,
    required this.iconColor,
    required this.iconDim,
    required this.borderColor,
    required this.hasThemeOverride,
    this.hasExplicitIconColor = false,
  });

  final Color fg;
  final Color dim;
  final Color faint;
  final Color accent;
  final Color onAccent;
  final Color iconColor;
  final Color iconDim;
  final Color borderColor;
  final bool hasThemeOverride;
  final bool hasExplicitIconColor;

  factory WorkspaceTileColors.resolve({
    required AppColors base,
    required WorkspaceTile tile,
    required Color defaultBorderColor,
  }) {
    final fgOverride = parseWorkspaceHexColor(tile.fgColorHex);
    final accentOverride = parseWorkspaceHexColor(tile.accentColorHex);
    final iconOverride = parseWorkspaceHexColor(tile.iconColorHex);
    final borderOverride = parseWorkspaceHexColor(tile.borderColorHex);

    final fg = fgOverride ?? base.text;
    final dim = fgOverride != null ? fgOverride.withValues(alpha: 0.72) : base.dim;
    final faint =
        fgOverride != null ? fgOverride.withValues(alpha: 0.48) : base.faint;
    final accent = accentOverride ?? base.accent;
    final onAccent =
        accentOverride != null ? AppAccent.onAccentFor(accentOverride) : base.onAccent;
    final iconColor = iconOverride ?? fgOverride ?? base.text;
    final iconDim = iconOverride != null
        ? iconOverride.withValues(alpha: 0.68)
        : (fgOverride != null ? fgOverride.withValues(alpha: 0.68) : base.dim);
    final borderColor = borderOverride ?? defaultBorderColor;

    return WorkspaceTileColors(
      fg: fg,
      dim: dim,
      faint: faint,
      accent: accent,
      onAccent: onAccent,
      iconColor: iconColor,
      iconDim: iconDim,
      borderColor: borderColor,
      hasThemeOverride:
          fgOverride != null || accentOverride != null || borderOverride != null,
      hasExplicitIconColor: iconOverride != null,
    );
  }

  /// Applies foreground, accent, and border overrides onto [base] so every
  /// descendant widget reading `context.colors` automatically inherits them.
  AppColors applyToAppColors(AppColors base) {
    if (!hasThemeOverride) return base;
    return base.copyWith(
      text: fg,
      dim: dim,
      faint: faint,
      accent: accent,
      accentDim: accent.withValues(alpha: 0.15),
      accentLine: accent.withValues(alpha: 0.40),
      onAccent: onAccent,
      line: borderColor,
    );
  }
}

/// Resolves the active playback codec, bitrate (kbps), and transcoding state
/// for [track] + [pb]. When transcoding is active, prefers the transcoded
/// format and live measured bitrate (falling back to the transcoding profile's
/// target bitrate) instead of the original source file's codec/bitrate.
({String codec, int bitrate, bool isTranscoding}) resolveEffectiveAudioSpecs(
  Track? track,
  PlaybackState pb, {
  String fallbackCodec = '',
}) {
  final eq = pb.effectiveQuality;
  final reqFmt = eq?.requestFormat?.trim().toLowerCase() ?? '';
  final isTranscoding =
      eq != null &&
      eq.source == PlaybackSource.stream &&
      reqFmt.isNotEmpty &&
      reqFmt != 'raw';

  final sourceCodec = track?.suffix.trim().toUpperCase() ?? '';
  final eqFmtRaw = eq?.effectiveFormat.trim() ?? '';
  final eqFmt = eqFmtRaw.toLowerCase() == 'raw' ? '' : eqFmtRaw.toUpperCase();

  final String codec;
  if (isTranscoding) {
    codec = eqFmt.isNotEmpty ? eqFmt : reqFmt.toUpperCase();
  } else if (sourceCodec.isNotEmpty) {
    codec = sourceCodec;
  } else if (eqFmt.isNotEmpty) {
    codec = eqFmt;
  } else {
    codec = fallbackCodec;
  }

  final measured =
      pb.measuredAudioBitrate != null && pb.measuredAudioBitrate! > 0
      ? pb.measuredAudioBitrate!.round()
      : 0;
  final int bitrate;
  if (isTranscoding) {
    bitrate = measured > 0
        ? measured
        : (eq.effectiveBitrate > 0
              ? eq.effectiveBitrate
              : (eq.requestMaxBitRate ?? 0));
  } else {
    bitrate = measured > 0
        ? measured
        : (track != null && track.bitRate > 0
              ? track.bitRate
              : (eq?.effectiveBitrate ?? 0));
  }

  return (codec: codec, bitrate: bitrate, isTranscoding: isTranscoding);
}

/// Formats a compact single-line metadata summary like
/// `2004 · FLAC · 1055 kbps · 31.8 MB` (or `2004 · OPUS · 192 kbps` when
/// transcoding) for `trackInfo` and `audioSpecs`.
String formatInlineAudioSpecs(Track? track, PlaybackState pb) {
  final eff = resolveEffectiveAudioSpecs(track, pb);
  final parts = <String>[];
  if (track != null && track.year > 0) {
    parts.add('${track.year}');
  }
  if (eff.codec.isNotEmpty) {
    parts.add(eff.codec);
  }
  if (eff.bitrate > 0) {
    parts.add('${eff.bitrate} kbps');
  }
  if (!eff.isTranscoding && track != null && track.size > 0) {
    parts.add('${(track.size / (1024 * 1024)).toStringAsFixed(1)} MB');
  }
  if (parts.isEmpty) {
    return pb.qualityChipLabel;
  }
  return parts.join(' · ');
}

/// Formats a compact Hi-Res / codec badge string like `FLAC · 1055 kbps`
/// (or `OPUS · 192 kbps` when transcoding).
String formatBadgeAudioSpecs(Track? track, PlaybackState pb) {
  final eff = resolveEffectiveAudioSpecs(track, pb, fallbackCodec: 'AUDIO');
  if (eff.bitrate > 0) {
    return '${eff.codec} · ${eff.bitrate} kbps';
  }
  return eff.codec;
}

/// Formats `m:ss` (or `-m:ss` when [negative] is true).
String formatWorkspaceDuration(Duration d, {bool negative = false}) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final m = total ~/ 60;
  final s = (total % 60).toString().padLeft(2, '0');
  return negative ? '-$m:$s' : '$m:$s';
}

/// Optimistically toggles star/favorite state for [track] via Subsonic API +
/// [PlaybackController.updateTrackStarred].
Future<void> toggleWorkspaceTrackFavorite(
  BuildContext context,
  WidgetRef ref,
  Track track,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final client = ref.read(subsonicClientProvider);
  final ctrl = ref.read(playbackControllerProvider);
  final srv = ref.read(activeServerProvider);
  final cache = ref.read(serverCacheProvider);
  AppHaptics.medium();
  final current = track.starred.isNotEmpty;
  final next = !current;
  ctrl.updateTrackStarred(track.id, next);
  if (client == null) return;
  try {
    if (next) {
      await client.star(id: track.id);
    } else {
      await client.unstar(id: track.id);
    }
    if (srv != null) {
      cache.invalidate(srv.id, 'starred');
      cache.invalidate(srv.id, 'libraryOverview');
    }
    container.invalidate(starredProvider);
    container.invalidate(libraryOverviewProvider);
  } catch (e) {
    ctrl.updateTrackStarred(track.id, current);
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(context.l10n.wsCouldNotUpdateFavorite(e.toString())),
        ),
      );
    }
  }
}

/// Resolves the live default icon for a [WorkspaceActionId] string.
IconData workspaceActionDefaultIcon(
  String actionId,
  PlaybackState pb, {
  bool isStarred = false,
}) {
  return switch (actionId) {
    'dismiss' => LucideIcons.chevronDown,
    'playPause' => pb.playing ? LucideIcons.pause : LucideIcons.play,
    'previous' => LucideIcons.skipBack,
    'next' => LucideIcons.skipForward,
    'shuffle' => LucideIcons.shuffle,
    'repeat' =>
      pb.queue.repeatMode == RepeatMode.one
          ? LucideIcons.repeat1
          : LucideIcons.repeat,
    'skipBack15' => LucideIcons.rotateCcw,
    'skipForward15' => LucideIcons.rotateCw,
    'favorite' => isStarred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
    'more' => LucideIcons.ellipsisVertical,
    'queue' => LucideIcons.listMusic,
    'lyrics' => LucideIcons.micVocal,
    'devices' => LucideIcons.monitorSpeaker,
    'cast' => LucideIcons.cast,
    'speed' => LucideIcons.gauge,
    'sleepTimer' => LucideIcons.timer,
    'quality' => LucideIcons.sparkles,
    'equalizer' => LucideIcons.slidersVertical,
    'addToPlaylist' => LucideIcons.listPlus,
    'startRadio' => LucideIcons.radio,
    'goToAlbum' => LucideIcons.disc3,
    'goToArtist' => LucideIcons.user,
    'share' => LucideIcons.share2,
    'mute' =>
      pb.volume <= 0.01
          ? LucideIcons.volumeX
          : pb.volume < 0.5
          ? LucideIcons.volume1
          : LucideIcons.volume2,
    'layoutSwitch' => LucideIcons.layers,
    'layoutBack' => LucideIcons.undo2,
    'editLayout' => LucideIcons.pencil,
    _ => LucideIcons.circleDot,
  };
}

/// Short human-readable label for a [WorkspaceActionId] string.
String workspaceActionShortLabel(
  String actionId,
  PlaybackState pb, {
  AppLocalizations? l10n,
}) {
  if (l10n != null) {
    return switch (actionId) {
      'dismiss' => l10n.commonClose,
      'playPause' => pb.playing ? l10n.commonPause : l10n.commonPlay,
      'previous' => l10n.wsActionShortPrev,
      'next' => l10n.commonNext,
      'shuffle' => l10n.commonShuffle,
      'repeat' => pb.queue.repeatMode == RepeatMode.one
          ? l10n.wsActionShortRepeat1
          : l10n.wsActionRepeat,
      'skipBack15' => l10n.wsActionShortSkipBack15,
      'skipForward15' => l10n.wsActionShortSkipForward15,
      'favorite' => l10n.wsActionShortLike,
      'more' => l10n.wsActionShortMore,
      'queue' => l10n.wsActionShortUpNext,
      'lyrics' => l10n.playerLyrics,
      'devices' => l10n.wsActionShortDevices,
      'cast' => l10n.playerCast,
      'speed' =>
        '${pb.playbackSpeed.toStringAsFixed(pb.playbackSpeed == pb.playbackSpeed.roundToDouble() ? 1 : 2)}×',
      'sleepTimer' => l10n.wsActionShortSleep,
      'quality' => l10n.wsActionShortQuality,
      'equalizer' => l10n.wsActionShortEq,
      'addToPlaylist' => l10n.wsActionShortPlaylist,
      'startRadio' => l10n.actionStartRadio,
      'goToAlbum' => l10n.librarySortAlbum,
      'goToArtist' => l10n.librarySortArtist,
      'share' => l10n.commonShare,
      'mute' => pb.volume <= 0.01 ? l10n.playerUnmute : l10n.playerMute,
      'layoutSwitch' => l10n.wsActionShortLayout,
      'layoutBack' => l10n.commonBack,
      'editLayout' => l10n.commonEdit,
      _ => WorkspaceActionId.fromId(actionId)?.localizedLabel(l10n) ?? actionId,
    };
  }
  return switch (actionId) {
    'dismiss' => 'Close',
    'playPause' => pb.playing ? 'Pause' : 'Play',
    'previous' => 'Prev',
    'next' => 'Next',
    'shuffle' => 'Shuffle',
    'repeat' => pb.queue.repeatMode == RepeatMode.one ? 'Repeat 1' : 'Repeat',
    'skipBack15' => '-15s',
    'skipForward15' => '+15s',
    'favorite' => 'Like',
    'more' => 'More',
    'queue' => 'Up Next',
    'lyrics' => 'Lyrics',
    'devices' => 'Devices',
    'cast' => 'Cast',
    'speed' => '${pb.playbackSpeed.toStringAsFixed(pb.playbackSpeed == pb.playbackSpeed.roundToDouble() ? 1 : 2)}×',
    'sleepTimer' => 'Sleep',
    'quality' => 'Quality',
    'equalizer' => 'EQ',
    'addToPlaylist' => 'Playlist',
    'startRadio' => 'Start Radio',
    'goToAlbum' => 'Album',
    'goToArtist' => 'Artist',
    'share' => 'Share',
    'mute' => pb.volume <= 0.01 ? 'Unmute' : 'Mute',
    'layoutSwitch' => 'Layout',
    'layoutBack' => 'Back',
    'editLayout' => 'Edit',
    _ => WorkspaceActionId.fromId(actionId)?.label ?? actionId,
  };
}

/// Whether [actionId] currently reflects an active / engaged state.
bool workspaceActionIsActive(
  String actionId,
  PlaybackState pb, {
  bool isStarred = false,
  bool eqEnabled = false,
}) {
  return switch (actionId) {
    'shuffle' => pb.queue.shuffled,
    'repeat' => pb.queue.repeatMode != RepeatMode.off,
    'favorite' => isStarred,
    'speed' => (pb.playbackSpeed - 1.0).abs() > 0.01,
    'equalizer' => eqEnabled,
    'mute' => pb.volume <= 0.01,
    _ => false,
  };
}

/// Dispatches any canonical [WorkspaceActionId] string to live Kikite playback,
/// sheet, or navigation behavior.
Future<void> executeWorkspaceAction({
  required BuildContext context,
  required WidgetRef ref,
  required String actionId,
  void Function(String targetLayoutId, {int backSteps})? onSwitchLayout,
  String targetLayoutId = 'lyrics_focus',
  int backSteps = 1,
  Offset? globalTapPosition,
}) async {
  final pb = ref.read(playbackProvider);
  final ctrl = ref.read(playbackControllerProvider);
  final track = pb.currentTrack;

  switch (actionId) {
    case 'dismiss':
      AppHaptics.selection();
      ref.read(playerSurfaceProvider.notifier).collapseToMini();
    case 'playPause':
      AppHaptics.light();
      await ctrl.togglePlayPause();
    case 'previous':
      AppHaptics.light();
      await ctrl.previous();
    case 'next':
      AppHaptics.light();
      await ctrl.next();
    case 'shuffle':
      AppHaptics.selection();
      await ctrl.toggleShuffle();
    case 'repeat':
      AppHaptics.selection();
      await ctrl.cycleRepeatMode();
    case 'skipBack15':
      AppHaptics.light();
      final nextMs = math.max(0, pb.position.inMilliseconds - 15000);
      await ctrl.seek(Duration(milliseconds: nextMs));
    case 'skipForward15':
      AppHaptics.light();
      final maxMs = pb.duration.inMilliseconds > 0
          ? pb.duration.inMilliseconds
          : pb.position.inMilliseconds + 15000;
      final nextMs = (pb.position.inMilliseconds + 15000).clamp(0, maxMs);
      await ctrl.seek(Duration(milliseconds: nextMs));
    case 'favorite':
      if (track != null) {
        await toggleWorkspaceTrackFavorite(context, ref, track);
      }
    case 'more':
      if (track != null) {
        final size = MediaQuery.sizeOf(context);
        final pos = globalTapPosition ?? Offset(size.width * 0.5, size.height * 0.5);
        await showTrackContextMenuAt(
          context: context,
          ref: ref,
          track: track,
          globalPos: pos,
          includePlay: false,
          includeAlbumAction: true,
          onNavigateAway: () =>
              ref.read(playerSurfaceProvider.notifier).collapseToMini(),
        );
      }
    case 'queue':
      AppHaptics.selection();
      final saved = ref.read(workspaceLayoutProvider).savedPresets;
      final hasQueueSub = saved.any((p) => p.id == kQueueSubLayoutId);
      if (onSwitchLayout != null && hasQueueSub) {
        onSwitchLayout(kQueueSubLayoutId, backSteps: 1);
      } else {
        await showWorkspaceQueueSheet(context, ref);
      }
    case 'lyrics':
      AppHaptics.selection();
      final saved = ref.read(workspaceLayoutProvider).savedPresets;
      final hasLyricsSub = saved.any((p) => p.id == kLyricsSubLayoutId);
      if (onSwitchLayout != null && hasLyricsSub) {
        onSwitchLayout(kLyricsSubLayoutId, backSteps: 1);
      } else {
        await showWorkspaceLyricsSheet(context, ref);
      }
    case 'devices':
      AppHaptics.selection();
      await showSessionsSheet(context, ref);
    case 'cast':
      AppHaptics.selection();
      await showCastSheet(context, ref);
    case 'speed':
      AppHaptics.selection();
      await showWorkspaceSpeedSheet(context, ref);
    case 'sleepTimer':
      AppHaptics.selection();
      await showSleepTimerDialog(context, ref);
    case 'quality':
      AppHaptics.selection();
      await showQualityPicker(context, ref);
    case 'equalizer':
      AppHaptics.selection();
      await showWorkspaceEqualizerSheet(context, ref);
    case 'addToPlaylist':
      if (track != null) {
        AppHaptics.selection();
        await showAddToPlaylistDialog(
          context,
          ref,
          songIds: <String>[track.id],
          itemLabel: track.title,
        );
      }
    case 'startRadio':
      if (track != null) {
        AppHaptics.selection();
        await ctrl.startRadio(track);
      }
    case 'goToAlbum':
      if (track != null && track.albumId.isNotEmpty) {
        AppHaptics.selection();
        ref.read(playerSurfaceProvider.notifier).collapseToMini();
        if (context.mounted) {
          unawaited(
            context.push('/album/${Uri.encodeComponent(track.albumId)}'),
          );
        }
      }
    case 'goToArtist':
      if (track != null &&
          track.navigableArtists.any((a) => a.id.isNotEmpty)) {
        AppHaptics.selection();
        await navigateToArtistOrPick(
          context,
          track.navigableArtists,
          onBeforeNavigate: () =>
              ref.read(playerSurfaceProvider.notifier).collapseToMini(),
        );
      }
    case 'share':
      if (track != null) {
        AppHaptics.selection();
        await showCreateShareDialog(
          context,
          ref,
          itemIds: <String>[track.id],
          itemLabel: track.title,
        );
      }
    case 'mute':
      AppHaptics.selection();
      await ctrl.setVolume(pb.volume <= 0.01 ? 0.8 : 0.0);
    case 'layoutSwitch':
      AppHaptics.selection();
      if (targetLayoutId == kLayoutSwitchBackTarget) {
        onSwitchLayout?.call(kLayoutSwitchBackTarget, backSteps: backSteps);
      } else if (onSwitchLayout != null) {
        final saved = ref.read(workspaceLayoutProvider).savedPresets;
        if (targetLayoutId == kQueueSubLayoutId &&
            !saved.any((p) => p.id == kQueueSubLayoutId)) {
          await showWorkspaceQueueSheet(context, ref);
        } else if (targetLayoutId == kLyricsSubLayoutId &&
            !saved.any((p) => p.id == kLyricsSubLayoutId)) {
          await showWorkspaceLyricsSheet(context, ref);
        } else {
          onSwitchLayout(targetLayoutId, backSteps: backSteps);
        }
      } else if (targetLayoutId == kQueueSubLayoutId) {
        await showWorkspaceQueueSheet(context, ref);
      } else if (targetLayoutId == kLyricsSubLayoutId) {
        await showWorkspaceLyricsSheet(context, ref);
      }
    case 'layoutBack':
      AppHaptics.selection();
      onSwitchLayout?.call(kLayoutSwitchBackTarget, backSteps: backSteps);
    case 'editLayout':
      AppHaptics.selection();
      ref.read(playerSurfaceProvider.notifier).collapseToMini();
      if (context.mounted) {
        unawaited(context.push('/player-layout'));
      }
  }
}

/// Modal bottom sheet for selecting playback speed (`0.5×` .. `2.0×`).
Future<void> showWorkspaceSpeedSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  const speeds = <double>[0.5, 0.75, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0];
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Consumer(
      builder: (ctx, sheetRef, _) {
        final l10n = ctx.l10n;
        final c = ctx.colors;
        final pb = sheetRef.watch(playbackProvider);
        final ctrl = sheetRef.read(playbackControllerProvider);
        final locked = pb.isPlaybackSpeedLockedBySession;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.gauge, size: 18, color: c.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.wsActionSpeed,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: c.text,
                        ),
                      ),
                    ),
                    Text(
                      '${pb.playbackSpeed.toStringAsFixed(2)}×',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.accent,
                      ),
                    ),
                  ],
                ),
                if (locked) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.wsSpeedLockedBySession,
                    style: TextStyle(fontSize: 12, color: c.dim),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in speeds)
                      ChoiceChip(
                        label: Text('$s×'),
                        selected: (pb.playbackSpeed - s).abs() < 0.02,
                        onSelected: locked
                            ? null
                            : (_) {
                                AppHaptics.selection();
                                unawaited(ctrl.setPlaybackSpeed(s));
                              },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Resolves an opaque, high-contrast [ThemeData] for modal bottom sheets opened
/// from transparent/ambient modular workspace contexts so they never inherit a
/// translucent `AppColors.elevated` or `AppColors.card` surface.
ThemeData _resolveWorkspaceModalTheme(BuildContext context) {
  final rootContext =
      Navigator.maybeOf(context, rootNavigator: true)?.context ?? context;
  final baseTheme = Theme.of(rootContext);
  final baseColors = baseTheme.extension<AppColors>() ?? context.colors;
  final fallbackSurface = baseColors.isLight
      ? const Color(0xFFF6F6FA)
      : const Color(0xFF17181E);
  final fallbackCard = baseColors.isLight
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF1F2028);

  Color opaqueColor(Color color, Color fallback) {
    if (color.a >= 0.99) return color;
    if (color.a <= 0.01) return fallback;
    return Color.alphaBlend(color, fallback).withValues(alpha: 1.0);
  }

  final opaqueElevated = opaqueColor(baseColors.elevated, fallbackSurface);
  final opaqueCard = opaqueColor(baseColors.card, fallbackCard);
  final opaqueBg = opaqueColor(baseColors.bg, fallbackSurface);
  final opaqueLine = baseColors.line.a < 0.12
      ? (baseColors.isLight ? Colors.black : Colors.white).withValues(
          alpha: 0.14,
        )
      : baseColors.line;

  final modalColors = baseColors.copyWith(
    bg: opaqueBg,
    elevated: opaqueElevated,
    card: opaqueCard,
    line: opaqueLine,
  );
  return baseTheme.copyWith(extensions: [modalColors]);
}

/// Modal bottom sheet displaying the live queue.
Future<void> showWorkspaceQueueSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final modalTheme = _resolveWorkspaceModalTheme(context);
  final modalColors = modalTheme.extension<AppColors>()!;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: modalColors.elevated,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTokens.radiusXl),
      ),
    ),
    builder: (ctx) => Theme(
      data: modalTheme,
      child: FractionallySizedBox(
        heightFactor: 0.72,
        child: QueuePanel(
          onClose: () => Navigator.of(ctx).pop(),
        ),
      ),
    ),
  );
}

/// Modal bottom sheet displaying synced lyrics.
Future<void> showWorkspaceLyricsSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => const FractionallySizedBox(
      heightFactor: 0.78,
      child: LyricsView(),
    ),
  );
}

/// Modal bottom sheet for 10-band equalizer, preamp, custom presets, and DSP.
Future<void> showWorkspaceEqualizerSheet(
  BuildContext context,
  WidgetRef ref,
) => showEqualizerSheet(context, ref);
