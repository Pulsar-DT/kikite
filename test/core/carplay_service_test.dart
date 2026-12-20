import 'dart:async';

import 'package:flutter_carplay/flutter_carplay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/mix/mix_engine.dart';
import 'package:kikite/core/mobile/carplay_service.dart';

const _onzokuServer = ServerConfig(
  id: 'srv-1',
  name: 'Onzoku Home',
  baseUrl: 'https://music.example.com',
  authMode: AuthMode.apiKey,
  credential: 'secret-key',
  onzokuVersion: '1',
);

const _classicServer = ServerConfig(
  id: 'srv-2',
  name: 'Classic Subsonic',
  baseUrl: 'https://classic.example.com',
  authMode: AuthMode.token,
  username: 'alice',
  credential: 'pw',
);

class _FakeSubsonicClient extends SubsonicClient {
  _FakeSubsonicClient(super.server);

  List<Album> recentAlbums = const [];
  List<Album> allAlbums = const [];
  List<Artist> artists = const [];
  List<Playlist> playlists = const [];
  Map<String, Album> albumDetails = const {};
  Map<String, Playlist> playlistDetails = const {};
  Map<String, Artist> artistDetails = const {};
  List<QuickPick> quickPicks = const [];
  bool throwOnQuickPicks = false;
  List<Track> randomSongs = const [];
  SearchResult starredResult = const SearchResult();
  SearchResult searchResult = const SearchResult();
  List<Track> similarSongs = const [];
  List<Track> topSongs = const [];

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
    if (type == 'recent') return recentAlbums.take(size).toList();
    return allAlbums.take(size).toList();
  }

  @override
  Future<Album> getAlbum(String id) async {
    final found = albumDetails[id];
    if (found == null) {
      throw const SubsonicException(code: 70, message: 'Album not found');
    }
    return found;
  }

  @override
  Future<List<Artist>> getArtists({String? musicFolderId}) async => artists;

  @override
  Future<Artist> getArtist(String id) async {
    final found = artistDetails[id];
    if (found == null) {
      throw const SubsonicException(code: 70, message: 'Artist not found');
    }
    return found;
  }

  @override
  Future<List<Playlist>> getPlaylists() async => playlists;

  @override
  Future<Playlist> getPlaylist(String id) async {
    final found = playlistDetails[id];
    if (found == null) {
      throw const SubsonicException(code: 70, message: 'Playlist not found');
    }
    return found;
  }

  @override
  Future<List<QuickPick>> getOnzokuQuickPicks({bool refresh = false}) async {
    if (throwOnQuickPicks) {
      throw const SubsonicException(code: 0, message: 'Unavailable');
    }
    return quickPicks;
  }

  @override
  Future<List<Track>> getRandomSongs({
    int size = 40,
    String? genre,
    String? musicFolderId,
  }) async => randomSongs.take(size).toList();

  @override
  Future<SearchResult> getStarred2() async => starredResult;

  @override
  Future<SearchResult> search3(
    String query, {
    int artistCount = 20,
    int albumCount = 20,
    int songCount = 30,
    String? musicFolderId,
  }) async => searchResult;

  @override
  Future<List<Track>> getSimilarSongs2(String id, {int count = 30}) async =>
      similarSongs.take(count).toList();

  @override
  Future<List<Track>> getTopSongs(String artistName, {int count = 10}) async =>
      topSongs.take(count).toList();
}

class _FakeDownloadManager implements DownloadManager {
  _FakeDownloadManager(this._state);

  final DownloadsState _state;

  @override
  DownloadsState get state => _state;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OfflineTrackEntry _offlineTrack(Track track) => OfflineTrackEntry(
  track: track,
  status: DownloadTaskStatus.completed,
  localPath: '/tmp/${track.id}.flac',
  coverPath: null,
  lyricsJson: null,
  qualityPreset: 'max',
  format: 'flac',
  bitRate: 1411,
  fileBytes: 1024,
  bytesReceived: 1024,
  totalBytes: 1024,
  addedAt: DateTime(2026, 1, 1),
  lastPlayedAt: DateTime(2026, 1, 1),
);

void main() {
  late _FakeSubsonicClient client;
  late _FakeDownloadManager downloads;
  late bool offline;
  late ServerConfig server;
  late List<({List<Track> tracks, int startIndex, bool shuffle})> playCalls;
  late List<Track> favoriteCalls;
  late int shuffleToggleCalls;
  late List<Track> similarMixCalls;

  CarPlayService createService({
    bool useCustomSimilarMix = false,
    Stream<PlaybackState>? playbackStream,
  }) {
    return CarPlayService(
      getClient: () => client,
      getServer: () => server,
      getDownloads: () => downloads,
      playTracks: (tracks, {int startIndex = 0, bool shuffle = false}) async {
        playCalls.add((tracks: tracks, startIndex: startIndex, shuffle: shuffle));
      },
      onToggleFavorite: (track) async {
        favoriteCalls.add(track);
      },
      onToggleShuffle: () async {
        shuffleToggleCalls++;
      },
      onStartSimilarMix: useCustomSimilarMix
          ? (track) async {
              similarMixCalls.add(track);
            }
          : null,
      isOffline: () => offline,
      playbackStateStream: playbackStream,
    );
  }

  setUp(() {
    server = _onzokuServer;
    offline = false;
    playCalls = [];
    favoriteCalls = [];
    shuffleToggleCalls = 0;
    similarMixCalls = [];

    client = _FakeSubsonicClient(server)
      ..recentAlbums = const [
        Album(id: 'al-1', name: 'Midnight City', artist: 'M83', artistId: 'ar-1'),
      ]
      ..allAlbums = [
        for (var i = 0; i < 120; i++)
          Album(id: 'al-$i', name: 'Album $i', artist: 'Artist $i'),
      ]
      ..artists = const [
        Artist(id: 'ar-1', name: 'M83', albumCount: 3),
        Artist(id: 'ar-2', name: 'Tycho', albumCount: 2),
      ]
      ..playlists = const [
        Playlist(id: 'pl-1', name: 'Night Drive', songCount: 2),
      ]
      ..albumDetails = const {
        'al-1': Album(
          id: 'al-1',
          name: 'Midnight City',
          artist: 'M83',
          songs: [
            Track(id: 't-1', title: 'Intro', artist: 'M83', album: 'Midnight City', albumId: 'al-1'),
            Track(id: 't-2', title: 'Midnight City', artist: 'M83', album: 'Midnight City', albumId: 'al-1'),
            Track(id: 't-3', title: 'Reunion', artist: 'M83', album: 'Midnight City', albumId: 'al-1'),
          ],
        ),
      }
      ..playlistDetails = const {
        'pl-1': Playlist(
          id: 'pl-1',
          name: 'Night Drive',
          entries: [
            Track(id: 't-10', title: 'Nightcall', artist: 'Kavinsky'),
            Track(id: 't-11', title: 'A Real Hero', artist: 'College'),
          ],
        ),
      }
      ..quickPicks = const [
        QuickPick(
          id: 'qp-1',
          title: 'Morning Focus',
          subtitle: 'Ambient & Synth',
          seedTrack: Track(id: 'qp-t1', title: 'Awake', artist: 'Tycho'),
          collageCoverIds: ['c1'],
          heuristicPool: [
            Track(id: 'qp-t1', title: 'Awake', artist: 'Tycho'),
            Track(id: 'qp-t2', title: 'Dive', artist: 'Tycho'),
          ],
        ),
      ]
      ..randomSongs = const [
        Track(id: 'rnd-1', title: 'Random One', artist: 'Artist A'),
        Track(id: 'rnd-2', title: 'Random Two', artist: 'Artist B'),
      ]
      ..starredResult = const SearchResult(
        songs: [
          Track(id: 'star-1', title: 'Favorite Song', artist: 'M83', starred: '2026-01-01'),
        ],
      )
      ..similarSongs = const [
        Track(id: 'sim-1', title: 'Similar Song 1', artist: 'Washed Out'),
        Track(id: 'sim-2', title: 'Similar Song 2', artist: 'Neon Indian'),
      ]
      ..searchResult = const SearchResult(
        songs: [
          Track(id: 's-1', title: 'Midnight City', artist: 'M83', album: 'Hurry Up'),
        ],
        albums: [
          Album(id: 'al-1', name: 'Midnight City', artist: 'M83'),
        ],
      );

    final dlTrack1 = const Track(
      id: 'dl-1',
      title: 'Offline Song 1',
      artist: 'Tycho',
      artistId: 'ar-2',
      album: 'Awake',
      albumId: 'al-dl-1',
      starred: '2026-01-01',
    );
    final dlTrack2 = const Track(
      id: 'dl-2',
      title: 'Offline Song 2',
      artist: 'Tycho',
      artistId: 'ar-2',
      album: 'Awake',
      albumId: 'al-dl-1',
    );

    downloads = _FakeDownloadManager(
      DownloadsState(
        serverId: 'srv-1',
        tracks: {
          dlTrack1.id: _offlineTrack(dlTrack1),
          dlTrack2.id: _offlineTrack(dlTrack2),
        },
        containers: [
          OfflineContainerEntry(
            type: 'album',
            id: 'al-dl-1',
            title: 'Awake',
            subtitle: 'Tycho',
            coverId: 'al-dl-1',
            trackIds: const ['dl-1', 'dl-2'],
            addedAt: DateTime(2026, 1, 2),
          ),
          OfflineContainerEntry(
            type: 'playlist',
            id: 'pl-dl-1',
            title: 'Commute Offline',
            subtitle: '',
            coverId: 'pl-dl-1',
            trackIds: const ['dl-1'],
            addedAt: DateTime(2026, 1, 2),
          ),
        ],
      ),
    );
  });

  group('lifecycle', () {
    test('init() safely no-ops on non-iOS platforms and dispose() is safe', () {
      final service = createService();
      service.init();
      expect(service.isInitialized, isFalse);
      expect(service.isConnected, isFalse);

      service.dispose();
      service.dispose(); // idempotent
      expect(service.isInitialized, isFalse);
    });
  });

  group('root tab data (For You, Albums, Artists, Playlists)', () {
    test('online mode builds Kikite For You quick actions and caps albums at 100', () async {
      final service = createService();
      final data = await service.buildRootTabData();

      expect(data.isOffline, isFalse);
      expect(
        data.quickActions.map((a) => a.kind).toList(),
        equals([
          CarPlayQuickActionKind.quickPicks,
          CarPlayQuickActionKind.starred,
          CarPlayQuickActionKind.shuffleAll,
          CarPlayQuickActionKind.downloads,
        ]),
      );
      expect(data.quickActions.first.subtitle, contains('Onzoku'));
      expect(data.quickActions.last.subtitle, contains('2 tracks'));
      expect(data.recentAlbums, hasLength(1));
      expect(data.albums, hasLength(CarPlayService.maxItems));
      expect(data.artists, hasLength(2));
      expect(data.playlists, hasLength(1));
    });

    test('offline mode leads For You with Shuffle Downloads and uses DownloadManager', () async {
      offline = true;
      final service = createService();
      final data = await service.buildRootTabData();

      expect(data.isOffline, isTrue);
      expect(
        data.quickActions.map((a) => a.kind).toList(),
        equals([
          CarPlayQuickActionKind.shuffleDownloads,
          CarPlayQuickActionKind.downloads,
        ]),
      );
      expect(data.recentAlbums.map((a) => a.id), equals(['al-dl-1']));
      expect(data.albums.map((a) => a.name), equals(['Awake']));
      expect(data.artists.map((a) => a.name), equals(['Tycho']));
      expect(data.playlists.map((p) => p.name), equals(['Commute Offline']));
    });
  });

  group('Kikite For You quick actions', () {
    test('playQuickPicks uses Onzoku getOnzokuQuickPicks when available', () async {
      final service = createService();
      final started = await service.playQuickPicks();

      expect(started, isTrue);
      expect(playCalls, hasLength(1));
      expect(
        playCalls.single.tracks.map((t) => t.id),
        equals(['qp-t1', 'qp-t2']),
      );
      expect(playCalls.single.startIndex, equals(0));
      expect(playCalls.single.shuffle, isFalse);
    });

    test('playQuickPicks falls back to getRandomSongs on non-Onzoku server or error', () async {
      server = _classicServer;
      client = _FakeSubsonicClient(server)
        ..randomSongs = const [
          Track(id: 'rnd-1', title: 'Random One', artist: 'Artist A'),
        ];

      final service = createService();
      final started = await service.playQuickPicks();

      expect(started, isTrue);
      expect(playCalls.single.tracks.map((t) => t.id), equals(['rnd-1']));
    });

    test('playStarredTracks plays starred songs online and offline', () async {
      final service = createService();
      expect(await service.playStarredTracks(), isTrue);
      expect(playCalls.last.tracks.map((t) => t.id), equals(['star-1']));

      offline = true;
      expect(await service.playStarredTracks(), isTrue);
      expect(playCalls.last.tracks.map((t) => t.id), equals(['dl-1']));
    });

    test('playShuffleAll shuffles random songs online and downloaded tracks offline', () async {
      final service = createService();
      expect(await service.playShuffleAll(), isTrue);
      expect(playCalls.last.shuffle, isTrue);
      expect(playCalls.last.tracks.map((t) => t.id), equals(['rnd-1', 'rnd-2']));

      offline = true;
      expect(await service.playShuffleAll(), isTrue);
      expect(playCalls.last.shuffle, isTrue);
      expect(playCalls.last.tracks.map((t) => t.id), equals(['dl-1', 'dl-2']));
    });

    test('loadDownloadedTracks returns completed offline tracks even when online', () {
      final service = createService();
      expect(offline, isFalse);
      final dl = service.loadDownloadedTracks();
      expect(dl.map((t) => t.id), equals(['dl-1', 'dl-2']));
    });
  });

  group('album & playlist drill-down', () {
    test('buildAlbumTrackItems fetches tracks and playing at index passes exact startIndex', () async {
      final service = createService();
      final data = await service.buildAlbumTrackItems(
        const Album(id: 'al-1', name: 'Midnight City', artist: 'M83'),
      );

      expect(data.title, equals('Midnight City'));
      expect(data.showShuffleRow, isTrue);
      expect(data.tracks.map((t) => t.id), equals(['t-1', 't-2', 't-3']));

      await service.playTracks(data.tracks, startIndex: 1, shuffle: false);
      expect(playCalls.single.startIndex, equals(1));
      expect(playCalls.single.tracks[1].title, equals('Midnight City'));
    });

    test('buildPlaylistTrackItems resolves tracks online and offline', () async {
      final service = createService();
      final onlineData = await service.buildPlaylistTrackItems(
        const Playlist(id: 'pl-1', name: 'Night Drive'),
      );
      expect(onlineData.tracks.map((t) => t.id), equals(['t-10', 't-11']));

      offline = true;
      final offlineData = await service.buildPlaylistTrackItems(
        const Playlist(id: 'pl-dl-1', name: 'Commute Offline'),
      );
      expect(offlineData.tracks.map((t) => t.id), equals(['dl-1']));
    });
  });

  group('Now Playing custom buttons & Instant Mix', () {
    test('buildNowPlayingButtons reflects starred state and wires all 3 actions', () async {
      final service = createService(useCustomSimilarMix: true);
      const unstarredTrack = Track(id: 't-1', title: 'Intro', artist: 'M83');
      const starredTrack = Track(
        id: 't-2',
        title: 'Midnight City',
        artist: 'M83',
        starred: '2026-01-01',
      );

      final unstarredButtons = service.buildNowPlayingButtons(
        const PlaybackState(
          queue: QueueState(
            items: [QueueItem(uid: 'u1', track: unstarredTrack)],
            currentIndex: 0,
          ),
        ),
      );
      expect(unstarredButtons, hasLength(3));
      expect(
        (unstarredButtons[0] as CPNowPlayingImageButton).image,
        equals('sfsymbol:heart'),
      );
      expect(unstarredButtons[1], isA<CPNowPlayingShuffleButton>());
      expect(
        (unstarredButtons[2] as CPNowPlayingImageButton).image,
        equals('sfsymbol:dot.radiowaves.left.and.right'),
      );

      final starredButtons = service.buildNowPlayingButtons(
        const PlaybackState(
          queue: QueueState(
            items: [QueueItem(uid: 'u2', track: starredTrack)],
            currentIndex: 0,
            shuffled: true,
          ),
        ),
      );
      expect(
        (starredButtons[0] as CPNowPlayingImageButton).image,
        equals('sfsymbol:heart.fill'),
      );

      // Trigger all 3 callbacks
      starredButtons[0].onPress?.call();
      starredButtons[1].onPress?.call();
      starredButtons[2].onPress?.call();
      await Future<void>.delayed(Duration.zero);

      expect(favoriteCalls.map((t) => t.id), equals(['t-2']));
      expect(shuffleToggleCalls, equals(1));
      expect(similarMixCalls.map((t) => t.id), equals(['t-2']));
    });

    test('startSimilarMix falls back to getSimilarSongs2 when no custom callback', () async {
      final service = createService(useCustomSimilarMix: false);
      const seed = Track(id: 't-2', title: 'Midnight City', artist: 'M83');

      final started = await service.startSimilarMix(seed);
      expect(started, isTrue);
      expect(
        playCalls.single.tracks.map((t) => t.id),
        equals(['t-2', 'sim-1', 'sim-2']),
      );
    });
  });

  group('Siri playFromSearch', () {
    test('matches and plays songs online via search3', () async {
      final service = createService();
      final ok = await service.handleSiriPlayFromSearch(
        query: 'Midnight City',
        mediaType: 'song',
        shuffle: false,
      );

      expect(ok, isTrue);
      expect(playCalls.single.tracks.map((t) => t.id), equals(['s-1']));
      expect(playCalls.single.shuffle, isFalse);
    });

    test('matches albums when mediaType is album', () async {
      final service = createService();
      final ok = await service.handleSiriPlayFromSearch(
        query: 'Midnight City',
        mediaType: 'album',
        shuffle: true,
      );

      expect(ok, isTrue);
      expect(playCalls.single.tracks.map((t) => t.id), equals(['t-1', 't-2', 't-3']));
      expect(playCalls.single.shuffle, isTrue);
    });

    test('falls back to downloaded tracks when offline', () async {
      offline = true;
      final service = createService();
      final ok = await service.handleSiriPlayFromSearch(query: 'tycho');

      expect(ok, isTrue);
      expect(playCalls.single.tracks.map((t) => t.id), equals(['dl-1', 'dl-2']));
    });
  });
}
