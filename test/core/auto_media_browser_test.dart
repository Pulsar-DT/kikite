import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/mobile/android_auto_service.dart';
import 'package:kikite/core/mobile/carplay_service.dart';

ServerConfig _makeServer() => const ServerConfig(
  id: 'srv-1',
  name: 'Onzoku',
  baseUrl: 'https://music.example.com',
  authMode: AuthMode.apiKey,
  credential: 'secret-key',
  username: 'alice',
  isActive: true,
  serverType: 'Onzoku',
  onzokuVersion: '1',
  extensions: [OpenSubsonicExtension(name: 'onzoku/v1', versions: [1])],
);

http.Response _subsonicOk(Map<String, dynamic> body) => http.Response(
  jsonEncode({
    'subsonic-response': {
      'status': 'ok',
      'version': '1.16.1',
      ...body,
    },
  }),
  200,
  headers: {'content-type': 'application/json'},
);

http.Response _subsonicError(int code, String message) => http.Response(
  jsonEncode({
    'subsonic-response': {
      'status': 'failed',
      'version': '1.16.1',
      'error': {'code': code, 'message': message},
    },
  }),
  200,
  headers: {'content-type': 'application/json'},
);

SubsonicClient _makeMockClient(
  ServerConfig server, {
  bool failRadio = false,
  bool failPodcasts = false,
  bool failGenres = false,
  bool emptyRadio = false,
  bool emptyPodcasts = false,
}) {
  return SubsonicClient(
    server,
    httpClient: MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/getGenres.view')) {
        if (failGenres) return _subsonicError(0, 'Genres unavailable');
        return _subsonicOk({
          'genres': {
            'genre': [
              {'value': 'Synthwave', 'songCount': 42, 'albumCount': 5},
              {'value': 'Rock: Classic', 'songCount': 18, 'albumCount': 3},
            ],
          },
        });
      }
      if (path.endsWith('/getSongsByGenre.view')) {
        if (failGenres) return _subsonicError(0, 'Genres unavailable');
        final genre = request.url.queryParameters['genre'] ?? '';
        if (genre == 'Synthwave') {
          return _subsonicOk({
            'songsByGenre': {
              'song': [
                {
                  'id': 'g-t1',
                  'title': 'Neon Highway',
                  'artist': 'Kavinsky',
                  'album': 'OutRun',
                  'genre': 'Synthwave',
                  'duration': 210,
                },
                {
                  'id': 'g-t2',
                  'title': 'Sunset Drive',
                  'artist': 'The Midnight',
                  'album': 'Endless Summer',
                  'genre': 'Synthwave',
                  'duration': 245,
                },
              ],
            },
          });
        }
        if (genre == 'Rock: Classic') {
          return _subsonicOk({
            'songsByGenre': {
              'song': [
                {
                  'id': 'rc-t1',
                  'title': 'Highway Star',
                  'artist': 'Deep Purple',
                  'album': 'Machine Head',
                  'genre': 'Rock: Classic',
                  'duration': 365,
                },
              ],
            },
          });
        }
        return _subsonicOk({'songsByGenre': {'song': []}});
      }
      if (path.endsWith('/getInternetRadioStations.view')) {
        if (failRadio) return _subsonicError(70, 'Radio not supported');
        if (emptyRadio) {
          return _subsonicOk({'internetRadioStations': {'internetRadioStation': []}});
        }
        return _subsonicOk({
          'internetRadioStations': {
            'internetRadioStation': [
              {
                'id': 'rad-1',
                'name': 'SomaFM Groove Salad',
                'streamUrl': 'https://ice.somafm.com/groovesalad-128-mp3',
                'homePageUrl': 'https://somafm.com/groovesalad/',
              },
              {
                'id': 'rad-2',
                'name': 'Nightride FM',
                'streamUrl': 'https://stream.nightride.fm/nightride.m4a',
              },
            ],
          },
        });
      }
      if (path.endsWith('/getPodcasts.view')) {
        if (failPodcasts) return _subsonicError(70, 'Podcasts not supported');
        if (emptyPodcasts) {
          return _subsonicOk({'podcasts': {'channel': []}});
        }
        return _subsonicOk({
          'podcasts': {
            'channel': [
              {
                'id': 'pod-1',
                'url': 'https://example.com/feed.xml',
                'title': 'Tech Talk Daily',
                'description': 'Daily engineering stories',
                'coverArt': 'pc-1',
                'status': 'completed',
                'episode': [
                  {
                    'id': 'ep-1',
                    'streamId': 'st-ep-1',
                    'channelId': 'pod-1',
                    'title': 'Episode 1: Audio Engines',
                    'status': 'completed',
                    'duration': 1800,
                    'artist': 'Tech Talk Host',
                  },
                  {
                    'id': 'ep-2',
                    'streamId': 'st-ep-2',
                    'channelId': 'pod-1',
                    'title': 'Episode 2: Car Audio',
                    'status': 'completed',
                    'duration': 1500,
                  },
                  {
                    'id': 'ep-3',
                    'channelId': 'pod-1',
                    'title': 'Episode 3: Broken Download',
                    'status': 'error',
                  },
                ],
              },
            ],
          },
        });
      }
      if (path.endsWith('/getAlbumList2.view')) {
        return _subsonicOk({'albumList2': {'album': []}});
      }
      if (path.endsWith('/getArtists.view')) {
        return _subsonicOk({'artists': {'index': []}});
      }
      if (path.endsWith('/getPlaylists.view')) {
        return _subsonicOk({'playlists': {'playlist': []}});
      }
      return _subsonicOk({});
    }),
  );
}

DownloadsState _makeOfflineDownloadsState() {
  final now = DateTime(2026, 1, 1);
  const track1 = Track(
    id: 'dl-1',
    title: 'Offline Ambient',
    artist: 'Tycho',
    album: 'Awake',
    albumId: 'al-dl-1',
    genre: 'Ambient',
    duration: 240,
  );
  const track2 = Track(
    id: 'dl-2',
    title: 'Offline Synth',
    artist: 'FM-84',
    album: 'Atlas',
    albumId: 'al-dl-2',
    genre: 'Synthwave',
    duration: 200,
  );
  return DownloadsState(
    serverId: 'srv-1',
    tracks: {
      'dl-1': OfflineTrackEntry(
        track: track1,
        status: DownloadTaskStatus.completed,
        localPath: '/tmp/dl-1.flac',
        coverPath: null,
        lyricsJson: null,
        qualityPreset: 'high',
        format: 'flac',
        bitRate: 0,
        fileBytes: 1024,
        bytesReceived: 1024,
        totalBytes: 1024,
        addedAt: now,
        lastPlayedAt: now,
      ),
      'dl-2': OfflineTrackEntry(
        track: track2,
        status: DownloadTaskStatus.completed,
        localPath: '/tmp/dl-2.flac',
        coverPath: null,
        lyricsJson: null,
        qualityPreset: 'high',
        format: 'flac',
        bitRate: 0,
        fileBytes: 1024,
        bytesReceived: 1024,
        totalBytes: 1024,
        addedAt: now,
        lastPlayedAt: now,
      ),
    },
  );
}

class _FakeDownloadManager implements DownloadManager {
  _FakeDownloadManager(this._state);
  final DownloadsState _state;

  @override
  DownloadsState get state => _state;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AndroidAutoBrowseDelegate #K-45 browse tree', () {
    test('root children include Up Next, Genres, Internet Radio, and Podcasts', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final root = await delegate.getChildren(AndroidAutoMediaIds.root);
      expect(
        root.map((item) => item.id).toList(),
        [
          AndroidAutoMediaIds.forYou,
          AndroidAutoMediaIds.albums,
          AndroidAutoMediaIds.artists,
          AndroidAutoMediaIds.playlists,
          AndroidAutoMediaIds.upNext,
          AndroidAutoMediaIds.genres,
          AndroidAutoMediaIds.radio,
          AndroidAutoMediaIds.podcasts,
        ],
      );
      expect(root.every((item) => item.playable == false), isTrue);
    });

    test('Up Next queue lists live queue items and jumps directly to tapped index', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final queue = const [
        Track(id: 'q-0', title: 'Track Zero', artist: 'Artist A', duration: 180),
        Track(id: 'q-1', title: 'Track One', artist: 'Artist B', duration: 200),
        Track(id: 'q-2', title: 'Track Two', artist: 'Artist C', duration: 220),
      ];
      int? jumpedIndex;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        getQueue: () => queue,
        getCurrentQueueIndex: () => 0,
        onJumpToQueueIndex: (index) async {
          jumpedIndex = index;
        },
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final items = await delegate.getChildren(AndroidAutoMediaIds.upNext);
      expect(items, hasLength(3));
      expect(
        items.map((i) => i.id).toList(),
        [
          AndroidAutoMediaIds.upNextTrackId(0),
          AndroidAutoMediaIds.upNextTrackId(1),
          AndroidAutoMediaIds.upNextTrackId(2),
        ],
      );
      expect(items[2].title, 'Track Two');
      expect(items.every((i) => i.playable == true), isTrue);

      await delegate.playFromMediaId(AndroidAutoMediaIds.upNextTrackId(2));
      expect(jumpedIndex, 2);

      // Out-of-bounds index is a safe no-op.
      jumpedIndex = null;
      await delegate.playFromMediaId(AndroidAutoMediaIds.upNextTrackId(99));
      expect(jumpedIndex, isNull);

      final item1 = await delegate.getMediaItem(
        AndroidAutoMediaIds.upNextTrackId(1),
      );
      expect(item1?.title, 'Track One');
    });

    test('Up Next falls back to playTracks when onJumpToQueueIndex is not provided', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final queue = const [
        Track(id: 'q-0', title: 'First', artist: 'A'),
        Track(id: 'q-1', title: 'Second', artist: 'B'),
      ];
      List<Track>? played;
      int? playedStart;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        getQueue: () => queue,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          played = tracks;
          playedStart = startIndex;
        },
      );

      await delegate.playFromMediaId(AndroidAutoMediaIds.upNextTrackId(1));
      expect(played?.map((t) => t.id).toList(), ['q-0', 'q-1']);
      expect(playedStart, 1);
    });

    test('Genres browses genres, handles colon in genre names, and plays tracks/mix', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final calls = <(List<String>, int, bool)>[];

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          calls.add((tracks.map((t) => t.id).toList(), startIndex, shuffle));
        },
      );

      final genres = await delegate.getChildren(AndroidAutoMediaIds.genres);
      expect(genres, hasLength(2));
      expect(genres[0].title, 'Synthwave');
      expect(genres[0].playable, isFalse);
      expect(genres[1].title, 'Rock: Classic');

      final synthChildren = await delegate.getChildren(
        AndroidAutoMediaIds.genreId('Synthwave'),
      );
      expect(synthChildren, hasLength(3)); // Shuffle + 2 tracks
      expect(synthChildren[0].id, AndroidAutoMediaIds.genreShuffleId('Synthwave'));
      expect(synthChildren[0].playable, isTrue);
      expect(synthChildren[1].title, 'Neon Highway');
      expect(synthChildren[2].title, 'Sunset Drive');

      // Play shuffled genre mix.
      await delegate.playFromMediaId(
        AndroidAutoMediaIds.genreShuffleId('Synthwave'),
      );
      expect(calls.last.$1, ['g-t1', 'g-t2']);
      expect(calls.last.$2, 0);
      expect(calls.last.$3, isTrue);

      // Play specific track in genre with colon in name.
      final classicChildren = await delegate.getChildren(
        AndroidAutoMediaIds.genreId('Rock: Classic'),
      );
      expect(classicChildren, hasLength(2)); // Shuffle + 1 track
      await delegate.playFromMediaId(
        AndroidAutoMediaIds.genreTrackId('Rock: Classic', 0),
      );
      expect(calls.last.$1, ['rc-t1']);
      expect(calls.last.$2, 0);
      expect(calls.last.$3, isFalse);
    });

    test('Genres degrades gracefully offline using downloaded track genres', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      List<Track>? played;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        getDownloadsState: _makeOfflineDownloadsState,
        isOffline: () => true,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          played = tracks;
        },
      );

      final genres = await delegate.getChildren(AndroidAutoMediaIds.genres);
      expect(genres.map((g) => g.title).toList(), ['Ambient', 'Synthwave']);

      final ambientItems = await delegate.getChildren(
        AndroidAutoMediaIds.genreId('Ambient'),
      );
      expect(ambientItems, hasLength(2)); // Shuffle + 1 track
      await delegate.playFromMediaId(AndroidAutoMediaIds.genreId('Ambient'));
      expect(played?.map((t) => t.id).toList(), ['dl-1']);
    });

    test('Internet Radio lists stations and plays via callback or fallback Track', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      InternetRadioStation? playedStation;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        onPlayRadioStation: (station) async {
          playedStation = station;
        },
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final stations = await delegate.getChildren(AndroidAutoMediaIds.radio);
      expect(stations, hasLength(2));
      expect(stations[0].id, AndroidAutoMediaIds.radioStationId('rad-1'));
      expect(stations[0].title, 'SomaFM Groove Salad');
      expect(stations[0].playable, isTrue);

      await delegate.playFromMediaId(
        AndroidAutoMediaIds.radioStationId('rad-1'),
      );
      expect(playedStation?.id, 'rad-1');
      expect(
        playedStation?.streamUrl,
        'https://ice.somafm.com/groovesalad-128-mp3',
      );

      // Without onPlayRadioStation, falls back to playTracks.
      List<Track>? fallbackTracks;
      final fallbackDelegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          fallbackTracks = tracks;
        },
      );
      await fallbackDelegate.playFromMediaId(
        AndroidAutoMediaIds.radioStationId('rad-2'),
      );
      expect(fallbackTracks, hasLength(1));
      expect(fallbackTracks!.first.title, 'Nightride FM');
      expect(
        fallbackTracks!.first.path,
        'https://stream.nightride.fm/nightride.m4a',
      );
    });

    test('Podcasts browses channels, filters playable episodes, and plays selected episode', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      List<Track>? played;
      int? playedStart;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          played = tracks;
          playedStart = startIndex;
        },
      );

      final channels = await delegate.getChildren(AndroidAutoMediaIds.podcasts);
      expect(channels, hasLength(1));
      expect(channels.first.id, AndroidAutoMediaIds.podcastChannelId('pod-1'));
      expect(channels.first.title, 'Tech Talk Daily');
      expect(channels.first.playable, isFalse);

      final episodes = await delegate.getChildren(
        AndroidAutoMediaIds.podcastChannelId('pod-1'),
      );
      // Error episode without streamId is excluded.
      expect(episodes, hasLength(2));
      expect(
        episodes[0].id,
        AndroidAutoMediaIds.podcastEpisodeId('pod-1', 0),
      );
      expect(episodes[0].title, 'Episode 1: Audio Engines');
      expect(episodes[1].title, 'Episode 2: Car Audio');
      expect(episodes[1].album, 'Tech Talk Daily');

      await delegate.playFromMediaId(
        AndroidAutoMediaIds.podcastEpisodeId('pod-1', 1),
      );
      expect(played?.map((t) => t.id).toList(), ['st-ep-1', 'st-ep-2']);
      expect(playedStart, 1);
    });

    test('Radio and Podcasts degrade gracefully when offline or unsupported by server', () async {
      final server = _makeServer();
      final failingClient = _makeMockClient(
        server,
        failRadio: true,
        failPodcasts: true,
      );

      final onlineFailingDelegate = AndroidAutoBrowseDelegate(
        getClient: () => failingClient,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );
      expect(
        await onlineFailingDelegate.getChildren(AndroidAutoMediaIds.radio),
        isEmpty,
      );
      expect(
        await onlineFailingDelegate.getChildren(AndroidAutoMediaIds.podcasts),
        isEmpty,
      );
      // Playback attempts do not throw.
      await onlineFailingDelegate.playFromMediaId(
        AndroidAutoMediaIds.radioStationId('missing'),
      );
      await onlineFailingDelegate.playFromMediaId(
        AndroidAutoMediaIds.podcastEpisodeId('missing', 0),
      );

      final offlineDelegate = AndroidAutoBrowseDelegate(
        getClient: () => _makeMockClient(server),
        getServer: () => server,
        isOffline: () => true,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );
      expect(
        await offlineDelegate.getChildren(AndroidAutoMediaIds.radio),
        isEmpty,
      );
      expect(
        await offlineDelegate.getChildren(AndroidAutoMediaIds.podcasts),
        isEmpty,
      );
    });
  });

  group('CarPlayService #K-45 browse & playback', () {
    test('exposes Up Next, Genres, Radio, and Podcasts in root tab data when available', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final queue = const [
        Track(id: 'q-0', title: 'Queue First', artist: 'Artist A'),
        Track(id: 'q-1', title: 'Queue Second', artist: 'Artist B'),
      ];
      int? jumpedIndex;
      InternetRadioStation? playedStation;
      List<Track>? playedTracks;
      int? playedStart;

      final service = CarPlayService(
        getClient: () => client,
        getServer: () => server,
        getDownloads: () => _FakeDownloadManager(_makeOfflineDownloadsState()),
        getQueue: () => queue,
        getCurrentQueueIndex: () => 0,
        onJumpToQueueIndex: (index) async {
          jumpedIndex = index;
        },
        onPlayRadioStation: (station) async {
          playedStation = station;
        },
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          playedTracks = tracks;
          playedStart = startIndex;
        },
        isOffline: () => false,
      );

      final data = await service.buildRootTabData();
      expect(
        data.quickActions.map((a) => a.kind).toList(),
        containsAll([
          CarPlayQuickActionKind.upNext,
          CarPlayQuickActionKind.genres,
          CarPlayQuickActionKind.radio,
          CarPlayQuickActionKind.podcasts,
        ]),
      );
      expect(data.queueTracks, hasLength(2));
      expect(data.genres, hasLength(2));
      expect(data.radioStations, hasLength(2));
      expect(data.podcastChannels, hasLength(1));

      // Jump to queue index.
      expect(await service.jumpToQueueIndex(1), isTrue);
      expect(jumpedIndex, 1);
      expect(await service.jumpToQueueIndex(99), isFalse);

      // Genre tracks.
      final genreData = await service.buildGenreTrackItems('Synthwave');
      expect(genreData.tracks.map((t) => t.id).toList(), ['g-t1', 'g-t2']);

      // Radio playback.
      expect(await service.playRadioStation(data.radioStations.first), isTrue);
      expect(playedStation?.id, 'rad-1');

      // Podcast episode playback.
      final episodes = await service.loadPodcastEpisodes(
        data.podcastChannels.first,
      );
      expect(episodes, hasLength(2));
      expect(
        await service.playPodcastEpisode(data.podcastChannels.first, 1),
        isTrue,
      );
      expect(playedTracks?.map((t) => t.id).toList(), ['st-ep-1', 'st-ep-2']);
      expect(playedStart, 1);
    });

    test('CarPlay degrades gracefully when offline or server lacks radio/podcasts', () async {
      final server = _makeServer();
      final emptyClient = _makeMockClient(
        server,
        failRadio: true,
        failPodcasts: true,
        failGenres: true,
      );

      final onlineEmpty = CarPlayService(
        getClient: () => emptyClient,
        getServer: () => server,
        getDownloads: () => _FakeDownloadManager(const DownloadsState()),
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
        isOffline: () => false,
      );
      final emptyData = await onlineEmpty.buildRootTabData();
      expect(emptyData.genres, isEmpty);
      expect(emptyData.radioStations, isEmpty);
      expect(emptyData.podcastChannels, isEmpty);
      expect(
        emptyData.quickActions.map((a) => a.kind),
        isNot(
          anyOf(
            contains(CarPlayQuickActionKind.upNext),
            contains(CarPlayQuickActionKind.genres),
            contains(CarPlayQuickActionKind.radio),
            contains(CarPlayQuickActionKind.podcasts),
          ),
        ),
      );

      final offlineService = CarPlayService(
        getClient: () => _makeMockClient(server),
        getServer: () => server,
        getDownloads: () => _FakeDownloadManager(_makeOfflineDownloadsState()),
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
        isOffline: () => true,
      );
      final offlineData = await offlineService.buildRootTabData();
      expect(offlineData.isOffline, isTrue);
      expect(offlineData.radioStations, isEmpty);
      expect(offlineData.podcastChannels, isEmpty);
      expect(
        offlineData.genres.map((g) => g.value).toList(),
        ['Ambient', 'Synthwave'],
      );
      expect(await offlineService.loadRadioStations(), isEmpty);
      expect(await offlineService.loadPodcastChannels(), isEmpty);
    });
  });
}
