import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../api/subsonic_models.dart';

/// Fetches (when [prefetchedTracks] is empty) and plays all tracks for the
/// album identified by [albumId].
///
/// Logs a warning via [appLoggerProvider] and shows a [SnackBar] (if [context]
/// is still mounted) when fetching or starting playback fails.
Future<void> playAlbumById(
  BuildContext context,
  WidgetRef ref,
  String albumId, {
  String? albumName,
  List<Track> prefetchedTracks = const [],
  bool shuffle = false,
}) async {
  final logger = ref.read(appLoggerProvider);
  final playback = ref.read(playbackControllerProvider);
  String errorMessage(Object e) => (albumName != null && albumName.isNotEmpty)
      ? context.l10n.finPlaybackCouldNotPlayNamed(albumName, '$e')
      : context.l10n.finPlaybackCouldNotPlayAlbum('$e');
  var tracks = prefetchedTracks;
  if (tracks.isEmpty) {
    final localAlbumTracks = ref
        .read(downloadManagerProvider)
        .state
        .completedTracksForContainer('album', albumId);
    if (localAlbumTracks != null && localAlbumTracks.isNotEmpty) {
      tracks = localAlbumTracks;
    }
  }
  if (tracks.isEmpty) {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    try {
      final full = await client.getAlbum(albumId);
      tracks = full.songs;
    } catch (e) {
      logger.warn(
        '[playback] Failed to load album $albumId: $e',
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage(e))),
        );
      }
      return;
    }
  }
  if (tracks.isEmpty) return;
  try {
    await playback.playTracks(tracks, startIndex: 0, shuffle: shuffle);
  } catch (e) {
    logger.warn(
      '[playback] Failed to play album $albumId: $e',
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage(e))),
      );
    }
  }
}

/// Fetches (when [prefetchedTracks] is empty) and plays all tracks for the
/// playlist identified by [playlistId].
///
/// Logs a warning via [appLoggerProvider] and shows a [SnackBar] (if [context]
/// is still mounted) when fetching or starting playback fails.
Future<void> playPlaylistById(
  BuildContext context,
  WidgetRef ref,
  String playlistId, {
  String? playlistName,
  List<Track> prefetchedTracks = const [],
  bool shuffle = false,
}) async {
  final logger = ref.read(appLoggerProvider);
  final playback = ref.read(playbackControllerProvider);
  String errorMessage(Object e) =>
      (playlistName != null && playlistName.isNotEmpty)
      ? context.l10n.finPlaybackCouldNotPlayNamed(playlistName, '$e')
      : context.l10n.finPlaybackCouldNotPlayPlaylist('$e');
  var tracks = prefetchedTracks;
  if (tracks.isEmpty) {
    final localPlaylistTracks = ref
        .read(downloadManagerProvider)
        .state
        .completedTracksForContainer('playlist', playlistId);
    if (localPlaylistTracks != null && localPlaylistTracks.isNotEmpty) {
      tracks = localPlaylistTracks;
    }
  }
  if (tracks.isEmpty) {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    try {
      final full = await client.getPlaylist(playlistId);
      tracks = full.entries;
    } catch (e) {
      logger.warn(
        '[playback] Failed to load playlist $playlistId: $e',
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage(e))),
        );
      }
      return;
    }
  }
  if (tracks.isEmpty) return;
  try {
    await playback.playTracks(tracks, startIndex: 0, shuffle: shuffle);
  } catch (e) {
    logger.warn(
      '[playback] Failed to play playlist $playlistId: $e',
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage(e))),
      );
    }
  }
}
