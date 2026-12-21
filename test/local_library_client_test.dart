import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/local_library/local_library_client.dart';
import 'package:kikite/core/local_library/local_library_index.dart';
import 'package:kikite/core/local_library/local_library_scanner.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:path/path.dart' as p;

void main() {
  late AppDatabase db;
  late Directory tempRoot;
  late Directory libraryDir;
  late Directory coverCacheDir;
  late LocalLibraryScanner scanner;
  late LocalLibraryClient client;
  late List<LocalScanProgress> progressEvents;
  var libraryChangedCount = 0;

  late String trackOnePath;
  late String trackTwoPath;
  late String coverJpgPath;
  late String trackThreePath;
  late String m3u8Path;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    tempRoot = Directory.systemTemp.createTempSync('kikite_local_lib_test_');
    libraryDir = Directory(p.join(tempRoot.path, 'Music'))..createSync();
    coverCacheDir = Directory(p.join(tempRoot.path, 'cover_cache'))
      ..createSync();
    progressEvents = <LocalScanProgress>[];
    libraryChangedCount = 0;

    // Artist A / Album X with folder cover.jpg and sidecar .lrc
    final albumXDir = Directory(p.join(libraryDir.path, 'Artist A', 'Album X'))
      ..createSync(recursive: true);
    trackOnePath = p.join(albumXDir.path, '01 - Track One.mp3');
    trackTwoPath = p.join(albumXDir.path, '02 - Track Two.flac');
    coverJpgPath = p.join(albumXDir.path, 'cover.jpg');

    // Plain dummy MP3 -> exercises filename/folder fallback + folder cover.jpg.
    File(trackOnePath).writeAsBytesSync(<int>[0x00, 0x01, 0x02, 0x03]);
    File(coverJpgPath).writeAsBytesSync(<int>[0xFF, 0xD8, 0xFF, 0xE0, 0x00]);
    File(p.join(albumXDir.path, '01 - Track One.lrc')).writeAsStringSync(
      '[00:01.00] Hello local world\n'
      '[00:05.50] Second lyric line\n',
    );

    // Valid minimal FLAC with Vorbis tags (genre, year, duration) and no
    // embedded cover so it also picks up folder cover.jpg.
    File(trackTwoPath).writeAsBytesSync(
      _buildMinimalFlac(
        sampleRate: 44100,
        bitsPerSample: 16,
        totalSamples: 44100 * 180,
        comments: const <String, String>{
          'TITLE': 'Track Two',
          'ARTIST': 'Artist A',
          'ALBUMARTIST': 'Artist A',
          'ALBUM': 'Album X',
          'GENRE': 'Electronic',
          'DATE': '2022',
          'TRACKNUMBER': '2',
          'DISCNUMBER': '1',
        },
      ),
    );

    // Artist B / Album Y with embedded PNG cover and different genre/year.
    final albumYDir = Directory(p.join(libraryDir.path, 'Artist B', 'Album Y'))
      ..createSync(recursive: true);
    trackThreePath = p.join(albumYDir.path, '01 - Ambient Drift.flac');
    final fakePng = Uint8List.fromList(<int>[
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x01, 0x02, 0x03,
    ]);
    File(trackThreePath).writeAsBytesSync(
      _buildMinimalFlac(
        sampleRate: 48000,
        bitsPerSample: 24,
        totalSamples: 48000 * 240,
        comments: const <String, String>{
          'TITLE': 'Ambient Drift',
          'ARTIST': 'Artist B',
          'ALBUMARTIST': 'Artist B',
          'ALBUM': 'Album Y',
          'GENRE': 'Ambient',
          'DATE': '2019',
          'TRACKNUMBER': '1',
          'DISCNUMBER': '1',
        },
        pictureBytes: fakePng,
        pictureMime: 'image/png',
      ),
    );

    // Hidden dot-folder that MUST be skipped by the scanner.
    final hiddenDir = Directory(p.join(libraryDir.path, '.hidden'))
      ..createSync(recursive: true);
    File(p.join(hiddenDir.path, '01 - Secret.mp3')).writeAsBytesSync(<int>[1, 2]);

    // Playlist file referencing relative tracks.
    m3u8Path = p.join(tempRoot.path, 'favorites.m3u8');
    File(m3u8Path).writeAsStringSync(
      '#EXTM3U\n'
      '#PLAYLIST:Road Trip Mix\n'
      '#EXTINF:180,Artist A - Track Two\n'
      'Music/Artist A/Album X/02 - Track Two.flac\n'
      '#EXTINF:240,Artist B - Ambient Drift\n'
      'Music/Artist B/Album Y/01 - Ambient Drift.flac\n'
      'Music/does_not_exist.mp3\n',
    );

    scanner = LocalLibraryScanner(
      db,
      coverCacheDirPath: coverCacheDir.path,
      onProgress: progressEvents.add,
      onLibraryChanged: () => libraryChangedCount++,
    );
    client = LocalLibraryClient(
      server: ServerConfig.localProfile(),
      db: db,
      scanner: scanner,
    );
  });

  tearDown(() async {
    client.close();
    await db.close();
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  test('addFolder, scanAll, incremental rescan, user state preservation, and deletion', () async {
    final folder = await scanner.addFolder(libraryDir.path, name: 'My Music');
    expect(folder.id, startsWith('lf_'));
    expect(folder.id, localFolderIdForPath(libraryDir.path));
    expect(folder.name, 'My Music');
    expect(folder.enabled, isTrue);

    // First scan discovers 3 tracks and skips `.hidden/01 - Secret.mp3`.
    final first = await scanner.scanAll();
    expect(first.scanning, isFalse);
    expect(first.error, isNull);
    expect(first.totalFiles, 3);
    expect(first.processedFiles, 3);
    expect(first.addedOrUpdated, 3);
    expect(first.removed, 0);
    expect(progressEvents.first.scanning, isTrue);
    expect(progressEvents.last.scanning, isFalse);
    expect(libraryChangedCount, greaterThanOrEqualTo(2));

    final tracks = await db.loadLocalTracks();
    expect(tracks, hasLength(3));

    final t1Id = localTrackIdForPath(trackOnePath);
    final t2Id = localTrackIdForPath(trackTwoPath);
    final t3Id = localTrackIdForPath(trackThreePath);

    final t1 = await db.getLocalTrack(t1Id);
    final t2 = await db.getLocalTrack(t2Id);
    final t3 = await db.getLocalTrack(t3Id);
    expect(t1, isNotNull);
    expect(t2, isNotNull);
    expect(t3, isNotNull);

    expect(t1!.title, 'Track One');
    expect(t1.artist, 'Artist A');
    expect(t1.album, 'Album X');
    expect(t1.coverPath, coverJpgPath);
    expect(t1.coverId, localCoverIdForPath(coverJpgPath));

    expect(t2!.title, 'Track Two');
    expect(t2.genre, 'Electronic');
    expect(t2.year, 2022);
    expect(t2.durationSec, 180);
    expect(t2.coverPath, coverJpgPath);

    // Track 3 uses cached embedded PNG cover in coverCacheDir.
    expect(t3!.coverId, startsWith('lc_'));
    expect(t3.coverPath, isNotNull);
    expect(p.dirname(t3.coverPath!), coverCacheDir.path);
    expect(t3.coverPath!, endsWith('.png'));
    expect(File(t3.coverPath!).existsSync(), isTrue);

    // Mutate user state (star, rating, playCount) before second scan.
    await client.star(id: t1Id);
    await client.setRating(t1Id, 5);
    await client.scrobble(id: t1Id, submission: true);
    await client.scrobble(id: t1Id, submission: true);

    // Second incremental scan skips all 3 unchanged files!
    final second = await scanner.scanAll();
    expect(second.totalFiles, 3);
    expect(second.processedFiles, 3);
    expect(second.addedOrUpdated, 0);
    expect(second.removed, 0);

    // Force rescan re-parses all 3 files while preserving starred/rating/playCount!
    final forced = await scanner.scanAll(forceRescan: true);
    expect(forced.addedOrUpdated, 3);

    final t1After = await db.getLocalTrack(t1Id);
    expect(t1After!.starred, isTrue);
    expect(t1After.userRating, 5);
    expect(t1After.playCount, 2);
    expect(t1After.lastPlayedAt, isNotNull);

    // Deleting a file on disk removes it on the next scan.
    File(trackThreePath).deleteSync();
    final third = await scanner.scanAll();
    expect(third.totalFiles, 2);
    expect(third.removed, 1);
    expect(await db.getLocalTrack(t3Id), isNull);

    // Concurrent scanAll calls coalesce onto the same in-flight future, and
    // scanFolder targets a single folder.
    final concurrentA = scanner.scanAll();
    final concurrentB = scanner.scanAll();
    expect(identical(concurrentA, concurrentB), isTrue);
    final concurrentRes = await concurrentA;
    expect(concurrentRes.totalFiles, 2);

    final singleFolderRes = await scanner.scanFolder(folder);
    expect(singleFolderRes.totalFiles, 2);
    expect(singleFolderRes.addedOrUpdated, 0);

    // Disabling folder hides its tracks from enabled queries; removing deletes it.
    await scanner.setFolderEnabled(folder.id, false);
    expect(await db.loadLocalTracks(), isEmpty);
    await scanner.setFolderEnabled(folder.id, true);
    expect(await db.loadLocalTracks(), hasLength(2));

    await scanner.removeFolder(folder.id);
    expect(await db.loadLocalFolders(), isEmpty);
    expect(await db.loadLocalTracks(includeDisabledFolders: true), isEmpty);
  });

  test('LocalLibraryIndex performs synchronous path, metadata, and cover lookups', () async {
    await scanner.addFolder(libraryDir.path, name: 'Music');
    await scanner.scanAll();

    final tracks = await db.loadLocalTracks();
    final folders = await db.loadLocalFolders();
    final index = LocalLibraryIndex.fromRows(tracks, folders);

    expect(index.folderCount, 1);
    expect(index.trackCount, 3);
    expect(index.tracksById, hasLength(3));
    expect(index.coverPathsById, hasLength(2));

    final t1Id = localTrackIdForPath(trackOnePath);
    final t1 = index.tracksById[t1Id]!;

    expect(index.localAudioPath(t1Id), trackOnePath);
    expect(index.localAudioPath('nonexistent'), isNull);

    final meta = index.localTrackMetadata(t1Id);
    expect(meta, isNotNull);
    expect(meta!.title, 'Track One');
    expect(meta.artist, 'Artist A');
    expect(meta.album, 'Album X');
    expect(meta.path, trackOnePath);

    // Lookup by coverId, trackId, albumId, al-<albumId>, artistId, ar-<artistId>.
    expect(index.localCoverPathFor(t1.coverId), coverJpgPath);
    expect(index.localCoverPathFor(t1Id), coverJpgPath);
    expect(index.localCoverPathFor(t1.albumId), coverJpgPath);
    expect(index.localCoverPathFor('al-${t1.albumId}'), coverJpgPath);
    expect(index.localCoverPathFor(t1.artistId), coverJpgPath);
    expect(index.localCoverPathFor('ar-${t1.artistId}'), coverJpgPath);
    expect(index.localCoverPathFor('missing'), isNull);
  });

  test('LocalLibraryClient implements Subsonic browsing, search, playlists, stars, stats, lyrics, call(), and M3U', () async {
    final folder = await scanner.addFolder(libraryDir.path, name: 'Local Music');
    await scanner.scanAll();

    final t1Id = localTrackIdForPath(trackOnePath);
    final t2Id = localTrackIdForPath(trackTwoPath);
    final t3Id = localTrackIdForPath(trackThreePath);

    // Status & probe & scan
    expect(await client.ping(), isTrue);
    final probe = await client.probeServer();
    expect(probe.serverType, 'local');
    expect(probe.openSubsonic, isTrue);

    final scanStatus = await client.getScanStatus();
    expect(scanStatus.scanning, isFalse);
    expect(scanStatus.count, 3);
    expect(scanStatus.folderCount, 1);
    expect(scanStatus.lastScan, isNotEmpty);

    final rescanned = await client.startScan();
    expect(rescanned.count, 3);

    // Unsupported surfaces return clean defaults with zero HTTP calls.
    expect(await client.supportsUpload(), isFalse);
    expect(await client.getBookmarks(), isEmpty);
    expect(await client.getInternetRadioStations(), isEmpty);
    expect(await client.getPodcasts(), isEmpty);
    expect(await client.getNewestPodcasts(), isEmpty);
    expect(await client.getShares(), isEmpty);
    expect(await client.getNowPlaying(), isEmpty);
    expect(await client.getPlayQueue(), isNull);
    expect(await client.getPlayQueueByIndex(), isNull);
    await client.savePlayQueue(trackIds: [t1Id], currentTrackId: t1Id);
    await client.savePlayQueueByIndex(trackIds: [t1Id], currentIndex: 0);
    await client.reportPlayback(mediaId: t1Id, state: 'playing', positionMs: 1000);

    // Artists & Albums & Songs
    final artists = await client.getArtists();
    expect(artists.map((a) => a.name), ['Artist A', 'Artist B']);

    final artistA = await client.getArtist(artists.first.id);
    expect(artistA.name, 'Artist A');
    expect(artistA.albumCount, 1);
    expect(artistA.albums.single.name, 'Album X');

    final albumXId = artistA.albums.single.id;
    final albumX = await client.getAlbum(albumXId);
    expect(albumX.name, 'Album X');
    expect(albumX.songCount, 2);
    expect(albumX.songs.map((s) => s.title), ['Track One', 'Track Two']);

    final song2 = await client.getSong(t2Id);
    expect(song2.title, 'Track Two');
    expect(song2.duration, 180);

    expect(await client.getTopSongs('Artist A'), hasLength(2));
    expect(await client.getRandomSongs(size: 2), hasLength(2));
    expect(await client.getSimilarSongs2(t1Id, count: 5), hasLength(2));

    // Genres
    final genres = await client.getGenres();
    expect(genres.map((g) => g.value), containsAll(['Electronic', 'Ambient']));
    final electronicSongs = await client.getSongsByGenre('electronic');
    expect(electronicSongs.single.id, t2Id);

    // Music folders & directory browsing
    final musicFolders = await client.getMusicFolders();
    expect(musicFolders.single.id, folder.id);
    expect(musicFolders.single.name, 'Local Music');

    final rootDir = await client.getMusicDirectory(folder.id);
    expect(rootDir.folders.map((f) => f.title), ['Artist A', 'Artist B']);
    final artistADirId = rootDir.folders.first.id;
    expect(artistADirId, 'ld_${folder.id}::Artist A');

    final artistADir = await client.getMusicDirectory(artistADirId);
    expect(artistADir.parent, folder.id);
    expect(artistADir.folders.single.title, 'Album X');

    final albumXDir = await client.getMusicDirectory(artistADir.folders.single.id);
    expect(albumXDir.parent, artistADirId);
    expect(albumXDir.tracks.map((t) => t.title), ['Track One', 'Track Two']);

    final indexes = await client.getIndexes();
    expect(indexes.folders.map((f) => f.title), ['Artist A', 'Artist B']);

    // Search3
    final search = await client.search3('Ambient');
    expect(search.songs.single.id, t3Id);
    expect(search.albums.single.name, 'Album Y');

    // Stars & Ratings (track, album, artist)
    await client.star(id: t1Id, albumId: albumXId, artistId: artistA.id);
    await client.setRating(t2Id, 4);
    await client.setRating(albumXId, 5);

    final starred = await client.getStarred2();
    expect(starred.songs.map((s) => s.id), [t1Id]);
    expect(starred.albums.map((a) => a.id), [albumXId]);
    expect(starred.artists.map((a) => a.id), [artistA.id]);

    final ratedTrack = await client.getSong(t2Id);
    expect(ratedTrack.userRating, 4);

    // Scrobble, Stats, Scrobbles
    await client.scrobble(id: t2Id, submission: false); // now-playing no-op
    expect(await client.getScrobbles(), isEmpty);

    final playedAt1 = DateTime.now().subtract(const Duration(minutes: 10));
    final playedAt2 = DateTime.now().subtract(const Duration(minutes: 2));
    await client.scrobble(
      id: t2Id,
      submission: true,
      timeMs: playedAt1.millisecondsSinceEpoch,
    );
    await client.scrobble(
      id: t3Id,
      submission: true,
      timeMs: playedAt2.millisecondsSinceEpoch,
    );
    await client.scrobble(
      id: t2Id,
      submission: true,
      timeMs: playedAt2.millisecondsSinceEpoch + 1000,
    );

    final scrobbles = await client.getScrobbles(count: 10);
    expect(scrobbles, hasLength(3));
    expect(scrobbles.first.mediaFileId, t2Id);
    expect(scrobbles.first.entry?.title, 'Track Two');

    final stats = await client.getStats(range: '30d', limit: 5);
    expect(stats.totalPlays, 3);
    expect(stats.totalDurationSec, 180 + 240 + 180);
    expect(stats.uniqueTracks, 2);
    expect(stats.uniqueArtists, 2);
    expect(stats.uniqueAlbums, 2);
    expect(stats.topTracks.first.id, t2Id);
    expect(stats.topTracks.first.playCount, 2);
    expect(stats.topGenres.first.genre, 'Electronic');

    // getAlbumList2 across all sort types
    expect((await client.getAlbumList2(type: 'alphabeticalByName')).map((a) => a.name), ['Album X', 'Album Y']);
    expect((await client.getAlbumList2(type: 'alphabeticalByArtist')).map((a) => a.artist), ['Artist A', 'Artist B']);
    expect((await client.getAlbumList2(type: 'newest')), hasLength(2));
    expect((await client.getAlbumList2(type: 'random')), hasLength(2));
    expect((await client.getAlbumList2(type: 'recent')).first.name, 'Album X');
    expect((await client.getAlbumList2(type: 'frequent')).first.name, 'Album X');
    expect((await client.getAlbumList2(type: 'starred')).single.id, albumXId);
    expect((await client.getAlbumList2(type: 'highest')).first.id, albumXId);
    expect((await client.getAlbumList2(type: 'byGenre', genre: 'Ambient')).single.name, 'Album Y');
    expect(
      (await client.getAlbumList2(type: 'byYear', fromYear: 2020, toYear: 2025)).single.name,
      'Album X',
    );
    expect(
      (await client.getAlbumList2(type: 'byYear', fromYear: 2025, toYear: 2018)).map((a) => a.year),
      [2022, 2019],
    );

    // Unstar removes items cleanly.
    await client.unstar(id: t1Id, albumId: albumXId, artistId: artistA.id);
    final afterUnstar = await client.getStarred2();
    expect(afterUnstar.isEmpty, isTrue);

    // Lyrics from sidecar .lrc
    final lyrics = await client.getLyricsBySongId(t1Id);
    expect(lyrics, hasLength(1));
    expect(lyrics.first.synced, isTrue);
    expect(lyrics.first.lines.map((l) => l.value), [
      'Hello local world',
      'Second lyric line',
    ]);

    final legacyLyrics = await client.getLyrics(artist: 'Artist A', title: 'Track One');
    expect(legacyLyrics, hasLength(1));

    // Playlists CRUD
    final createdPl = await client.createPlaylist(
      name: 'My Local List',
      songIds: [t1Id, t2Id],
    );
    expect(createdPl, isNotNull);
    expect(createdPl!.songCount, 2);
    expect(createdPl.entries.map((t) => t.id), [t1Id, t2Id]);

    await client.updatePlaylist(
      playlistId: createdPl.id,
      name: 'Renamed List',
      comment: 'Updated comment',
      songIndexesToRemove: [0],
      songIdsToAdd: [t3Id],
    );
    final updatedPl = await client.getPlaylist(createdPl.id);
    expect(updatedPl.name, 'Renamed List');
    expect(updatedPl.comment, 'Updated comment');
    expect(updatedPl.entries.map((t) => t.id), [t2Id, t3Id]);

    final allPlaylists = await client.getPlaylists();
    expect(allPlaylists.single.id, createdPl.id);
    expect(allPlaylists.single.songCount, 2);

    await client.deletePlaylist(createdPl.id);
    expect(await client.getPlaylists(), isEmpty);

    // Direct call() endpoints (zero HTTP)
    final genresEnv = await client.call('getGenres');
    final rawGenres = (genresEnv['genres'] as Map<String, dynamic>)['genre'] as List<dynamic>;
    expect(rawGenres, hasLength(2));

    final searchEnv = await client.call(
      'search3',
      params: {'query': 'Track', 'songCount': '10'},
    );
    final searchRes = SearchResult.fromJson(
      searchEnv['searchResult3'] as Map<String, dynamic>,
    );
    expect(searchRes.songs, hasLength(2));

    final randomEnv = await client.call(
      'getRandomSongs',
      params: {'size': '5', 'genre': 'Ambient', 'fromYear': '2018', 'toYear': '2020'},
    );
    final randomSongs =
        ((randomEnv['randomSongs'] as Map<String, dynamic>)['song'] as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList();
    expect(randomSongs.single.id, t3Id);

    final songEnv = await client.call('getSong', params: {'id': t1Id});
    expect(Track.fromJson(songEnv['song'] as Map<String, dynamic>).id, t1Id);

    await client.call('setRating', params: {'id': t1Id, 'rating': '3'});
    expect((await client.getSong(t1Id)).userRating, 3);

    expect(
      () => client.call('unsupportedEndpoint'),
      throwsA(isA<SubsonicException>()),
    );

    // M3U import & export
    final imported = await client.importM3uFile(m3u8Path);
    expect(imported.name, 'Road Trip Mix');
    expect(imported.entries.map((t) => t.id), [t2Id, t3Id]);

    final exportedM3u8 = await client.exportPlaylistAsM3u8(imported.id);
    expect(exportedM3u8, contains('#EXTM3U'));
    expect(exportedM3u8, contains('#PLAYLIST:Road Trip Mix'));
    expect(exportedM3u8, contains(trackTwoPath));
    expect(exportedM3u8, contains(trackThreePath));
  });
}

// ---------------------------------------------------------------------------
// Synthetic minimal FLAC builder for metadata & embedded cover tests
// ---------------------------------------------------------------------------

Uint8List _buildMinimalFlac({
  required int sampleRate,
  required int bitsPerSample,
  required int totalSamples,
  required Map<String, String> comments,
  Uint8List? pictureBytes,
  String pictureMime = 'image/png',
}) {
  final out = BytesBuilder();
  out.add(ascii.encode('fLaC'));

  final streamInfo = Uint8List(34);
  streamInfo[0] = 0x10;
  streamInfo[2] = 0x10;
  const channelsMinus1 = 1;
  final bpsMinus1 = bitsPerSample - 1;
  streamInfo[10] = (sampleRate >> 12) & 0xFF;
  streamInfo[11] = (sampleRate >> 4) & 0xFF;
  streamInfo[12] =
      ((sampleRate & 0x0F) << 4) |
      ((channelsMinus1 & 0x07) << 1) |
      ((bpsMinus1 >> 4) & 0x01);
  streamInfo[13] = ((bpsMinus1 & 0x0F) << 4) | ((totalSamples >> 32) & 0x0F);
  streamInfo[14] = (totalSamples >> 24) & 0xFF;
  streamInfo[15] = (totalSamples >> 16) & 0xFF;
  streamInfo[16] = (totalSamples >> 8) & 0xFF;
  streamInfo[17] = totalSamples & 0xFF;
  _addFlacBlock(out, type: 0, isLast: false, payload: streamInfo);

  final vc = BytesBuilder();
  final vendor = utf8.encode('kikite-test');
  vc.add(_uint32LE(vendor.length));
  vc.add(vendor);
  vc.add(_uint32LE(comments.length));
  for (final entry in comments.entries) {
    final kv = utf8.encode('${entry.key}=${entry.value}');
    vc.add(_uint32LE(kv.length));
    vc.add(kv);
  }
  final hasPicture = pictureBytes != null && pictureBytes.isNotEmpty;
  _addFlacBlock(out, type: 4, isLast: !hasPicture, payload: vc.toBytes());

  if (hasPicture) {
    final pic = BytesBuilder();
    final mimeBytes = ascii.encode(pictureMime);
    pic.add(_uint32BE(3)); // coverFront
    pic.add(_uint32BE(mimeBytes.length));
    pic.add(mimeBytes);
    pic.add(_uint32BE(0)); // description length
    pic.add(_uint32BE(1)); // width
    pic.add(_uint32BE(1)); // height
    pic.add(_uint32BE(24)); // depth
    pic.add(_uint32BE(0)); // colors
    pic.add(_uint32BE(pictureBytes.length));
    pic.add(pictureBytes);
    _addFlacBlock(out, type: 6, isLast: true, payload: pic.toBytes());
  }

  return out.toBytes();
}

void _addFlacBlock(
  BytesBuilder out, {
  required int type,
  required bool isLast,
  required Uint8List payload,
}) {
  final headerByte = (isLast ? 0x80 : 0x00) | (type & 0x7F);
  final len = payload.length;
  out.add(<int>[
    headerByte,
    (len >> 16) & 0xFF,
    (len >> 8) & 0xFF,
    len & 0xFF,
  ]);
  out.add(payload);
}

Uint8List _uint32LE(int value) {
  final b = ByteData(4)..setUint32(0, value, Endian.little);
  return b.buffer.asUint8List();
}

Uint8List _uint32BE(int value) {
  final b = ByteData(4)..setUint32(0, value, Endian.big);
  return b.buffer.asUint8List();
}
