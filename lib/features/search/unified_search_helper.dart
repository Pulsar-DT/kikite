import 'package:flutter/foundation.dart';

import '../../core/api/subsonic_models.dart';
import '../../core/downloads/download_manager.dart';

/// Combined result returned when searching the local offline downloads library.
@immutable
class OfflineUnifiedSearchResult {
  const OfflineUnifiedSearchResult({
    this.artists = const [],
    this.albums = const [],
    this.songs = const [],
    this.playlists = const [],
    this.genres = const [],
  });

  final List<Artist> artists;
  final List<Album> albums;
  final List<Track> songs;
  final List<Playlist> playlists;
  final List<SubsonicGenre> genres;

  bool get isEmpty =>
      artists.isEmpty &&
      albums.isEmpty &&
      songs.isEmpty &&
      playlists.isEmpty &&
      genres.isEmpty;
}

/// Splits [rawQuery] into lowercased whitespace-delimited tokens.
List<String> tokenizeSearchQuery(String rawQuery) {
  final q = rawQuery.trim().toLowerCase();
  if (q.isEmpty) return const [];
  return q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
}

bool _matchesTokens(Iterable<String> fields, List<String> tokens) {
  if (tokens.isEmpty) return false;
  final haystack = fields.join(' ').toLowerCase();
  for (final token in tokens) {
    if (!haystack.contains(token)) return false;
  }
  return true;
}

int _relevanceScore(String primaryName, String normalizedQuery) {
  final lower = primaryName.trim().toLowerCase();
  if (lower == normalizedQuery) return 0;
  if (lower.startsWith(normalizedQuery)) return 1;
  if (lower.contains(normalizedQuery)) return 2;
  return 3;
}

/// Filters [playlists] by matching [rawQuery] tokens against name, comment, and owner.
List<Playlist> filterMatchingPlaylists(
  Iterable<Playlist> playlists,
  String rawQuery,
) {
  final tokens = tokenizeSearchQuery(rawQuery);
  if (tokens.isEmpty) return const [];
  final normalized = rawQuery.trim().toLowerCase();
  final matched = <Playlist>[
    for (final pl in playlists)
      if (_matchesTokens([pl.name, pl.comment, pl.owner], tokens)) pl,
  ];
  matched.sort((a, b) {
    final scoreDiff = _relevanceScore(
      a.name,
      normalized,
    ).compareTo(_relevanceScore(b.name, normalized));
    if (scoreDiff != 0) return scoreDiff;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return matched;
}

/// Filters [genres] by matching [rawQuery] tokens against genre name.
List<SubsonicGenre> filterMatchingGenres(
  Iterable<SubsonicGenre> genres,
  String rawQuery,
) {
  final tokens = tokenizeSearchQuery(rawQuery);
  if (tokens.isEmpty) return const [];
  final normalized = rawQuery.trim().toLowerCase();
  final matched = <SubsonicGenre>[
    for (final g in genres)
      if (g.value.trim().isNotEmpty && _matchesTokens([g.value], tokens)) g,
  ];
  matched.sort((a, b) {
    final scoreDiff = _relevanceScore(
      a.value,
      normalized,
    ).compareTo(_relevanceScore(b.value, normalized));
    if (scoreDiff != 0) return scoreDiff;
    final bySongs = b.songCount.compareTo(a.songCount);
    if (bySongs != 0) return bySongs;
    return a.value.toLowerCase().compareTo(b.value.toLowerCase());
  });
  return matched;
}

/// Builds a unified offline search result (artists, albums, songs, playlists,
/// and genres) from completed entries in [downloads].
OfflineUnifiedSearchResult buildOfflineSearchResults(
  DownloadsState downloads,
  String rawQuery,
) {
  final tokens = tokenizeSearchQuery(rawQuery);
  if (tokens.isEmpty) return const OfflineUnifiedSearchResult();
  final normalized = rawQuery.trim().toLowerCase();

  final completedEntries = downloads.completedTracks;
  if (completedEntries.isEmpty && downloads.containers.isEmpty) {
    return const OfflineUnifiedSearchResult();
  }

  // 1. Matching songs (completed offline tracks).
  final matchedTrackEntries = filterOfflineTracks(
    completedEntries,
    query: rawQuery,
    statusFilter: DownloadTaskStatus.completed,
  );
  final songs = <Track>[for (final e in matchedTrackEntries) e.track];

  // 2. Matching albums (from downloaded album containers + standalone downloaded tracks).
  final albumsByKey = <String, Album>{};
  final matchedAlbumContainers = filterOfflineContainers(
    downloads.albums,
    downloads.tracks,
    query: rawQuery,
  );
  for (final container in matchedAlbumContainers) {
    final containerTracks = <Track>[
      for (final tid in container.trackIds)
        if (downloads.tracks[tid]?.isCompleted == true)
          downloads.tracks[tid]!.track,
    ];
    if (containerTracks.isEmpty) continue;
    final first = containerTracks.first;
    final totalDuration = containerTracks.fold<int>(
      0,
      (sum, t) => sum + t.duration,
    );
    final albumId = container.id.isNotEmpty ? container.id : first.albumId;
    final key = albumId.isNotEmpty
        ? 'id:$albumId'
        : 'name:${container.title.toLowerCase()}';
    albumsByKey[key] = Album(
      id: albumId,
      name: container.title.isNotEmpty
          ? container.title
          : (first.album.isNotEmpty ? first.album : albumId),
      artist: container.subtitle.isNotEmpty ? container.subtitle : first.artist,
      artistId: first.artistId,
      artists: first.artists,
      displayArtist: first.displayArtist,
      coverArt: container.coverId.isNotEmpty
          ? container.coverId
          : first.coverArt,
      songCount: containerTracks.length,
      duration: totalDuration,
      year: first.year,
      genre: first.genre,
      songs: containerTracks,
    );
  }

  // Also synthesize albums from completed tracks not already in matched containers.
  final tracksByAlbumKey = <String, List<Track>>{};
  for (final entry in completedEntries) {
    final t = entry.track;
    if (t.album.trim().isEmpty && t.albumId.trim().isEmpty) continue;
    final key = t.albumId.isNotEmpty
        ? 'id:${t.albumId}'
        : 'name:${t.album.trim().toLowerCase()}';
    if (albumsByKey.containsKey(key)) continue;
    tracksByAlbumKey.putIfAbsent(key, () => <Track>[]).add(t);
  }
  for (final entry in tracksByAlbumKey.entries) {
    final albumTracks = entry.value;
    final first = albumTracks.first;
    if (!_matchesTokens([
      first.album,
      first.artist,
      first.formattedArtist,
    ], tokens)) {
      continue;
    }
    albumTracks.sort((a, b) {
      final disc = a.discNumber.compareTo(b.discNumber);
      if (disc != 0) return disc;
      return a.track.compareTo(b.track);
    });
    final totalDuration = albumTracks.fold<int>(
      0,
      (sum, t) => sum + t.duration,
    );
    albumsByKey[entry.key] = Album(
      id: first.albumId,
      name: first.album.isNotEmpty ? first.album : first.albumId,
      artist: first.artist,
      artistId: first.artistId,
      artists: first.artists,
      displayArtist: first.displayArtist,
      coverArt: first.coverArt,
      songCount: albumTracks.length,
      duration: totalDuration,
      year: first.year,
      genre: first.genre,
      songs: albumTracks,
    );
  }
  final albums = albumsByKey.values.toList()
    ..sort((a, b) {
      final scoreDiff = _relevanceScore(
        a.name,
        normalized,
      ).compareTo(_relevanceScore(b.name, normalized));
      if (scoreDiff != 0) return scoreDiff;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  // 3. Matching artists aggregated from completed tracks.
  final artistAccum = <String, _OfflineArtistAccum>{};
  for (final entry in completedEntries) {
    final t = entry.track;
    final albumKey = t.albumId.isNotEmpty
        ? t.albumId
        : t.album.trim().toLowerCase();
    if (t.artists.isNotEmpty) {
      for (final ref in t.artists) {
        final name = ref.name.trim();
        if (name.isEmpty) continue;
        final key = ref.id.isNotEmpty ? 'id:${ref.id}' : 'name:${name.toLowerCase()}';
        final acc = artistAccum.putIfAbsent(
          key,
          () => _OfflineArtistAccum(
            id: ref.id,
            name: name,
            coverArt: t.coverArt,
          ),
        );
        if (albumKey.isNotEmpty) acc.albumKeys.add(albumKey);
      }
    } else {
      final name = t.artist.trim();
      if (name.isEmpty) continue;
      final key = t.artistId.isNotEmpty
          ? 'id:${t.artistId}'
          : 'name:${name.toLowerCase()}';
      final acc = artistAccum.putIfAbsent(
        key,
        () => _OfflineArtistAccum(
          id: t.artistId,
          name: name,
          coverArt: t.coverArt,
        ),
      );
      if (albumKey.isNotEmpty) acc.albumKeys.add(albumKey);
    }
  }
  final artists = <Artist>[
    for (final acc in artistAccum.values)
      if (_matchesTokens([acc.name], tokens))
        Artist(
          id: acc.id,
          name: acc.name,
          albumCount: acc.albumKeys.length,
          coverArt: acc.coverArt,
        ),
  ]..sort((a, b) {
      final scoreDiff = _relevanceScore(
        a.name,
        normalized,
      ).compareTo(_relevanceScore(b.name, normalized));
      if (scoreDiff != 0) return scoreDiff;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  // 4. Matching playlists from downloaded playlist containers.
  final matchedPlaylistContainers = filterOfflineContainers(
    downloads.playlists,
    downloads.tracks,
    query: rawQuery,
  );
  final playlists = <Playlist>[];
  for (final container in matchedPlaylistContainers) {
    final containerTracks = <Track>[
      for (final tid in container.trackIds)
        if (downloads.tracks[tid]?.isCompleted == true)
          downloads.tracks[tid]!.track,
    ];
    final totalDuration = containerTracks.fold<int>(
      0,
      (sum, t) => sum + t.duration,
    );
    playlists.add(
      Playlist(
        id: container.id,
        name: container.title,
        comment: container.subtitle,
        songCount: containerTracks.length,
        duration: totalDuration,
        coverArt: container.coverId,
        entries: containerTracks,
      ),
    );
  }
  playlists.sort((a, b) {
    final scoreDiff = _relevanceScore(
      a.name,
      normalized,
    ).compareTo(_relevanceScore(b.name, normalized));
    if (scoreDiff != 0) return scoreDiff;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });

  // 5. Matching genres aggregated from completed tracks.
  final genreAccum = <String, _OfflineGenreAccum>{};
  for (final entry in completedEntries) {
    final rawGenre = entry.track.genre.trim();
    if (rawGenre.isEmpty) continue;
    final key = rawGenre.toLowerCase();
    final acc = genreAccum.putIfAbsent(
      key,
      () => _OfflineGenreAccum(label: rawGenre),
    );
    acc.songCount++;
    final albumKey = entry.track.albumId.isNotEmpty
        ? entry.track.albumId
        : entry.track.album.trim().toLowerCase();
    if (albumKey.isNotEmpty) acc.albumKeys.add(albumKey);
  }
  final allOfflineGenres = <SubsonicGenre>[
    for (final acc in genreAccum.values)
      SubsonicGenre(
        value: acc.label,
        songCount: acc.songCount,
        albumCount: acc.albumKeys.length,
      ),
  ];
  final genres = filterMatchingGenres(allOfflineGenres, rawQuery);

  return OfflineUnifiedSearchResult(
    artists: artists,
    albums: albums,
    songs: songs,
    playlists: playlists,
    genres: genres,
  );
}

class _OfflineArtistAccum {
  _OfflineArtistAccum({
    required this.id,
    required this.name,
    required this.coverArt,
  });

  final String id;
  final String name;
  final String coverArt;
  final Set<String> albumKeys = <String>{};
}

class _OfflineGenreAccum {
  _OfflineGenreAccum({required this.label});

  final String label;
  int songCount = 0;
  final Set<String> albumKeys = <String>{};
}
