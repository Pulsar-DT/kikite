import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';

/// Subtle square `[E]` explicit content indicator badge.
class ExplicitBadge extends StatelessWidget {
  const ExplicitBadge({
    super.key,
    this.compact = false,
    this.onDarkOverlay = false,
    this.color,
  });

  final bool compact;
  final bool onDarkOverlay;
  final Color? color;

  static double boxSizeFor({bool compact = false}) => compact ? 14.0 : 16.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final base = onDarkOverlay ? Colors.white : (color ?? c.text);
    final labelColor = onDarkOverlay
        ? Colors.white.withValues(alpha: 0.92)
        : (color != null ? color!.withValues(alpha: 0.85) : c.dim);
    final size = boxSizeFor(compact: compact);
    return Semantics(
      label: context.l10n.explicitBadgeLabel,
      child: Tooltip(
        message: context.l10n.explicitBadgeLabel,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: base.withValues(alpha: onDarkOverlay ? 0.22 : 0.14),
            borderRadius: BorderRadius.circular(compact ? 3 : 3.5),
            border: Border.all(
              color: base.withValues(alpha: onDarkOverlay ? 0.40 : 0.24),
              width: 0.75,
            ),
          ),
          child: Text(
            'E',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: labelColor,
              fontSize: compact ? 8.5 : 10,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive 0-5 star rating bar. Tapping the currently active star resets to 0.
class StarRatingBar extends StatelessWidget {
  const StarRatingBar({
    super.key,
    required this.rating,
    this.onChanged,
    this.size = 18,
    this.spacing = 2,
    this.showClearButton = false,
    this.activeColor,
    this.inactiveColor,
  });

  /// Current rating from 0 (unrated) to 5.
  final int rating;

  /// Called with the newly chosen rating (0..5). If null, widget is read-only.
  final ValueChanged<int>? onChanged;
  final double size;
  final double spacing;
  final bool showClearButton;
  final Color? activeColor;
  final Color? inactiveColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final filled = activeColor ?? c.accent;
    final empty = inactiveColor ?? c.dim.withValues(alpha: 0.45);
    final clamped = rating.clamp(0, 5);
    final interactive = onChanged != null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++) ...[
          if (star > 1) SizedBox(width: spacing),
          _StarButton(
            star: star,
            filled: star <= clamped,
            size: size,
            filledColor: filled,
            emptyColor: empty,
            interactive: interactive,
            onTap: interactive
                ? () {
                    AppHaptics.light();
                    onChanged!(star == clamped ? 0 : star);
                  }
                : null,
          ),
        ],
        if (showClearButton && interactive && clamped > 0) ...[
          const SizedBox(width: 6),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              AppHaptics.light();
              onChanged!(0);
            },
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: Icon(LucideIcons.x, size: size * 0.72, color: c.dim),
            ),
          ),
        ],
      ],
    );
  }
}

class _StarButton extends StatelessWidget {
  const _StarButton({
    required this.star,
    required this.filled,
    required this.size,
    required this.filledColor,
    required this.emptyColor,
    required this.interactive,
    this.onTap,
  });

  final int star;
  final bool filled;
  final double size;
  final Color filledColor;
  final Color emptyColor;
  final bool interactive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      filled ? Icons.star_rounded : Icons.star_outline_rounded,
      size: size,
      color: filled ? filledColor : emptyColor,
    );
    if (!interactive) return icon;
    final l10n = context.l10n;
    return Tooltip(
      message: filled && onTap != null
          ? l10n.miscSetRatingTapAgain(star)
          : l10n.miscRateOutOfFive(star),
      child: InkWell(
        borderRadius: BorderRadius.circular(size),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: icon,
        ),
      ),
    );
  }
}

/// Invalidates rating-affected caches after a `setRating` call.
void _invalidateRatingCaches(
  WidgetRef ref, {
  String? albumId,
  String? artistId,
}) {
  final srv = ref.read(activeServerProvider);
  if (srv != null) {
    final cache = ref.read(serverCacheProvider);
    cache.invalidate(srv.id, 'homeFeed');
    cache.invalidate(srv.id, 'libraryOverview');
    if (albumId != null && albumId.isNotEmpty) {
      cache.invalidate(srv.id, 'album::$albumId');
    }
    if (artistId != null && artistId.isNotEmpty) {
      cache.invalidate(srv.id, 'artist::$artistId');
    }
  }
  if (albumId != null && albumId.isNotEmpty) {
    ref.invalidate(albumDetailProvider(albumId));
  }
  if (artistId != null && artistId.isNotEmpty) {
    ref.invalidate(artistDetailProvider(artistId));
  }
  unawaited(ref.read(libraryOverviewProvider.notifier).revalidate());
}

/// Persists a 0..5 rating for a track, album, or artist and updates local state.
Future<bool> submitItemRating(
  BuildContext context,
  WidgetRef ref, {
  required String itemId,
  required int rating,
  bool isTrack = false,
  String? albumId,
  String? artistId,
  bool showToast = true,
}) async {
  final client = ref.read(subsonicClientProvider);
  if (client == null) return false;
  final clamped = rating.clamp(0, 5);
  try {
    await client.setRating(itemId, clamped);
    if (isTrack) {
      ref.read(playbackControllerProvider).updateTrackRating(itemId, clamped);
    }
    _invalidateRatingCaches(ref, albumId: albumId, artistId: artistId);
    if (showToast && context.mounted) {
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            clamped == 0
                ? l10n.miscClearedRating
                : l10n.miscRatedOutOfFive(clamped),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
    return true;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscFailedToSetRating(e.message))),
      );
    }
    return false;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscFailedToSetRating('$e'))),
      );
    }
    return false;
  }
}

/// Opens a compact 5-star rating dialog for any track, album, or artist.
Future<int?> showRatingDialog(
  BuildContext context,
  WidgetRef ref, {
  required String itemId,
  required String title,
  String? subtitle,
  int initialRating = 0,
  bool isTrack = false,
  String? albumId,
  String? artistId,
}) async {
  final picked = await showDialog<int>(
    context: context,
    builder: (dialogCtx) => _RatingDialog(
      title: title,
      subtitle: subtitle,
      initialRating: initialRating.clamp(0, 5),
    ),
  );
  if (picked == null || !context.mounted) return null;
  final ok = await submitItemRating(
    context,
    ref,
    itemId: itemId,
    rating: picked,
    isTrack: isTrack,
    albumId: albumId,
    artistId: artistId,
  );
  return ok ? picked : null;
}

class _RatingDialog extends StatefulWidget {
  const _RatingDialog({
    required this.title,
    this.subtitle,
    required this.initialRating,
  });

  final String title;
  final String? subtitle;
  final int initialRating;

  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  late int _rating = widget.initialRating;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(
        l10n.miscRateItemTitle(widget.title),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
            Text(
              widget.subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.dim, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
          ],
          StarRatingBar(
            rating: _rating,
            size: 32,
            spacing: 4,
            onChanged: (v) => setState(() => _rating = v),
          ),
          const SizedBox(height: 8),
          Text(
            _rating == 0 ? l10n.miscUnrated : l10n.miscStarsOfFive(_rating),
            style: TextStyle(color: c.dim, fontSize: 12),
          ),
        ],
      ),
      actions: [
        if (_rating > 0)
          TextButton(
            onPressed: () => Navigator.of(context).pop(0),
            child: Text(l10n.commonClear),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_rating),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

void _invalidateStarCaches(
  WidgetRef ref, {
  String? albumId,
  String? artistId,
}) {
  final srv = ref.read(activeServerProvider);
  if (srv != null) {
    final cache = ref.read(serverCacheProvider);
    cache.invalidate(srv.id, 'starred');
    cache.invalidate(srv.id, 'homeFeed');
    cache.invalidate(srv.id, 'libraryOverview');
    if (albumId != null && albumId.isNotEmpty) {
      cache.invalidate(srv.id, 'album::$albumId');
    }
    if (artistId != null && artistId.isNotEmpty) {
      cache.invalidate(srv.id, 'artist::$artistId');
    }
  }
  unawaited(ref.read(starredProvider.notifier).revalidate());
  unawaited(ref.read(libraryOverviewProvider.notifier).revalidate());
  if (albumId != null && albumId.isNotEmpty) {
    ref.invalidate(albumDetailProvider(albumId));
  }
  if (artistId != null && artistId.isNotEmpty) {
    ref.invalidate(artistDetailProvider(artistId));
  }
}

/// Checks whether [track] is currently starred (combining track metadata and [starredProvider]).
bool isTrackStarred(WidgetRef ref, Track track) {
  if (track.isStarred) return true;
  final starred = ref.read(starredProvider).asData?.value;
  return starred?.songs.any((t) => t.id == track.id) ?? false;
}

/// Checks whether [album] is currently starred.
bool isAlbumStarred(WidgetRef ref, Album album) {
  if (album.isStarred) return true;
  final starred = ref.read(starredProvider).asData?.value;
  return starred?.albums.any((a) => a.id == album.id) ?? false;
}

/// Checks whether [artist] is currently starred.
bool isArtistStarred(WidgetRef ref, Artist artist) {
  if (artist.isStarred) return true;
  final starred = ref.read(starredProvider).asData?.value;
  return starred?.artists.any((a) => a.id == artist.id) ?? false;
}

/// Toggles star/favorite state for [track]. Returns the resulting starred state.
Future<bool?> toggleTrackStar(
  BuildContext context,
  WidgetRef ref,
  Track track, {
  bool? currentStarred,
}) async {
  final client = ref.read(subsonicClientProvider);
  if (client == null) return null;
  final wasStarred = currentStarred ?? isTrackStarred(ref, track);
  final next = !wasStarred;
  try {
    if (next) {
      await client.star(id: track.id);
    } else {
      await client.unstar(id: track.id);
    }
    ref.read(playbackControllerProvider).updateTrackStarred(track.id, next);
    _invalidateStarCaches(
      ref,
      albumId: track.albumId.isNotEmpty ? track.albumId : null,
      artistId: track.artistId.isNotEmpty ? track.artistId : null,
    );
    if (context.mounted) {
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            next
                ? l10n.miscAddedItemToFavorites(track.title)
                : l10n.miscRemovedItemFromFavorites(track.title),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
    return next;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscCouldNotUpdateFavorite('$e'))),
      );
    }
    return null;
  }
}

/// Toggles star/favorite state for [album]. Returns the resulting starred state.
Future<bool?> toggleAlbumStar(
  BuildContext context,
  WidgetRef ref,
  Album album, {
  bool? currentStarred,
}) async {
  final client = ref.read(subsonicClientProvider);
  if (client == null) return null;
  final wasStarred = currentStarred ?? isAlbumStarred(ref, album);
  final next = !wasStarred;
  try {
    if (next) {
      await client.star(albumId: album.id);
    } else {
      await client.unstar(albumId: album.id);
    }
    _invalidateStarCaches(
      ref,
      albumId: album.id,
      artistId: album.artistId.isNotEmpty ? album.artistId : null,
    );
    if (context.mounted) {
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            next
                ? l10n.miscAddedItemToFavorites(album.name)
                : l10n.miscRemovedItemFromFavorites(album.name),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
    return next;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscCouldNotUpdateFavorite('$e'))),
      );
    }
    return null;
  }
}

/// Toggles star/favorite state for [artist]. Returns the resulting starred state.
Future<bool?> toggleArtistStar(
  BuildContext context,
  WidgetRef ref,
  Artist artist, {
  bool? currentStarred,
}) async {
  final client = ref.read(subsonicClientProvider);
  if (client == null) return null;
  final wasStarred = currentStarred ?? isArtistStarred(ref, artist);
  final next = !wasStarred;
  try {
    if (next) {
      await client.star(artistId: artist.id);
    } else {
      await client.unstar(artistId: artist.id);
    }
    _invalidateStarCaches(ref, artistId: artist.id);
    if (context.mounted) {
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            next
                ? l10n.miscAddedItemToFavorites(artist.name)
                : l10n.miscRemovedItemFromFavorites(artist.name),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
    return next;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscCouldNotUpdateFavorite('$e'))),
      );
    }
    return null;
  }
}
