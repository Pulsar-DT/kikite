import 'package:flutter/foundation.dart';

import '../api/subsonic_models.dart';
import '../persistence/app_database.dart';

/// Converts a Drift [LocalTrack] row into a Kikite [Track] model.
Track localTrackToTrack(LocalTrack row) {
  final effectiveArtist = row.artist.trim().isNotEmpty
      ? row.artist.trim()
      : (row.albumArtist.trim().isNotEmpty
            ? row.albumArtist.trim()
            : 'Unknown Artist');
  final effectiveAlbum =
      row.album.trim().isNotEmpty ? row.album.trim() : 'Unknown Album';
  final cleanGenre = row.genre.trim();
  final starredIso = row.starred
      ? (row.starredAt ?? row.addedAt).toUtc().toIso8601String()
      : '';

  return Track(
    id: row.id,
    title: row.title,
    artist: effectiveArtist,
    artistId: row.artistId,
    artists: row.artistId.isNotEmpty || effectiveArtist.isNotEmpty
        ? <ArtistRef>[ArtistRef(id: row.artistId, name: effectiveArtist)]
        : const <ArtistRef>[],
    displayArtist: effectiveArtist,
    album: effectiveAlbum,
    albumId: row.albumId,
    coverArt: row.coverId,
    duration: row.durationSec,
    track: row.trackNumber,
    discNumber: row.discNumber,
    year: row.year,
    genre: cleanGenre,
    genres: cleanGenre.isNotEmpty ? <String>[cleanGenre] : const <String>[],
    bitRate: row.bitRate,
    suffix: row.suffix,
    contentType: row.contentType,
    size: row.fileSize,
    playCount: row.playCount,
    starred: starredIso,
    replayGain: ReplayGainInfo(
      trackGain: row.rgTrackGain,
      albumGain: row.rgAlbumGain,
      trackPeak: row.rgTrackPeak,
      albumPeak: row.rgAlbumPeak,
    ),
    userRating: row.userRating > 0 ? row.userRating : null,
    bitDepth: row.bitDepth,
    samplingRate: row.sampleRate,
    channelCount: row.channels,
    played: row.lastPlayedAt,
    path: row.filePath.isNotEmpty ? row.filePath : null,
  );
}

/// Immutable in-memory snapshot for fast synchronous local audio path, cover
/// art, and track metadata lookups during playback and image rendering.
@immutable
class LocalLibraryIndex {
  const LocalLibraryIndex._({
    required this.folders,
    required this.tracksById,
    required this.coverPathsById,
    required this._trackMetadataById,
    required this._albumCoverPathsById,
    required this._artistCoverPathsById,
  });

  /// Empty index snapshot with no folders or tracks.
  const LocalLibraryIndex.empty()
    : folders = const <LocalFolder>[],
      tracksById = const <String, LocalTrack>{},
      coverPathsById = const <String, String>{},
      _trackMetadataById = const <String, Track>{},
      _albumCoverPathsById = const <String, String>{},
      _artistCoverPathsById = const <String, String>{};

  /// Builds an immutable index snapshot from persisted [tracks] and [folders].
  ///
  /// Any track belonging to a folder explicitly marked disabled in [folders]
  /// is excluded from lookup maps.
  factory LocalLibraryIndex.fromRows(
    List<LocalTrack> tracks,
    List<LocalFolder> folders,
  ) {
    final disabledFolderIds = <String>{
      for (final folder in folders)
        if (!folder.enabled) folder.id,
    };

    final tracksMap = <String, LocalTrack>{};
    final trackMetaMap = <String, Track>{};
    final coverMap = <String, String>{};
    final albumCoverMap = <String, String>{};
    final artistCoverMap = <String, String>{};

    for (final track in tracks) {
      if (disabledFolderIds.contains(track.folderId)) continue;
      tracksMap[track.id] = track;
      trackMetaMap[track.id] = localTrackToTrack(track);

      final cPath = track.coverPath?.trim() ?? '';
      if (cPath.isNotEmpty) {
        if (track.coverId.isNotEmpty) {
          coverMap.putIfAbsent(track.coverId, () => cPath);
        }
        if (track.albumId.isNotEmpty) {
          albumCoverMap.putIfAbsent(track.albumId, () => cPath);
        }
        if (track.artistId.isNotEmpty) {
          artistCoverMap.putIfAbsent(track.artistId, () => cPath);
        }
      }
    }

    return LocalLibraryIndex._(
      folders: List<LocalFolder>.unmodifiable(folders),
      tracksById: Map<String, LocalTrack>.unmodifiable(tracksMap),
      coverPathsById: Map<String, String>.unmodifiable(coverMap),
      trackMetadataById: Map<String, Track>.unmodifiable(trackMetaMap),
      albumCoverPathsById: Map<String, String>.unmodifiable(albumCoverMap),
      artistCoverPathsById: Map<String, String>.unmodifiable(artistCoverMap),
    );
  }

  final List<LocalFolder> folders;
  final Map<String, LocalTrack> tracksById;
  final Map<String, String> coverPathsById;
  final Map<String, Track> _trackMetadataById;
  final Map<String, String> _albumCoverPathsById;
  final Map<String, String> _artistCoverPathsById;

  int get folderCount => folders.length;
  int get enabledFolderCount => folders.where((f) => f.enabled).length;
  int get trackCount => tracksById.length;
  bool get isEmpty => tracksById.isEmpty;
  bool get isNotEmpty => tracksById.isNotEmpty;

  /// Returns the local filesystem path or SAF `content://` URI for [trackId],
  /// or `null` if unknown.
  String? localAudioPath(String trackId) {
    final row = tracksById[trackId];
    if (row == null || row.filePath.isEmpty) return null;
    return row.filePath;
  }

  /// Returns the converted [Track] metadata for [trackId], or `null` if
  /// unknown.
  Track? localTrackMetadata(String trackId) => _trackMetadataById[trackId];

  /// Synchronously resolves a local cover art file path from a cover ID
  /// (`lc_...`), track ID (`lt_...`), album ID (`la_...` or `al-la_...`), or
  /// artist ID (`lar_...` or `ar-lar_...`).
  String? localCoverPathFor(String coverIdOrTrackId) {
    final key = coverIdOrTrackId.trim();
    if (key.isEmpty) return null;

    final direct = coverPathsById[key];
    if (direct != null && direct.isNotEmpty) return direct;

    final track = tracksById[key];
    if (track != null) {
      final trackCover = track.coverPath?.trim() ?? '';
      if (trackCover.isNotEmpty) return trackCover;
      if (track.coverId.isNotEmpty) {
        final mapped = coverPathsById[track.coverId];
        if (mapped != null && mapped.isNotEmpty) return mapped;
      }
      if (track.albumId.isNotEmpty) {
        final albCover = _albumCoverPathsById[track.albumId];
        if (albCover != null && albCover.isNotEmpty) return albCover;
      }
    }

    if (key.startsWith('al-')) {
      final albCover = _albumCoverPathsById[key.substring(3)];
      if (albCover != null && albCover.isNotEmpty) return albCover;
    }
    final directAlbum = _albumCoverPathsById[key];
    if (directAlbum != null && directAlbum.isNotEmpty) return directAlbum;

    if (key.startsWith('ar-')) {
      final artCover = _artistCoverPathsById[key.substring(3)];
      if (artCover != null && artCover.isNotEmpty) return artCover;
    }
    final directArtist = _artistCoverPathsById[key];
    if (directArtist != null && directArtist.isNotEmpty) return directArtist;

    return null;
  }
}
