import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../persistence/app_database.dart';
import 'local_library_index.dart';
import 'local_library_scanner.dart';
import 'local_library_scanner_stub.dart'
    if (dart.library.io) 'local_library_scanner_io.dart'
    as io;
import 'local_lyrics.dart';
import 'm3u_playlist_codec.dart';

class _NoopHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw UnsupportedError(
      'LocalLibraryClient does not perform HTTP requests '
      '(${request.method} ${request.url})',
    );
  }

  @override
  void close() {}
}

class _AlbumAggregate {
  _AlbumAggregate({
    required this.album,
    required this.latestPlayedAt,
    required this.latestAddedAt,
    required this.latestModifiedAtMs,
    required this.effectiveRating,
    required this.genresLower,
  });

  final Album album;
  final DateTime? latestPlayedAt;
  final DateTime latestAddedAt;
  final int latestModifiedAtMs;
  final double effectiveRating;
  final Set<String> genresLower;
}

/// Offline-first [SubsonicClient] implementation backed by local folders,
/// Drift SQLite tables, sidecar/embedded lyrics, and [LocalLibraryScanner].
///
/// Performs zero HTTP requests.
class LocalLibraryClient extends SubsonicClient {
  LocalLibraryClient({
    required ServerConfig server,
    required this.db,
    required this.scanner,
    super.logger,
    super.onApiSuccess,
    super.localeCode,
    super.l10n,
  }) : super(server, httpClient: _NoopHttpClient());

  final AppDatabase db;
  final LocalLibraryScanner scanner;

  static const String _starredAlbumsKey = 'local_library::starred_albums';
  static const String _starredArtistsKey = 'local_library::starred_artists';
  static const String _entityRatingsKey = 'local_library::entity_ratings';

  final Random _random = Random();

  @override
  void close() {}

  // ---------------------------------------------------------------------------
  // Direct Subsonic `call(...)` dispatch (zero HTTP)
  // ---------------------------------------------------------------------------

  @override
  Future<Map<String, dynamic>> call(
    String endpoint, {
    Map<String, String> params = const {},
    Map<String, List<String>> multiParams = const {},
    bool logApiErrors = true,
  }) async {
    var name = endpoint.trim();
    if (name.startsWith('/')) name = name.substring(1);
    if (name.endsWith('.view')) {
      name = name.substring(0, name.length - 5);
    }

    switch (name) {
      case 'ping':
        onApiSuccess?.call();
        return const <String, dynamic>{
          'status': 'ok',
          'type': 'local',
          'serverVersion': '1.0',
          'openSubsonic': true,
        };

      case 'setRating':
        final id = params['id'] ?? '';
        final rating = int.tryParse(params['rating'] ?? '0') ?? 0;
        await setRating(id, rating);
        return const <String, dynamic>{'status': 'ok'};

      case 'search3':
        final result = await search3Paged(
          params['query'] ?? '',
          artistCount: int.tryParse(params['artistCount'] ?? '') ?? 20,
          artistOffset: int.tryParse(params['artistOffset'] ?? '') ?? 0,
          albumCount: int.tryParse(params['albumCount'] ?? '') ?? 20,
          albumOffset: int.tryParse(params['albumOffset'] ?? '') ?? 0,
          songCount: int.tryParse(params['songCount'] ?? '') ?? 30,
          songOffset: int.tryParse(params['songOffset'] ?? '') ?? 0,
          musicFolderId: params['musicFolderId'],
        );
        return <String, dynamic>{
          'status': 'ok',
          'searchResult3': result.toJson(),
        };

      case 'getGenres':
        final genres = await getGenres();
        return <String, dynamic>{
          'status': 'ok',
          'genres': <String, dynamic>{
            'genre': <Map<String, dynamic>>[
              for (final g in genres)
                <String, dynamic>{
                  'value': g.value,
                  'songCount': g.songCount,
                  'albumCount': g.albumCount,
                },
            ],
          },
        };

      case 'getRandomSongs':
        final songs = await _getRandomSongsFiltered(
          size: int.tryParse(params['size'] ?? '') ?? 40,
          genre: params['genre'],
          fromYear: int.tryParse(params['fromYear'] ?? ''),
          toYear: int.tryParse(params['toYear'] ?? ''),
          musicFolderId: params['musicFolderId'],
        );
        return <String, dynamic>{
          'status': 'ok',
          'randomSongs': <String, dynamic>{
            'song': <Map<String, dynamic>>[
              for (final song in songs) song.toJson(),
            ],
          },
        };

      case 'getSong':
        final id = params['id'] ?? '';
        final track = await getSong(id);
        return <String, dynamic>{
          'status': 'ok',
          'song': track.toJson(),
        };

      default:
        throw SubsonicException(
          code: 0,
          message: l10n.coreCErrLocalEndpointUnsupported(name),
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Status & Scanning
  // ---------------------------------------------------------------------------

  @override
  Future<bool> ping() async {
    onApiSuccess?.call();
    return true;
  }

  @override
  Future<ServerProbeResult> probeServer() async {
    onApiSuccess?.call();
    return const ServerProbeResult(
      serverType: 'local',
      serverVersion: '1.0',
      openSubsonic: true,
      extensions: <OpenSubsonicExtension>[],
      isAdmin: false,
      resolvedUsername: 'local',
      extensionsProbed: true,
    );
  }

  @override
  Future<ScanStatus> getScanStatus() async {
    final folders = await db.loadLocalFolders(enabledOnly: true);
    final tracks = await db.loadLocalTracks();
    DateTime? latestScan;
    for (final folder in folders) {
      final scannedAt = folder.lastScannedAt;
      if (scannedAt != null &&
          (latestScan == null || scannedAt.isAfter(latestScan))) {
        latestScan = scannedAt;
      }
    }
    return ScanStatus(
      scanning: scanner.isScanning,
      count: tracks.length,
      folderCount: folders.length,
      lastScan: latestScan?.toUtc().toIso8601String() ?? '',
    );
  }

  @override
  Future<ScanStatus> startScan() async {
    await scanner.scanAll();
    return getScanStatus();
  }

  // ---------------------------------------------------------------------------
  // Albums & Tracks Browsing
  // ---------------------------------------------------------------------------

  @override
  Future<List<Album>> getAlbumList2({
    required String type,
    int size = 20,
    int offset = 0,
    int? fromYear,
    int? toYear,
    String? genre,
    String? musicFolderId,
  }) async {
    final tracks = await _loadTracks(musicFolderId: musicFolderId);
    final starredAlbums = await _loadStarredMap(_starredAlbumsKey);
    final ratings = await _loadRatingsMap();
    final aggregates = _buildAlbumAggregates(
      tracks,
      starredAlbums: starredAlbums,
      ratings: ratings,
    );

    List<_AlbumAggregate> filtered;
    switch (type) {
      case 'recent':
        filtered = aggregates.where((a) => a.latestPlayedAt != null).toList()
          ..sort((a, b) {
            final cmp = b.latestPlayedAt!.compareTo(a.latestPlayedAt!);
            return cmp != 0
                ? cmp
                : a.album.name.toLowerCase().compareTo(
                    b.album.name.toLowerCase(),
                  );
          });

      case 'frequent':
        filtered = aggregates.where((a) => a.album.playCount > 0).toList()
          ..sort((a, b) {
            final cmp = b.album.playCount.compareTo(a.album.playCount);
            if (cmp != 0) return cmp;
            final aPlayed = a.latestPlayedAt?.millisecondsSinceEpoch ?? 0;
            final bPlayed = b.latestPlayedAt?.millisecondsSinceEpoch ?? 0;
            return bPlayed.compareTo(aPlayed);
          });

      case 'newest':
        filtered = List<_AlbumAggregate>.of(aggregates)
          ..sort((a, b) {
            final cmp = b.latestAddedAt.compareTo(a.latestAddedAt);
            if (cmp != 0) return cmp;
            final mCmp = b.latestModifiedAtMs.compareTo(a.latestModifiedAtMs);
            if (mCmp != 0) return mCmp;
            return a.album.name.toLowerCase().compareTo(
              b.album.name.toLowerCase(),
            );
          });

      case 'random':
        filtered = List<_AlbumAggregate>.of(aggregates)..shuffle(_random);

      case 'alphabeticalByArtist':
        filtered = List<_AlbumAggregate>.of(aggregates)
          ..sort((a, b) {
            final cmp = a.album.artist.toLowerCase().compareTo(
              b.album.artist.toLowerCase(),
            );
            return cmp != 0
                ? cmp
                : a.album.name.toLowerCase().compareTo(
                    b.album.name.toLowerCase(),
                  );
          });

      case 'starred':
        filtered = aggregates.where((a) => a.album.isStarred).toList()
          ..sort((a, b) {
            final cmp = b.album.starred.compareTo(a.album.starred);
            return cmp != 0
                ? cmp
                : a.album.name.toLowerCase().compareTo(
                    b.album.name.toLowerCase(),
                  );
          });

      case 'byYear':
        final descending =
            fromYear != null && toYear != null && fromYear > toYear;
        final minYear = descending ? toYear : fromYear;
        final maxYear = descending ? fromYear : toYear;
        filtered = aggregates.where((a) {
          final y = a.album.year;
          if (y <= 0) return false;
          if (minYear != null && y < minYear) return false;
          if (maxYear != null && y > maxYear) return false;
          return true;
        }).toList()
          ..sort((a, b) {
            final cmp = descending
                ? b.album.year.compareTo(a.album.year)
                : a.album.year.compareTo(b.album.year);
            return cmp != 0
                ? cmp
                : a.album.name.toLowerCase().compareTo(
                    b.album.name.toLowerCase(),
                  );
          });

      case 'byGenre':
        final target = genre?.trim().toLowerCase() ?? '';
        filtered = target.isEmpty
            ? List<_AlbumAggregate>.of(aggregates)
            : aggregates
                  .where(
                    (a) =>
                        a.genresLower.contains(target) ||
                        a.album.genre.toLowerCase() == target,
                  )
                  .toList();
        filtered.sort(
          (a, b) =>
              a.album.name.toLowerCase().compareTo(b.album.name.toLowerCase()),
        );

      case 'highest':
        filtered = aggregates.where((a) => a.effectiveRating > 0).toList()
          ..sort((a, b) {
            final cmp = b.effectiveRating.compareTo(a.effectiveRating);
            return cmp != 0
                ? cmp
                : a.album.name.toLowerCase().compareTo(
                    b.album.name.toLowerCase(),
                  );
          });

      case 'alphabeticalByName':
      default:
        filtered = List<_AlbumAggregate>.of(aggregates)
          ..sort(
            (a, b) => a.album.name.toLowerCase().compareTo(
              b.album.name.toLowerCase(),
            ),
          );
    }

    return _slice(filtered, offset: offset, count: size)
        .map((a) => a.album)
        .toList(growable: false);
  }

  @override
  Future<List<Track>> getRandomSongs({
    int size = 40,
    String? genre,
    String? musicFolderId,
  }) => _getRandomSongsFiltered(
    size: size,
    genre: genre,
    musicFolderId: musicFolderId,
  );

  Future<List<Track>> _getRandomSongsFiltered({
    int size = 40,
    String? genre,
    int? fromYear,
    int? toYear,
    String? musicFolderId,
  }) async {
    if (size <= 0) return const <Track>[];
    if (musicFolderId == null || musicFolderId.isEmpty) {
      final rows = await db.loadRandomLocalTracks(
        limit: size,
        genre: genre,
        fromYear: fromYear,
        toYear: toYear,
      );
      return <Track>[for (final row in rows) localTrackToTrack(row)];
    }

    final cleanGenre = genre?.trim().toLowerCase() ?? '';
    final folderRows = await db.loadLocalTracks(folderId: musicFolderId);
    final candidates = folderRows.where((t) {
      if (cleanGenre.isNotEmpty && t.genre.trim().toLowerCase() != cleanGenre) {
        return false;
      }
      if (fromYear != null && fromYear > 0 && (t.year <= 0 || t.year < fromYear)) {
        return false;
      }
      if (toYear != null && toYear > 0 && (t.year <= 0 || t.year > toYear)) {
        return false;
      }
      return true;
    }).toList();
    candidates.shuffle(_random);
    return <Track>[
      for (final row in candidates.take(size)) localTrackToTrack(row),
    ];
  }

  @override
  Future<List<Track>> getSimilarSongs2(String id, {int count = 30}) async {
    if (count <= 0) return const <Track>[];
    final allTracks = await db.loadLocalTracks();
    if (allTracks.isEmpty) return const <Track>[];

    final seedTrack = await db.getLocalTrack(id);
    String targetGenre = seedTrack?.genre.trim().toLowerCase() ?? '';
    String targetArtistId = seedTrack?.artistId ?? '';

    if (seedTrack == null) {
      final artistTracks =
          allTracks.where((t) => t.artistId == id).toList(growable: false);
      if (artistTracks.isNotEmpty) {
        targetArtistId = id;
        for (final t in artistTracks) {
          if (t.genre.trim().isNotEmpty) {
            targetGenre = t.genre.trim().toLowerCase();
            break;
          }
        }
      }
    }

    final sameGenre = <LocalTrack>[];
    final sameArtist = <LocalTrack>[];
    final others = <LocalTrack>[];

    for (final t in allTracks) {
      if (t.id == id) continue;
      if (targetGenre.isNotEmpty &&
          t.genre.trim().toLowerCase() == targetGenre) {
        sameGenre.add(t);
      } else if (targetArtistId.isNotEmpty && t.artistId == targetArtistId) {
        sameArtist.add(t);
      } else {
        others.add(t);
      }
    }

    sameGenre.shuffle(_random);
    sameArtist.shuffle(_random);
    others.shuffle(_random);

    final picked = <LocalTrack>[
      ...sameGenre,
      ...sameArtist,
      ...others,
    ].take(count);
    return <Track>[for (final t in picked) localTrackToTrack(t)];
  }

  @override
  Future<Album> getAlbum(String id) async {
    final rows = await db.loadLocalTracksByAlbum(id);
    if (rows.isEmpty) {
      throw SubsonicException(code: 70, message: l10n.coreCErrAlbumNotFound);
    }
    final starredAlbums = await _loadStarredMap(_starredAlbumsKey);
    final ratings = await _loadRatingsMap();
    final aggs = _buildAlbumAggregates(
      rows,
      starredAlbums: starredAlbums,
      ratings: ratings,
      includeSongs: true,
    );
    return aggs.first.album;
  }

  @override
  Future<AlbumInfo> getAlbumInfo2(String id) async => const AlbumInfo();

  @override
  Future<List<Artist>> getArtists({String? musicFolderId}) async {
    final tracks = await _loadTracks(musicFolderId: musicFolderId);
    final starredAlbums = await _loadStarredMap(_starredAlbumsKey);
    final starredArtists = await _loadStarredMap(_starredArtistsKey);
    final ratings = await _loadRatingsMap();
    final artists = _buildArtists(
      tracks,
      starredAlbums: starredAlbums,
      starredArtists: starredArtists,
      ratings: ratings,
    );
    artists.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return artists;
  }

  @override
  Future<Artist> getArtist(String id) async {
    final rows = await db.loadLocalTracksByArtist(id);
    if (rows.isEmpty) {
      throw SubsonicException(code: 70, message: l10n.coreCErrArtistNotFound);
    }
    final starredAlbums = await _loadStarredMap(_starredAlbumsKey);
    final starredArtists = await _loadStarredMap(_starredArtistsKey);
    final ratings = await _loadRatingsMap();
    final artists = _buildArtists(
      rows,
      starredAlbums: starredAlbums,
      starredArtists: starredArtists,
      ratings: ratings,
      includeAlbums: true,
    );
    return artists.first;
  }

  @override
  Future<ArtistInfo> getArtistInfo2(String id) async {
    final allTracks = await db.loadLocalTracks();
    final artistGenres = <String>{};
    for (final t in allTracks) {
      if (t.artistId == id && t.genre.trim().isNotEmpty) {
        artistGenres.add(t.genre.trim().toLowerCase());
      }
    }
    if (artistGenres.isEmpty) return const ArtistInfo();

    final similarTracks = allTracks
        .where(
          (t) =>
              t.artistId != id &&
              t.genre.trim().isNotEmpty &&
              artistGenres.contains(t.genre.trim().toLowerCase()),
        )
        .toList(growable: false);
    if (similarTracks.isEmpty) return const ArtistInfo();

    final starredAlbums = await _loadStarredMap(_starredAlbumsKey);
    final starredArtists = await _loadStarredMap(_starredArtistsKey);
    final ratings = await _loadRatingsMap();
    final similar = _buildArtists(
      similarTracks,
      starredAlbums: starredAlbums,
      starredArtists: starredArtists,
      ratings: ratings,
    )..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return ArtistInfo(similarArtists: similar.take(10).toList(growable: false));
  }

  @override
  Future<List<Track>> getTopSongs(String artistName, {int count = 10}) async {
    final needle = artistName.trim().toLowerCase();
    if (needle.isEmpty || count <= 0) return const <Track>[];
    final allTracks = await db.loadLocalTracks();
    final matches = allTracks.where((t) {
      return t.artist.trim().toLowerCase() == needle ||
          t.albumArtist.trim().toLowerCase() == needle;
    }).toList();
    matches.sort((a, b) {
      final playCmp = b.playCount.compareTo(a.playCount);
      if (playCmp != 0) return playCmp;
      final ratingCmp = b.userRating.compareTo(a.userRating);
      if (ratingCmp != 0) return ratingCmp;
      final starCmp = (b.starred ? 1 : 0).compareTo(a.starred ? 1 : 0);
      if (starCmp != 0) return starCmp;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return <Track>[for (final row in matches.take(count)) localTrackToTrack(row)];
  }

  @override
  Future<Track> getSong(String id) async {
    final row = await db.getLocalTrack(id);
    if (row == null) {
      throw SubsonicException(code: 70, message: l10n.coreCErrSongNotFound);
    }
    return localTrackToTrack(row);
  }

  // ---------------------------------------------------------------------------
  // Genres & Folder Browsing
  // ---------------------------------------------------------------------------

  @override
  Future<List<SubsonicGenre>> getGenres() async {
    final tracks = await db.loadLocalTracks();
    final displayByKey = <String, String>{};
    final songCounts = <String, int>{};
    final albumsByGenre = <String, Set<String>>{};

    for (final t in tracks) {
      final raw = t.genre.trim();
      if (raw.isEmpty) continue;
      final key = raw.toLowerCase();
      displayByKey.putIfAbsent(key, () => raw);
      songCounts[key] = (songCounts[key] ?? 0) + 1;
      if (t.albumId.isNotEmpty) {
        (albumsByGenre[key] ??= <String>{}).add(t.albumId);
      }
    }

    final genres = <SubsonicGenre>[
      for (final key in displayByKey.keys)
        SubsonicGenre(
          value: displayByKey[key]!,
          songCount: songCounts[key] ?? 0,
          albumCount: albumsByGenre[key]?.length ?? 0,
        ),
    ];
    genres.sort((a, b) {
      final cmp = b.songCount.compareTo(a.songCount);
      return cmp != 0
          ? cmp
          : a.value.toLowerCase().compareTo(b.value.toLowerCase());
    });
    return genres;
  }

  @override
  Future<List<Track>> getSongsByGenre(
    String genre, {
    int count = 30,
    int offset = 0,
    String? musicFolderId,
  }) async {
    if (count <= 0) return const <Track>[];
    if (musicFolderId == null || musicFolderId.isEmpty) {
      final rows = await db.loadLocalTracksByGenre(
        genre,
        offset: offset,
        limit: count,
      );
      return <Track>[for (final r in rows) localTrackToTrack(r)];
    }

    final target = genre.trim().toLowerCase();
    final rows = (await db.loadLocalTracks(folderId: musicFolderId))
        .where((t) => t.genre.trim().toLowerCase() == target)
        .toList();
    rows.sort((a, b) {
      final artistCmp = a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
      if (artistCmp != 0) return artistCmp;
      final albCmp = a.album.toLowerCase().compareTo(b.album.toLowerCase());
      if (albCmp != 0) return albCmp;
      final discCmp = a.discNumber.compareTo(b.discNumber);
      if (discCmp != 0) return discCmp;
      return a.trackNumber.compareTo(b.trackNumber);
    });
    return _slice(rows, offset: offset, count: count)
        .map(localTrackToTrack)
        .toList(growable: false);
  }

  @override
  Future<List<MusicFolder>> getMusicFolders() async {
    final folders = await db.loadLocalFolders(enabledOnly: true);
    return <MusicFolder>[
      for (final f in folders) MusicFolder(id: f.id, name: f.name),
    ];
  }

  @override
  Future<MusicDirectory> getIndexes({String? musicFolderId}) async {
    if (musicFolderId != null && musicFolderId.isNotEmpty) {
      return getMusicDirectory(musicFolderId);
    }
    final folders = await db.loadLocalFolders(enabledOnly: true);
    if (folders.isEmpty) {
      return const MusicDirectory(id: '');
    }
    if (folders.length == 1) {
      return getMusicDirectory(folders.first.id);
    }

    final allTracks = await db.loadLocalTracks();
    final coverByFolder = <String, String>{};
    for (final t in allTracks) {
      if (t.coverId.isNotEmpty) {
        coverByFolder.putIfAbsent(t.folderId, () => t.coverId);
      }
    }

    final rootDirs = <MusicDirectoryFolder>[
      for (final f in folders)
        MusicDirectoryFolder(
          id: f.id,
          title: f.name,
          coverArt: coverByFolder[f.id] ?? '',
          songCount: f.trackCount,
        ),
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    return MusicDirectory(id: '', folders: rootDirs);
  }

  @override
  Future<MusicDirectory> getMusicDirectory(String id) async {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      return getIndexes();
    }

    String folderId;
    String relDir;

    if (trimmed.startsWith('ld_')) {
      final rest = trimmed.substring(3);
      final sepIdx = rest.indexOf('::');
      if (sepIdx < 0) {
        return MusicDirectory(id: trimmed);
      }
      folderId = rest.substring(0, sepIdx);
      relDir = _normalizeRelDir(rest.substring(sepIdx + 2));
    } else {
      folderId = trimmed;
      relDir = '';
    }

    final folder = await db.getLocalFolder(folderId);
    if (folder == null || !folder.enabled) {
      return MusicDirectory(id: trimmed);
    }

    final folderTracks = await db.loadLocalTracks(folderId: folder.id);
    final prefix = relDir.isEmpty ? '' : '$relDir/';

    final directTracks = <LocalTrack>[];
    final subfolderStats =
        <String, ({int songCount, String coverId, String artist, String album})>{};

    for (final track in folderTracks) {
      final rel = track.relativePath.replaceAll('\\', '/');
      if (prefix.isNotEmpty && !rel.startsWith(prefix)) continue;
      final remainder = prefix.isEmpty ? rel : rel.substring(prefix.length);
      if (remainder.isEmpty) continue;

      final slashIdx = remainder.indexOf('/');
      if (slashIdx < 0) {
        directTracks.add(track);
      } else {
        final childName = remainder.substring(0, slashIdx);
        final prev = subfolderStats[childName];
        if (prev == null) {
          subfolderStats[childName] = (
            songCount: 1,
            coverId: track.coverId,
            artist: track.albumArtist.isNotEmpty ? track.albumArtist : track.artist,
            album: track.album,
          );
        } else {
          subfolderStats[childName] = (
            songCount: prev.songCount + 1,
            coverId: prev.coverId.isNotEmpty ? prev.coverId : track.coverId,
            artist: prev.artist,
            album: prev.album,
          );
        }
      }
    }

    final childFolders = <MusicDirectoryFolder>[
      for (final entry in subfolderStats.entries)
        MusicDirectoryFolder(
          id: 'ld_${folder.id}::${relDir.isEmpty ? entry.key : '$relDir/${entry.key}'}',
          title: entry.key,
          parent: trimmed,
          coverArt: entry.value.coverId,
          artist: entry.value.artist,
          album: entry.value.album,
          songCount: entry.value.songCount,
        ),
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    directTracks.sort((a, b) {
      final discCmp = a.discNumber.compareTo(b.discNumber);
      if (discCmp != 0) return discCmp;
      final trackCmp = a.trackNumber.compareTo(b.trackNumber);
      if (trackCmp != 0) return trackCmp;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });

    final String parentId;
    if (relDir.isEmpty) {
      parentId = '';
    } else if (!relDir.contains('/')) {
      parentId = folder.id;
    } else {
      parentId =
          'ld_${folder.id}::${relDir.substring(0, relDir.lastIndexOf('/'))}';
    }

    final dirName = relDir.isEmpty ? folder.name : relDir.split('/').last;

    return MusicDirectory(
      id: trimmed,
      parent: parentId,
      name: dirName,
      folders: childFolders,
      tracks: <Track>[for (final t in directTracks) localTrackToTrack(t)],
    );
  }

  // ---------------------------------------------------------------------------
  // Search
  // ---------------------------------------------------------------------------

  @override
  Future<SearchResult> search3(
    String query, {
    int artistCount = 20,
    int albumCount = 20,
    int songCount = 30,
    String? musicFolderId,
  }) => search3Paged(
    query,
    artistCount: artistCount,
    albumCount: albumCount,
    songCount: songCount,
    musicFolderId: musicFolderId,
  );

  @override
  Future<SearchResult> search3Paged(
    String query, {
    int artistCount = 20,
    int artistOffset = 0,
    int albumCount = 20,
    int albumOffset = 0,
    int songCount = 30,
    int songOffset = 0,
    String? musicFolderId,
  }) async {
    final needle = query.trim().toLowerCase();
    final tracks = await _loadTracks(musicFolderId: musicFolderId);
    final starredAlbums = await _loadStarredMap(_starredAlbumsKey);
    final starredArtists = await _loadStarredMap(_starredArtistsKey);
    final ratings = await _loadRatingsMap();

    // Artists
    List<Artist> matchedArtists = const <Artist>[];
    if (artistCount > 0) {
      final allArtists = _buildArtists(
        tracks,
        starredAlbums: starredAlbums,
        starredArtists: starredArtists,
        ratings: ratings,
      );
      final filtered = needle.isEmpty
          ? allArtists
          : allArtists
                .where((a) => a.name.toLowerCase().contains(needle))
                .toList();
      filtered.sort((a, b) {
        if (needle.isNotEmpty) {
          final aStarts = a.name.toLowerCase().startsWith(needle) ? 0 : 1;
          final bStarts = b.name.toLowerCase().startsWith(needle) ? 0 : 1;
          if (aStarts != bStarts) return aStarts.compareTo(bStarts);
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      matchedArtists =
          _slice(filtered, offset: artistOffset, count: artistCount);
    }

    // Albums
    List<Album> matchedAlbums = const <Album>[];
    if (albumCount > 0) {
      final allAlbums = _buildAlbumAggregates(
        tracks,
        starredAlbums: starredAlbums,
        ratings: ratings,
      ).map((a) => a.album).toList();
      final filtered = needle.isEmpty
          ? allAlbums
          : allAlbums.where((a) {
              return a.name.toLowerCase().contains(needle) ||
                  a.artist.toLowerCase().contains(needle) ||
                  a.genre.toLowerCase().contains(needle);
            }).toList();
      filtered.sort((a, b) {
        if (needle.isNotEmpty) {
          final aStarts = a.name.toLowerCase().startsWith(needle) ? 0 : 1;
          final bStarts = b.name.toLowerCase().startsWith(needle) ? 0 : 1;
          if (aStarts != bStarts) return aStarts.compareTo(bStarts);
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      matchedAlbums = _slice(filtered, offset: albumOffset, count: albumCount);
    }

    // Songs
    List<Track> matchedSongs = const <Track>[];
    if (songCount > 0) {
      final filtered = needle.isEmpty
          ? List<LocalTrack>.of(tracks)
          : tracks.where((t) {
              return t.title.toLowerCase().contains(needle) ||
                  t.artist.toLowerCase().contains(needle) ||
                  t.albumArtist.toLowerCase().contains(needle) ||
                  t.album.toLowerCase().contains(needle) ||
                  t.genre.toLowerCase().contains(needle);
            }).toList();
      filtered.sort((a, b) {
        if (needle.isNotEmpty) {
          final aRank = _trackMatchRank(a, needle);
          final bRank = _trackMatchRank(b, needle);
          if (aRank != bRank) return aRank.compareTo(bRank);
        }
        final titleCmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
        return titleCmp != 0
            ? titleCmp
            : a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
      });
      matchedSongs = _slice(filtered, offset: songOffset, count: songCount)
          .map(localTrackToTrack)
          .toList(growable: false);
    }

    return SearchResult(
      artists: matchedArtists,
      albums: matchedAlbums,
      songs: matchedSongs,
    );
  }

  static int _trackMatchRank(LocalTrack track, String needle) {
    final titleLower = track.title.toLowerCase();
    if (titleLower.startsWith(needle)) return 0;
    if (titleLower.contains(needle)) return 1;
    if (track.artist.toLowerCase().contains(needle) ||
        track.albumArtist.toLowerCase().contains(needle)) {
      return 2;
    }
    return 3;
  }

  // ---------------------------------------------------------------------------
  // Playlists & M3U Import/Export
  // ---------------------------------------------------------------------------

  @override
  Future<List<Playlist>> getPlaylists() async {
    final playlists = await db.loadLocalPlaylists();
    final summaries = await db.loadLocalPlaylistSummaries();
    return <Playlist>[
      for (final pl in playlists)
        Playlist(
          id: pl.id,
          name: pl.name,
          comment: pl.comment,
          owner: 'local',
          public: false,
          songCount: summaries[pl.id]?.songCount ?? 0,
          duration: summaries[pl.id]?.durationSec ?? 0,
          coverArt: summaries[pl.id]?.coverId ?? '',
        ),
    ];
  }

  @override
  Future<Playlist> getPlaylist(String id) async {
    final pl = await db.getLocalPlaylist(id);
    if (pl == null) {
      throw SubsonicException(
        code: 70,
        message: l10n.coreCErrPlaylistNotFound,
      );
    }
    final rows = await db.loadLocalPlaylistTracks(id);
    final entries = <Track>[for (final r in rows) localTrackToTrack(r)];
    var totalDuration = 0;
    var coverArt = '';
    for (final track in entries) {
      totalDuration += track.duration;
      if (coverArt.isEmpty && track.coverArt.isNotEmpty) {
        coverArt = track.coverArt;
      }
    }
    return Playlist(
      id: pl.id,
      name: pl.name,
      comment: pl.comment,
      owner: 'local',
      public: false,
      songCount: entries.length,
      duration: totalDuration,
      coverArt: coverArt,
      entries: entries,
    );
  }

  @override
  Future<Playlist?> createPlaylist({
    required String name,
    List<String> songIds = const [],
  }) async {
    final cleanName = name.trim().isEmpty
        ? l10n.coreCLocalUntitledPlaylist
        : name.trim();
    final now = DateTime.now();
    final id =
        'lp_${now.microsecondsSinceEpoch}_${_random.nextInt(1 << 20).toRadixString(16)}';

    await db.upsertLocalPlaylist(
      LocalPlaylistsCompanion.insert(
        id: id,
        name: cleanName,
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    if (songIds.isNotEmpty) {
      await db.replaceLocalPlaylistEntries(id, songIds);
    }
    return getPlaylist(id);
  }

  @override
  Future<void> updatePlaylist({
    required String playlistId,
    String? name,
    String? comment,
    bool? isPublic,
    List<String> songIdsToAdd = const [],
    List<int> songIndexesToRemove = const [],
    List<String> allowedUsersToAdd = const [],
    List<String> allowedUsersToRemove = const [],
    String? role,
  }) async {
    final existing = await db.getLocalPlaylist(playlistId);
    if (existing == null) {
      throw SubsonicException(
        code: 70,
        message: l10n.coreCErrPlaylistNotFound,
      );
    }
    if (name != null || comment != null) {
      await db.updateLocalPlaylistMeta(
        playlistId,
        name: name?.trim(),
        comment: comment?.trim(),
      );
    }
    if (songIndexesToRemove.isNotEmpty) {
      await db.removeLocalPlaylistEntryPositions(
        playlistId,
        songIndexesToRemove,
      );
    }
    if (songIdsToAdd.isNotEmpty) {
      await db.appendLocalPlaylistTracks(playlistId, songIdsToAdd);
    }
  }

  @override
  Future<void> deletePlaylist(String id) async {
    await db.deleteLocalPlaylist(id);
  }

  /// Imports a local `.m3u` / `.m3u8` file into a Drift local playlist by
  /// resolving entries relative to the playlist's directory and matching them
  /// against indexed local tracks.
  Future<Playlist> importM3uFile(
    String m3uFilePath, {
    String? nameOverride,
  }) async {
    final String content;
    try {
      content = await io.readTextFileAtPath(m3uFilePath);
    } catch (e) {
      throw SubsonicException(
        code: 70,
        message: l10n.coreCErrLocalReadPlaylistFile(m3uFilePath, e.toString()),
      );
    }

    final baseDir = p.dirname(m3uFilePath);
    final parsedPaths = parseM3u(content, baseDir: baseDir);
    final headerName = parseM3uPlaylistName(content);
    final fallbackName = p.basenameWithoutExtension(m3uFilePath);
    final playlistName = (nameOverride != null && nameOverride.trim().isNotEmpty)
        ? nameOverride.trim()
        : (headerName != null && headerName.isNotEmpty
              ? headerName
              : (fallbackName.isNotEmpty
                    ? fallbackName
                    : l10n.brwImportedPlaylistDefault));

    final allTracks = await db.loadLocalTracks();
    final byExactPath = <String, LocalTrack>{};
    final byNormalizedPath = <String, LocalTrack>{};
    final byNormalizedLower = <String, LocalTrack>{};

    for (final track in allTracks) {
      byExactPath[track.filePath] = track;
      final norm = _normalizePathForMatch(track.filePath);
      byNormalizedPath.putIfAbsent(norm, () => track);
      byNormalizedLower.putIfAbsent(norm.toLowerCase(), () => track);
    }

    final matchedTrackIds = <String>[];
    for (final rawEntryPath in parsedPaths) {
      final norm = _normalizePathForMatch(rawEntryPath);
      final match = byExactPath[rawEntryPath] ??
          byNormalizedPath[norm] ??
          byNormalizedLower[norm.toLowerCase()];
      if (match != null) {
        matchedTrackIds.add(match.id);
      }
    }

    final created = await createPlaylist(
      name: playlistName,
      songIds: matchedTrackIds,
    );
    return created!;
  }

  /// Exports a local playlist as an Extended M3U8 (`#EXTM3U`) string.
  Future<String> exportPlaylistAsM3u8(String playlistId) async {
    final playlist = await getPlaylist(playlistId);
    return encodeM3u8(playlist.name, playlist.entries);
  }

  @override
  Future<String> exportPlaylistM3U8(String playlistId) =>
      exportPlaylistAsM3u8(playlistId);

  // ---------------------------------------------------------------------------
  // Stars & Ratings
  // ---------------------------------------------------------------------------

  @override
  Future<SearchResult> getStarred2() async {
    final starredTrackRows = await db.loadStarredLocalTracks();
    final songs = <Track>[
      for (final row in starredTrackRows) localTrackToTrack(row),
    ];

    final starredAlbums = await _loadStarredMap(_starredAlbumsKey);
    final starredArtists = await _loadStarredMap(_starredArtistsKey);

    if (starredAlbums.isEmpty && starredArtists.isEmpty) {
      return SearchResult(songs: songs);
    }

    final allTracks = await db.loadLocalTracks();
    final ratings = await _loadRatingsMap();

    final albums = starredAlbums.isEmpty
        ? const <Album>[]
        : (_buildAlbumAggregates(
              allTracks,
              starredAlbums: starredAlbums,
              ratings: ratings,
            )
            .where((a) => a.album.isStarred)
            .map((a) => a.album)
            .toList()
          ..sort((a, b) => b.starred.compareTo(a.starred)));

    final artists = starredArtists.isEmpty
        ? const <Artist>[]
        : (_buildArtists(
              allTracks,
              starredAlbums: starredAlbums,
              starredArtists: starredArtists,
              ratings: ratings,
            )
            .where((a) => a.isStarred)
            .toList()
          ..sort((a, b) => b.starred.compareTo(a.starred)));

    return SearchResult(artists: artists, albums: albums, songs: songs);
  }

  @override
  Future<void> star({String? id, String? albumId, String? artistId}) async {
    final now = DateTime.now();
    final nowIso = now.toUtc().toIso8601String();
    if (id != null && id.isNotEmpty) {
      if (id.startsWith('la_')) {
        await _setStarredEntry(_starredAlbumsKey, id, nowIso);
      } else if (id.startsWith('lar_')) {
        await _setStarredEntry(_starredArtistsKey, id, nowIso);
      } else {
        await db.setLocalTrackStarred(id, starred: true, starredAt: now);
      }
    }
    if (albumId != null && albumId.isNotEmpty) {
      await _setStarredEntry(_starredAlbumsKey, albumId, nowIso);
    }
    if (artistId != null && artistId.isNotEmpty) {
      await _setStarredEntry(_starredArtistsKey, artistId, nowIso);
    }
  }

  @override
  Future<void> unstar({String? id, String? albumId, String? artistId}) async {
    if (id != null && id.isNotEmpty) {
      if (id.startsWith('la_')) {
        await _setStarredEntry(_starredAlbumsKey, id, null);
      } else if (id.startsWith('lar_')) {
        await _setStarredEntry(_starredArtistsKey, id, null);
      } else {
        await db.setLocalTrackStarred(id, starred: false);
      }
    }
    if (albumId != null && albumId.isNotEmpty) {
      await _setStarredEntry(_starredAlbumsKey, albumId, null);
    }
    if (artistId != null && artistId.isNotEmpty) {
      await _setStarredEntry(_starredArtistsKey, artistId, null);
    }
  }

  @override
  Future<void> setRating(String id, int rating) async {
    if (id.isEmpty) return;
    final clamped = rating.clamp(0, 5);
    if (id.startsWith('la_') || id.startsWith('lar_')) {
      final map = await _loadRatingsMap();
      if (clamped == 0) {
        map.remove(id);
      } else {
        map[id] = clamped;
      }
      await db.setSetting(_entityRatingsKey, jsonEncode(map));
      return;
    }
    await db.setLocalTrackRating(id, clamped);
  }

  // ---------------------------------------------------------------------------
  // Lyrics
  // ---------------------------------------------------------------------------

  @override
  Future<List<StructuredLyrics>> getLyricsBySongId(
    String id, {
    bool enhanced = true,
  }) async {
    final row = await db.getLocalTrack(id);
    if (row == null) return const <StructuredLyrics>[];
    return readLocalTrackLyrics(
      row.filePath,
      embeddedLyrics: row.embeddedLyrics,
      displayArtist: row.artist.isNotEmpty ? row.artist : row.albumArtist,
      displayTitle: row.title,
    );
  }

  @override
  Future<List<StructuredLyrics>> getLyrics({
    required String artist,
    String title = '',
  }) async {
    final cleanArtist = artist.trim().toLowerCase();
    final cleanTitle = title.trim().toLowerCase();
    if (cleanArtist.isEmpty && cleanTitle.isEmpty) {
      return const <StructuredLyrics>[];
    }

    final tracks = await db.loadLocalTracks();
    LocalTrack? match;
    for (final t in tracks) {
      final artistMatch = cleanArtist.isEmpty ||
          t.artist.trim().toLowerCase() == cleanArtist ||
          t.albumArtist.trim().toLowerCase() == cleanArtist;
      final titleMatch =
          cleanTitle.isEmpty || t.title.trim().toLowerCase() == cleanTitle;
      if (artistMatch && titleMatch) {
        match = t;
        break;
      }
    }
    if (match == null) return const <StructuredLyrics>[];
    return readLocalTrackLyrics(
      match.filePath,
      embeddedLyrics: match.embeddedLyrics,
      displayArtist: match.artist.isNotEmpty ? match.artist : match.albumArtist,
      displayTitle: match.title,
    );
  }

  // ---------------------------------------------------------------------------
  // Scrobbling, Playback Reporting, Play Queue, Stats & History
  // ---------------------------------------------------------------------------

  @override
  Future<void> scrobble({
    required String id,
    bool submission = true,
    int? timeMs,
  }) async {
    if (!submission || id.isEmpty) return;
    final playedAt = (timeMs != null && timeMs > 0)
        ? DateTime.fromMillisecondsSinceEpoch(timeMs)
        : DateTime.now();
    await db.recordLocalTrackPlay(id, playedAt: playedAt);
  }

  @override
  Future<void> reportPlayback({
    required String mediaId,
    String mediaType = 'song',
    required String state,
    required int positionMs,
    double? playbackRate,
    bool ignoreScrobble = false,
  }) async {}

  @override
  Future<ServerPlayQueue?> getPlayQueue() async => null;

  @override
  Future<ServerPlayQueue?> getPlayQueueByIndex() async => null;

  @override
  Future<void> savePlayQueue({
    required List<String> trackIds,
    String? currentTrackId,
    int? positionMs,
  }) async {}

  @override
  Future<void> savePlayQueueByIndex({
    required List<String> trackIds,
    required int currentIndex,
    int? positionMs,
  }) async {}

  @override
  Future<ListeningStats> getStats({
    String range = '30d',
    int limit = 10,
  }) async {
    final sinceMs = _parseStatsRangeSinceMs(range);
    final events = await db.loadLocalPlayEvents(sinceMs: sinceMs);
    final tracks = await db.loadLocalTracks();
    final trackById = <String, LocalTrack>{
      for (final t in tracks) t.id: t,
    };

    var totalPlays = 0;
    var totalDurationSec = 0;
    final uniqueTracks = <String>{};
    final uniqueArtists = <String>{};
    final uniqueAlbums = <String>{};

    final trackPlays = <String, int>{};
    final trackDurations = <String, int>{};

    final albumPlays = <String, int>{};
    final albumDurations = <String, int>{};
    final albumSample = <String, LocalTrack>{};

    final artistPlays = <String, int>{};
    final artistDurations = <String, int>{};
    final artistSample = <String, LocalTrack>{};

    final genrePlays = <String, int>{};
    final genreDisplay = <String, String>{};

    for (final event in events) {
      final track = trackById[event.trackId];
      if (track == null) continue;
      totalPlays++;
      totalDurationSec += track.durationSec;
      uniqueTracks.add(track.id);

      trackPlays[track.id] = (trackPlays[track.id] ?? 0) + 1;
      trackDurations[track.id] =
          (trackDurations[track.id] ?? 0) + track.durationSec;

      if (track.albumId.isNotEmpty) {
        uniqueAlbums.add(track.albumId);
        albumPlays[track.albumId] = (albumPlays[track.albumId] ?? 0) + 1;
        albumDurations[track.albumId] =
            (albumDurations[track.albumId] ?? 0) + track.durationSec;
        albumSample.putIfAbsent(track.albumId, () => track);
      }

      if (track.artistId.isNotEmpty) {
        uniqueArtists.add(track.artistId);
        artistPlays[track.artistId] = (artistPlays[track.artistId] ?? 0) + 1;
        artistDurations[track.artistId] =
            (artistDurations[track.artistId] ?? 0) + track.durationSec;
        artistSample.putIfAbsent(track.artistId, () => track);
      }

      final cleanGenre = track.genre.trim();
      if (cleanGenre.isNotEmpty) {
        final key = cleanGenre.toLowerCase();
        genreDisplay.putIfAbsent(key, () => cleanGenre);
        genrePlays[key] = (genrePlays[key] ?? 0) + 1;
      }
    }

    final safeLimit = limit > 0 ? limit : 10;

    final topArtists = <StatsArtist>[
      for (final id in artistPlays.keys)
        StatsArtist(
          id: id,
          name: artistSample[id]!.albumArtist.isNotEmpty
              ? artistSample[id]!.albumArtist
              : artistSample[id]!.artist,
          playCount: artistPlays[id]!,
          durationSec: artistDurations[id] ?? 0,
          coverArt: artistSample[id]!.coverId,
        ),
    ]..sort((a, b) {
        final cmp = b.playCount.compareTo(a.playCount);
        if (cmp != 0) return cmp;
        final durCmp = b.durationSec.compareTo(a.durationSec);
        return durCmp != 0
            ? durCmp
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    final topAlbums = <StatsAlbum>[
      for (final id in albumPlays.keys)
        StatsAlbum(
          id: id,
          name: albumSample[id]!.album,
          artist: albumSample[id]!.albumArtist.isNotEmpty
              ? albumSample[id]!.albumArtist
              : albumSample[id]!.artist,
          playCount: albumPlays[id]!,
          durationSec: albumDurations[id] ?? 0,
          coverArt: albumSample[id]!.coverId,
        ),
    ]..sort((a, b) {
        final cmp = b.playCount.compareTo(a.playCount);
        if (cmp != 0) return cmp;
        final durCmp = b.durationSec.compareTo(a.durationSec);
        return durCmp != 0
            ? durCmp
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    final topTracks = <StatsTrack>[
      for (final id in trackPlays.keys)
        StatsTrack(
          id: id,
          title: trackById[id]!.title,
          artist: trackById[id]!.artist.isNotEmpty
              ? trackById[id]!.artist
              : trackById[id]!.albumArtist,
          album: trackById[id]!.album,
          playCount: trackPlays[id]!,
          durationSec: trackDurations[id] ?? 0,
          coverArt: trackById[id]!.coverId,
        ),
    ]..sort((a, b) {
        final cmp = b.playCount.compareTo(a.playCount);
        if (cmp != 0) return cmp;
        final durCmp = b.durationSec.compareTo(a.durationSec);
        return durCmp != 0
            ? durCmp
            : a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });

    final topGenres = <StatsGenre>[
      for (final key in genrePlays.keys)
        StatsGenre(genre: genreDisplay[key]!, playCount: genrePlays[key]!),
    ]..sort((a, b) {
        final cmp = b.playCount.compareTo(a.playCount);
        return cmp != 0
            ? cmp
            : a.genre.toLowerCase().compareTo(b.genre.toLowerCase());
      });

    return ListeningStats(
      range: range,
      totalPlays: totalPlays,
      totalDurationSec: totalDurationSec,
      uniqueTracks: uniqueTracks.length,
      uniqueArtists: uniqueArtists.length,
      uniqueAlbums: uniqueAlbums.length,
      topArtists: topArtists.take(safeLimit).toList(growable: false),
      topAlbums: topAlbums.take(safeLimit).toList(growable: false),
      topTracks: topTracks.take(safeLimit).toList(growable: false),
      topGenres: topGenres.take(safeLimit).toList(growable: false),
    );
  }

  @override
  Future<List<ScrobbleEntry>> getScrobbles({
    int? count,
    int? offset,
    DateTime? from,
    DateTime? to,
    String? id,
  }) async {
    var events = await db.loadLocalPlayEvents(
      sinceMs: from?.millisecondsSinceEpoch,
      untilMs: to?.millisecondsSinceEpoch,
    );
    if (id != null && id.isNotEmpty) {
      events = events.where((e) => e.trackId == id).toList(growable: false);
    }
    final safeOffset = (offset != null && offset > 0) ? offset : 0;
    final safeCount = (count != null && count > 0) ? count : events.length;
    final page = _slice(events, offset: safeOffset, count: safeCount);
    if (page.isEmpty) return const <ScrobbleEntry>[];

    final rows = await db.getLocalTracksByIds([for (final e in page) e.trackId]);
    final byId = <String, LocalTrack>{for (final r in rows) r.id: r};

    return <ScrobbleEntry>[
      for (final event in page)
        ScrobbleEntry(
          mediaFileId: event.trackId,
          playedAt: DateTime.fromMillisecondsSinceEpoch(event.playedAtMs),
          rawTime: DateTime.fromMillisecondsSinceEpoch(event.playedAtMs)
              .toUtc()
              .toIso8601String(),
          username: 'local',
          client: 'Kikite',
          entry: byId[event.trackId] != null
              ? localTrackToTrack(byId[event.trackId]!)
              : null,
        ),
    ];
  }

  @override
  Future<List<NowPlayingEntry>> getNowPlaying() async =>
      const <NowPlayingEntry>[];

  // ---------------------------------------------------------------------------
  // Unsupported Server-Only Surfaces
  // ---------------------------------------------------------------------------

  @override
  Future<bool> supportsUpload() async => false;

  @override
  Future<List<Bookmark>> getBookmarks() async => const <Bookmark>[];

  @override
  Future<void> createBookmark(
    String id,
    int positionMs, {
    String? comment,
  }) async {}

  @override
  Future<void> deleteBookmark(String id) async {}

  @override
  Future<List<InternetRadioStation>> getInternetRadioStations() async =>
      const <InternetRadioStation>[];

  @override
  Future<List<PodcastChannel>> getPodcasts({
    bool includeEpisodes = true,
    String? id,
  }) async => const <PodcastChannel>[];

  @override
  Future<List<PodcastEpisode>> getNewestPodcasts({int count = 20}) async =>
      const <PodcastEpisode>[];

  @override
  Future<List<ShareInfo>> getShares() async => const <ShareInfo>[];

  @override
  Future<List<SmartPlaylist>> getSmartPlaylists() async =>
      const <SmartPlaylist>[];

  // ---------------------------------------------------------------------------
  // Internal Helpers
  // ---------------------------------------------------------------------------

  Future<List<LocalTrack>> _loadTracks({String? musicFolderId}) {
    if (musicFolderId != null && musicFolderId.isNotEmpty) {
      return db.loadLocalTracks(folderId: musicFolderId);
    }
    return db.loadLocalTracks();
  }

  Future<Map<String, String>> _loadStarredMap(String key) async {
    final raw = await db.getSetting(key);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return <String, String>{
          for (final entry in decoded.entries)
            if (entry.key != null &&
                entry.value != null &&
                entry.value.toString().isNotEmpty)
              entry.key.toString(): entry.value.toString(),
        };
      }
    } catch (_) {}
    return <String, String>{};
  }

  Future<void> _setStarredEntry(
    String key,
    String entityId,
    String? isoTimestamp,
  ) async {
    final map = await _loadStarredMap(key);
    if (isoTimestamp == null || isoTimestamp.isEmpty) {
      map.remove(entityId);
    } else {
      map[entityId] = isoTimestamp;
    }
    await db.setSetting(key, jsonEncode(map));
  }

  Future<Map<String, int>> _loadRatingsMap() async {
    final raw = await db.getSetting(_entityRatingsKey);
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final out = <String, int>{};
        for (final entry in decoded.entries) {
          final v = entry.value;
          final parsed = v is num ? v.toInt() : int.tryParse(v.toString());
          if (parsed != null && parsed > 0) {
            out[entry.key.toString()] = parsed.clamp(1, 5);
          }
        }
        return out;
      }
    } catch (_) {}
    return <String, int>{};
  }

  List<_AlbumAggregate> _buildAlbumAggregates(
    List<LocalTrack> tracks, {
    required Map<String, String> starredAlbums,
    required Map<String, int> ratings,
    bool includeSongs = false,
  }) {
    final grouped = <String, List<LocalTrack>>{};
    for (final track in tracks) {
      final albId = track.albumId.isNotEmpty
          ? track.albumId
          : localAlbumIdFor(
              track.albumArtist.isNotEmpty ? track.albumArtist : track.artist,
              track.album.isNotEmpty ? track.album : 'Unknown Album',
            );
      (grouped[albId] ??= <LocalTrack>[]).add(track);
    }

    final aggregates = <_AlbumAggregate>[];
    for (final entry in grouped.entries) {
      final albumId = entry.key;
      final group = entry.value
        ..sort((a, b) {
          final discCmp = a.discNumber.compareTo(b.discNumber);
          if (discCmp != 0) return discCmp;
          final trackCmp = a.trackNumber.compareTo(b.trackNumber);
          if (trackCmp != 0) return trackCmp;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });

      final first = group.first;
      final albumName = first.album.trim().isNotEmpty
          ? first.album.trim()
          : l10n.coreCUnknownAlbum;
      final albumArtist = first.albumArtist.trim().isNotEmpty
          ? first.albumArtist.trim()
          : (first.artist.trim().isNotEmpty
                ? first.artist.trim()
                : l10n.miscUnknownArtist);
      final artistId = first.artistId;

      var coverArt = '';
      var totalDuration = 0;
      var maxYear = 0;
      var totalPlays = 0;
      DateTime? latestPlayedAt;
      var latestAddedAt = first.addedAt;
      var latestModifiedAtMs = first.modifiedAtMs;

      final genreCounts = <String, int>{};
      final genreDisplay = <String, String>{};
      var ratedSum = 0;
      var ratedCount = 0;

      for (final t in group) {
        if (coverArt.isEmpty && t.coverId.isNotEmpty) {
          coverArt = t.coverId;
        }
        totalDuration += t.durationSec;
        if (t.year > maxYear) maxYear = t.year;
        totalPlays += t.playCount;
        if (t.lastPlayedAt != null &&
            (latestPlayedAt == null ||
                t.lastPlayedAt!.isAfter(latestPlayedAt))) {
          latestPlayedAt = t.lastPlayedAt;
        }
        if (t.addedAt.isAfter(latestAddedAt)) {
          latestAddedAt = t.addedAt;
        }
        if (t.modifiedAtMs > latestModifiedAtMs) {
          latestModifiedAtMs = t.modifiedAtMs;
        }
        final g = t.genre.trim();
        if (g.isNotEmpty) {
          final gKey = g.toLowerCase();
          genreDisplay.putIfAbsent(gKey, () => g);
          genreCounts[gKey] = (genreCounts[gKey] ?? 0) + 1;
        }
        if (t.userRating > 0) {
          ratedSum += t.userRating;
          ratedCount++;
        }
      }

      var primaryGenre = '';
      var bestGenreCount = 0;
      for (final ge in genreCounts.entries) {
        if (ge.value > bestGenreCount) {
          bestGenreCount = ge.value;
          primaryGenre = genreDisplay[ge.key]!;
        }
      }

      final explicitRating = ratings[albumId] ?? 0;
      final effectiveRating = explicitRating > 0
          ? explicitRating.toDouble()
          : (ratedCount > 0 ? ratedSum / ratedCount : 0.0);

      final album = Album(
        id: albumId,
        name: albumName,
        artist: albumArtist,
        artistId: artistId,
        artists: artistId.isNotEmpty || albumArtist.isNotEmpty
            ? <ArtistRef>[ArtistRef(id: artistId, name: albumArtist)]
            : const <ArtistRef>[],
        displayArtist: albumArtist,
        coverArt: coverArt,
        songCount: group.length,
        duration: totalDuration,
        year: maxYear,
        genre: primaryGenre,
        playCount: totalPlays,
        userRating: explicitRating > 0 ? explicitRating : effectiveRating.round(),
        starred: starredAlbums[albumId] ?? '',
        songs: includeSongs
            ? <Track>[for (final t in group) localTrackToTrack(t)]
            : const <Track>[],
      );

      aggregates.add(
        _AlbumAggregate(
          album: album,
          latestPlayedAt: latestPlayedAt,
          latestAddedAt: latestAddedAt,
          latestModifiedAtMs: latestModifiedAtMs,
          effectiveRating: effectiveRating,
          genresLower: genreCounts.keys.toSet(),
        ),
      );
    }

    return aggregates;
  }

  List<Artist> _buildArtists(
    List<LocalTrack> tracks, {
    required Map<String, String> starredAlbums,
    required Map<String, String> starredArtists,
    required Map<String, int> ratings,
    bool includeAlbums = false,
  }) {
    final grouped = <String, List<LocalTrack>>{};
    for (final track in tracks) {
      final artName = track.albumArtist.trim().isNotEmpty
          ? track.albumArtist.trim()
          : (track.artist.trim().isNotEmpty
                ? track.artist.trim()
                : 'Unknown Artist');
      final artId =
          track.artistId.isNotEmpty ? track.artistId : localArtistIdForName(artName);
      (grouped[artId] ??= <LocalTrack>[]).add(track);
    }

    final artists = <Artist>[];
    for (final entry in grouped.entries) {
      final artistId = entry.key;
      final group = entry.value;
      final first = group.first;
      final name = first.albumArtist.trim().isNotEmpty
          ? first.albumArtist.trim()
          : (first.artist.trim().isNotEmpty
                ? first.artist.trim()
                : l10n.miscUnknownArtist);

      var coverArt = '';
      final albumIds = <String>{};
      for (final t in group) {
        if (coverArt.isEmpty && t.coverId.isNotEmpty) {
          coverArt = t.coverId;
        }
        if (t.albumId.isNotEmpty) {
          albumIds.add(t.albumId);
        }
      }

      List<Album> albums = const <Album>[];
      if (includeAlbums) {
        albums = _buildAlbumAggregates(
          group,
          starredAlbums: starredAlbums,
          ratings: ratings,
        ).map((a) => a.album).toList()
          ..sort((a, b) {
            final yearCmp = b.year.compareTo(a.year);
            return yearCmp != 0
                ? yearCmp
                : a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
      }

      artists.add(
        Artist(
          id: artistId,
          name: name,
          albumCount: includeAlbums ? albums.length : albumIds.length,
          coverArt: coverArt,
          starred: starredArtists[artistId] ?? '',
          userRating: ratings[artistId],
          albums: albums,
        ),
      );
    }

    return artists;
  }

  static List<T> _slice<T>(
    List<T> items, {
    required int offset,
    required int count,
  }) {
    if (items.isEmpty || count <= 0) return <T>[];
    final start = offset < 0 ? 0 : offset;
    if (start >= items.length) return <T>[];
    final end = start + count > items.length ? items.length : start + count;
    return items.sublist(start, end);
  }

  static String _normalizeRelDir(String raw) {
    var s = raw.trim().replaceAll('\\', '/');
    while (s.startsWith('/')) {
      s = s.substring(1);
    }
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  static String _normalizePathForMatch(String path) {
    final trimmed = path.trim();
    if (trimmed.startsWith('content://')) return trimmed;
    return p.normalize(trimmed.replaceAll('\\', '/'));
  }

  static int? _parseStatsRangeSinceMs(String range) {
    final lower = range.trim().toLowerCase();
    if (lower.isEmpty || lower == 'all' || lower == 'alltime' || lower == 'all_time') {
      return null;
    }
    final now = DateTime.now();
    if (lower == '1y' || lower == 'year') {
      return now.subtract(const Duration(days: 365)).millisecondsSinceEpoch;
    }
    final daysMatch = RegExp(r'^(\d+)d$').firstMatch(lower);
    if (daysMatch != null) {
      final days = int.tryParse(daysMatch.group(1)!);
      if (days != null && days > 0) {
        return now.subtract(Duration(days: days)).millisecondsSinceEpoch;
      }
    }
    return now.subtract(const Duration(days: 30)).millisecondsSinceEpoch;
  }
}
