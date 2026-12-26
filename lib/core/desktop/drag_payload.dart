import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/subsonic_models.dart';
import '../theme/tokens.dart';

/// Whether pointer-based desktop drag-and-drop should be enabled.
///
/// Returns `false` on mobile platforms (Android/iOS, including mobile web)
/// so touch scrolling and swipe gestures remain completely unaffected.
bool get isDesktopDragEnabled =>
    defaultTargetPlatform == TargetPlatform.linux ||
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.windows;

/// Typed drag payload for desktop drag-and-drop from tracks and albums
/// onto sidebar playlists and the docked queue panel.
@immutable
class MusicDragPayload {
  const MusicDragPayload._({
    this.tracks = const [],
    this.album,
  });

  /// Creates a drag payload for a single [track].
  factory MusicDragPayload.track(Track track) =>
      MusicDragPayload._(tracks: List<Track>.unmodifiable([track]));

  /// Creates a drag payload for one or more selected [tracks].
  factory MusicDragPayload.tracks(List<Track> tracks) =>
      MusicDragPayload._(tracks: List<Track>.unmodifiable(tracks));

  /// Creates a drag payload for an [album] (with optional pre-loaded [tracks]).
  factory MusicDragPayload.album(
    Album album, {
    List<Track> tracks = const [],
  }) => MusicDragPayload._(
    album: album,
    tracks: List<Track>.unmodifiable(tracks),
  );

  final List<Track> tracks;
  final Album? album;

  bool get isAlbum => album != null;
  bool get isSingleTrack => album == null && tracks.length == 1;
  bool get isMultiTrack => album == null && tracks.length > 1;
  bool get isEmpty => album == null && tracks.isEmpty;

  int get itemCount =>
      tracks.isNotEmpty ? tracks.length : (album?.songCount ?? 0);

  String get title {
    if (album != null) return album!.name;
    if (tracks.length == 1) return tracks.first.title;
    if (tracks.length > 1) return '${tracks.length} tracks';
    return '';
  }

  String get subtitle {
    if (album != null) return album!.formattedArtist;
    if (tracks.length == 1) return tracks.first.formattedArtist;
    if (tracks.length > 1) {
      final first = tracks.first;
      return first.formattedArtist.isNotEmpty
          ? '${first.title} · ${first.formattedArtist}'
          : first.title;
    }
    return '';
  }

  String get coverArt {
    if (album != null) {
      return album!.coverArt.isNotEmpty ? album!.coverArt : album!.id;
    }
    if (tracks.isNotEmpty) {
      final t = tracks.first;
      return t.coverArt.isNotEmpty
          ? t.coverArt
          : (t.albumId.isNotEmpty ? 'al-${t.albumId}' : '');
    }
    return '';
  }
}

/// Compact floating chip shown under the pointer while dragging music items.
class MusicDragFeedback extends StatelessWidget {
  const MusicDragFeedback({
    super.key,
    required this.payload,
    this.leading,
  });

  final MusicDragPayload payload;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final badgeCount = payload.isMultiTrack
        ? payload.tracks.length
        : (payload.isAlbum && payload.itemCount > 0 ? payload.itemCount : null);
    final iconData = payload.isAlbum
        ? LucideIcons.disc3
        : (payload.isMultiTrack ? LucideIcons.listMusic : LucideIcons.music);

    return IgnorePointer(
      child: Material(
        color: Colors.transparent,
        child: Container(
          key: const Key('music-drag-feedback'),
          constraints: const BoxConstraints(maxWidth: 260, minWidth: 140),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: c.elevated.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: c.accent.withValues(alpha: 0.72),
              width: 1.25,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.34),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leading ??
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    alignment: Alignment.center,
                    child: Icon(iconData, size: 15, color: c.accent),
                  ),
              const SizedBox(width: 9),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payload.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (payload.subtitle.isNotEmpty)
                      Text(
                        payload.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.dim,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              if (badgeCount != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: TextStyle(
                      color: c.onAccent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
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

/// Wraps [child] in a desktop-only `Draggable<MusicDragPayload>`.
///
/// When [enabled] is omitted, falls back to [isDesktopDragEnabled] so mobile
/// touch scrolling is never intercepted.
class DesktopMusicDraggable extends StatelessWidget {
  const DesktopMusicDraggable({
    super.key,
    required this.payload,
    required this.child,
    this.enabled,
    this.feedbackLeading,
    this.childWhenDraggingOpacity = 0.45,
  });

  final MusicDragPayload payload;
  final Widget child;
  final bool? enabled;
  final Widget? feedbackLeading;
  final double childWhenDraggingOpacity;

  @override
  Widget build(BuildContext context) {
    final active = (enabled ?? isDesktopDragEnabled) && !payload.isEmpty;
    if (!active) return child;
    return Draggable<MusicDragPayload>(
      data: payload,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedbackOffset: const Offset(14, 14),
      allowedButtonsFilter: (buttons) => buttons == kPrimaryButton,
      feedback: MusicDragFeedback(
        payload: payload,
        leading: feedbackLeading,
      ),
      childWhenDragging: Opacity(
        opacity: childWhenDraggingOpacity,
        child: child,
      ),
      child: child,
    );
  }
}

/// Drop target for sidebar playlist rows that rejects smart playlists and
/// exposes hover state to [builder] for visual highlighting.
class PlaylistDropTarget extends StatelessWidget {
  const PlaylistDropTarget({
    super.key,
    required this.playlist,
    required this.onDrop,
    required this.builder,
    this.enabled = true,
  });

  final Playlist playlist;
  final FutureOr<void> Function(MusicDragPayload payload) onDrop;
  final Widget Function(BuildContext context, bool isHovering) builder;
  final bool enabled;

  bool get _canAcceptPlaylist =>
      enabled && !playlist.id.startsWith('smart:');

  @override
  Widget build(BuildContext context) {
    if (!_canAcceptPlaylist) {
      return builder(context, false);
    }
    return DragTarget<MusicDragPayload>(
      onWillAcceptWithDetails: (details) => !details.data.isEmpty,
      onAcceptWithDetails: (details) => unawaited(
        Future<void>.value(onDrop(details.data)),
      ),
      builder: (context, candidateData, _) {
        final isHovering = candidateData.isNotEmpty;
        return builder(context, isHovering);
      },
    );
  }
}

/// Drop target wrapping the desktop docked queue panel.
///
/// Highlights the panel border and shows a floating drop-zone pill while a
/// [MusicDragPayload] hovers over it.
class QueueDropTarget extends StatelessWidget {
  const QueueDropTarget({
    super.key,
    required this.onDrop,
    required this.child,
    this.enabled = true,
    this.dropHintLabel = 'Drop to add to queue',
  });

  final FutureOr<void> Function(MusicDragPayload payload) onDrop;
  final Widget child;
  final bool enabled;
  final String dropHintLabel;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final c = context.colors;
    return DragTarget<MusicDragPayload>(
      onWillAcceptWithDetails: (details) => !details.data.isEmpty,
      onAcceptWithDetails: (details) => unawaited(
        Future<void>.value(onDrop(details.data)),
      ),
      builder: (context, candidateData, _) {
        final isHovering = candidateData.isNotEmpty;
        final hoveringPayload =
            isHovering ? candidateData.first : null;
        return Stack(
          fit: StackFit.expand,
          children: [
            child,
            if (isHovering)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    key: const Key('queue-drop-target-highlight'),
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.10),
                      border: Border.all(
                        color: c.accent.withValues(alpha: 0.85),
                        width: 2,
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: c.elevated.withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: c.accent.withValues(alpha: 0.75),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.28),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.listPlus,
                                size: 14,
                                color: c.accent,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  hoveringPayload != null &&
                                          hoveringPayload.isMultiTrack
                                      ? '$dropHintLabel (${hoveringPayload.tracks.length})'
                                      : dropHintLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.text,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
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
          ],
        );
      },
    );
  }
}
