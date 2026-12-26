import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart' as asvc;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/mobile_audio_player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/mobile/android_auto_service.dart';

ServerConfig _makeServer({bool isOnzoku = true}) => ServerConfig(
  id: 'srv-1',
  name: 'Test Server',
  baseUrl: 'https://music.example.com:8443',
  authMode: AuthMode.apiKey,
  credential: 'secret-key',
  username: 'alice',
  isActive: true,
  serverType: isOnzoku ? 'Onzoku' : 'Navidrome',
  onzokuVersion: isOnzoku ? '1' : '',
  extensions: isOnzoku
      ? const [OpenSubsonicExtension(name: 'onzoku/v1', versions: [1])]
      : const [],
);

http.Response _subsonicOk(Map<String, dynamic> payload) => http.Response(
  jsonEncode({
    'subsonic-response': {
      'status': 'ok',
      'version': '1.16.1',
      ...payload,
    },
  }),
  200,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _trackJson(
  String id,
  String title, {
  String artist = 'Artist A',
  String artistId = 'ar-1',
  String album = 'Album One',
  String albumId = 'al-1',
  int duration = 180,
  int track = 1,
}) => {
  'id': id,
  'title': title,
  'artist': artist,
  'artistId': artistId,
  'album': album,
  'albumId': albumId,
  'coverArt': 'cov-$albumId',
  'duration': duration,
  'track': track,
};

SubsonicClient _makeMockClient(
  ServerConfig server, {
  bool failQuickPicks = false,
}) {
  final mockHttp = MockClient((request) async {
    final path = request.url.path;
    final qp = request.url.queryParameters;

    if (path.endsWith('/rest/onzoku/getQuickPicks.view')) {
      if (failQuickPicks) {
        return http.Response('error', 500);
      }
      return _subsonicOk({
        'onzokuQuickPicks': [
          {
            'id': 'qp-1',
            'title': 'Midnight Drive',
            'subtitle': 'Synthwave & Night Pop',
            'seedTrack': _trackJson('t-qp-seed', 'Nightcall'),
            'song': [
              _trackJson('t-qp-1', 'Resonance'),
              _trackJson('t-qp-2', 'Tech Noir'),
            ],
          },
        ],
      });
    }

    if (path.endsWith('/rest/getRandomSongs.view')) {
      return _subsonicOk({
        'randomSongs': {
          'song': [
            _trackJson('t-rand-1', 'Random One'),
            _trackJson('t-rand-2', 'Random Two'),
          ],
        },
      });
    }

    if (path.endsWith('/rest/getStarred2.view')) {
      return _subsonicOk({
        'starred2': {
          'song': [
            _trackJson('t-star-1', 'Starred First'),
            _trackJson('t-star-2', 'Starred Second'),
          ],
        },
      });
    }

    if (path.endsWith('/rest/getAlbumList2.view')) {
      final type = qp['type'];
      if (type == 'recent') {
        return _subsonicOk({
          'albumList2': {
            'album': [
              {
                'id': 'al-recent',
                'name': 'Recent Waves',
                'artist': 'Artist R',
                'artistId': 'ar-r',
                'coverArt': 'al-recent',
                'songCount': 2,
              },
            ],
          },
        });
      }
      return _subsonicOk({
        'albumList2': {
          'album': [
            {
              'id': 'al-1',
              'name': 'Album One',
              'artist': 'Artist A',
              'artistId': 'ar-1',
              'coverArt': 'al-1',
              'songCount': 3,
            },
          ],
        },
      });
    }

    if (path.endsWith('/rest/getAlbum.view')) {
      final id = qp['id'] ?? 'al-1';
      return _subsonicOk({
        'album': {
          'id': id,
          'name': 'Album One',
          'artist': 'Artist A',
          'artistId': 'ar-1',
          'coverArt': id,
          'song': [
            _trackJson('t-1', 'Track 1', albumId: id, track: 1),
            _trackJson('t-2', 'Track 2', albumId: id, track: 2),
            _trackJson('t-3', 'Track 3', albumId: id, track: 3),
          ],
        },
      });
    }

    if (path.endsWith('/rest/getArtists.view')) {
      return _subsonicOk({
        'artists': {
          'index': [
            {
              'name': 'A',
              'artist': [
                {'id': 'ar-1', 'name': 'Artist A', 'albumCount': 1},
              ],
            },
          ],
        },
      });
    }

    if (path.endsWith('/rest/getArtist.view')) {
      final id = qp['id'] ?? 'ar-1';
      return _subsonicOk({
        'artist': {
          'id': id,
          'name': 'Artist A',
          'album': [
            {
              'id': 'al-1',
              'name': 'Album One',
              'artist': 'Artist A',
              'artistId': id,
            },
          ],
        },
      });
    }

    if (path.endsWith('/rest/getTopSongs.view')) {
      return _subsonicOk({
        'topSongs': {
          'song': [
            _trackJson('t-top-1', 'Top Hit 1'),
          ],
        },
      });
    }

    if (path.endsWith('/rest/getPlaylists.view')) {
      return _subsonicOk({
        'playlists': {
          'playlist': [
            {
              'id': 'pl-1',
              'name': 'Road Trip',
              'songCount': 2,
              'coverArt': 'pl-1',
            },
          ],
        },
      });
    }

    if (path.endsWith('/rest/getPlaylist.view')) {
      final id = qp['id'] ?? 'pl-1';
      return _subsonicOk({
        'playlist': {
          'id': id,
          'name': 'Road Trip',
          'songCount': 2,
          'entry': [
            _trackJson('t-pl-1', 'Highway Star'),
            _trackJson('t-pl-2', 'Born to Run'),
          ],
        },
      });
    }

    if (path.endsWith('/rest/getSong.view')) {
      final id = qp['id'] ?? 't-single';
      return _subsonicOk({
        'song': _trackJson(id, 'Single Song'),
      });
    }

    if (path.endsWith('/rest/search3.view')) {
      return _subsonicOk({
        'searchResult3': {
          'song': [
            _trackJson('t-search-1', 'Drive Fast'),
          ],
          'album': [
            {
              'id': 'al-search',
              'name': 'Drive Soundtrack',
              'artist': 'Artist A',
              'artistId': 'ar-1',
            },
          ],
          'artist': [
            {'id': 'ar-1', 'name': 'Drive Artist'},
          ],
        },
      });
    }

    if (path.endsWith('/rest/getSimilarSongs2.view')) {
      return _subsonicOk({
        'similarSongs2': {
          'song': [
            _trackJson('t-sim-1', 'Similar Vibe 1'),
            _trackJson('t-sim-2', 'Similar Vibe 2'),
          ],
        },
      });
    }

    return http.Response('not found: $path', 404);
  });

  return SubsonicClient(server, httpClient: mockHttp);
}

DownloadsState _makeOfflineDownloadsState() {
  final now = DateTime(2026, 1, 1);
  const track1 = Track(
    id: 'dl-t1',
    title: 'Offline Song 1',
    artist: 'Offline Artist',
    artistId: 'off-ar-1',
    album: 'Offline Album',
    albumId: 'off-al-1',
    coverArt: 'off-cov-1',
    duration: 210,
    track: 1,
    starred: '2026-01-01T00:00:00Z',
  );
  const track2 = Track(
    id: 'dl-t2',
    title: 'Offline Song 2',
    artist: 'Offline Artist',
    artistId: 'off-ar-1',
    album: 'Offline Album',
    albumId: 'off-al-1',
    coverArt: 'off-cov-1',
    duration: 195,
    track: 2,
  );
  return DownloadsState(
    serverId: 'srv-1',
    tracks: {
      track1.id: OfflineTrackEntry(
        track: track1,
        status: DownloadTaskStatus.completed,
        localPath: '/data/user/0/com.pulsar.kikite/files/dl-t1.opus',
        coverPath: null,
        lyricsJson: null,
        qualityPreset: 'high',
        format: 'opus',
        bitRate: 192,
        fileBytes: 1024,
        bytesReceived: 1024,
        totalBytes: 1024,
        addedAt: now,
        lastPlayedAt: now,
      ),
      track2.id: OfflineTrackEntry(
        track: track2,
        status: DownloadTaskStatus.completed,
        localPath: '/data/user/0/com.pulsar.kikite/files/dl-t2.opus',
        coverPath: null,
        lyricsJson: null,
        qualityPreset: 'high',
        format: 'opus',
        bitRate: 192,
        fileBytes: 1024,
        bytesReceived: 1024,
        totalBytes: 1024,
        addedAt: now,
        lastPlayedAt: now,
      ),
    },
    containers: [
      OfflineContainerEntry(
        type: 'album',
        id: 'off-al-1',
        title: 'Offline Album',
        subtitle: 'Offline Artist',
        coverId: 'off-cov-1',
        trackIds: const ['dl-t1', 'dl-t2'],
        addedAt: now,
      ),
      OfflineContainerEntry(
        type: 'playlist',
        id: 'off-pl-1',
        title: 'Offline Mix',
        subtitle: '2 tracks',
        coverId: 'off-cov-1',
        trackIds: const ['dl-t1', 'dl-t2'],
        addedAt: now,
      ),
    ],
  );
}

void main() {
  group('buildAndroidAutoArtUri', () {
    test('returns null for null input', () {
      expect(buildAndroidAutoArtUri(null), isNull);
    });

    test('converts HTTP URI to content provider proxy URI', () {
      final raw = Uri.parse(
        'http://192.168.1.10:4533/rest/getCoverArt.view?id=al-1&size=512',
      );
      final converted = buildAndroidAutoArtUri(raw);
      expect(converted, isNotNull);
      expect(converted!.scheme, 'content');
      expect(converted.host, defaultAndroidAutoArtAuthority);
      expect(converted.path, '/rest/getCoverArt.view');
      expect(converted.query, 'id=al-1&size=512');
      expect(converted.fragment, 'http://192.168.1.10:4533');
    });

    test('converts HTTPS URI with custom authority', () {
      final raw = Uri.parse(
        'https://music.example.com/rest/getCoverArt.view?id=al-2',
      );
      final converted = buildAndroidAutoArtUri(
        raw,
        authority: 'com.pulsar.kikite.dev.media',
      );
      expect(converted, isNotNull);
      expect(converted!.scheme, 'content');
      expect(converted.host, 'com.pulsar.kikite.dev.media');
      expect(converted.path, '/rest/getCoverArt.view');
      expect(converted.query, 'id=al-2');
      expect(converted.fragment, 'https://music.example.com');
    });

    test('converts file:// URI to content:// URI without fragment', () {
      final raw = Uri.file('/data/user/0/com.pulsar.kikite/cache/cover.jpg');
      final converted = buildAndroidAutoArtUri(raw);
      expect(converted, isNotNull);
      expect(converted!.scheme, 'content');
      expect(converted.host, defaultAndroidAutoArtAuthority);
      expect(converted.path, '/data/user/0/com.pulsar.kikite/cache/cover.jpg');
      expect(converted.hasFragment, isFalse);
    });
  });

  group('AndroidAutoBrowseDelegate browse tree', () {
    test('root returns For You, Albums, Artists, Playlists, Up Next, Genres, Radio, Podcasts', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final rootItems = await delegate.getChildren(AndroidAutoMediaIds.root);
      expect(
        rootItems.map((i) => i.id).toList(),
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
      expect(rootItems.first.title, 'For You');
      expect(
        rootItems.first.extras?[AndroidAutoContentStyle.browsableHint],
        AndroidAutoContentStyle.listItemHintValue,
      );
      expect(rootItems.every((i) => i.playable == false), isTrue);
    });

    test('for_you online shows Quick Picks, Starred, Shuffle All, Downloads, and Recent', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final items = await delegate.getChildren(AndroidAutoMediaIds.forYou);
      expect(
        items.take(4).map((i) => i.id).toList(),
        [
          AndroidAutoMediaIds.quickPicks,
          AndroidAutoMediaIds.starred,
          AndroidAutoMediaIds.shuffleAll,
          AndroidAutoMediaIds.downloads,
        ],
      );
      expect(items[2].playable, isTrue); // Shuffle All is directly playable
      expect(items.length, 5);
      expect(items[4].id, AndroidAutoMediaIds.albumId('al-recent'));
      expect(
        items[4].extras?[AndroidAutoContentStyle.groupTitleHint],
        'Recently Played',
      );
      expect(items[4].artUri?.scheme, 'content');
    });

    test('quick_picks uses Onzoku getOnzokuQuickPicks when available and falls back to random songs otherwise', () async {
      final onzokuServer = _makeServer(isOnzoku: true);
      final onzokuClient = _makeMockClient(onzokuServer);
      final onzokuDelegate = AndroidAutoBrowseDelegate(
        getClient: () => onzokuClient,
        getServer: () => onzokuServer,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final picks = await onzokuDelegate.getChildren(
        AndroidAutoMediaIds.quickPicks,
      );
      expect(picks.length, 1);
      expect(picks.first.id, AndroidAutoMediaIds.quickPickId('qp-1'));
      expect(picks.first.title, 'Midnight Drive');
      expect(picks.first.playable, isTrue);

      final classicServer = _makeServer(isOnzoku: false);
      final classicClient = _makeMockClient(classicServer);
      final classicDelegate = AndroidAutoBrowseDelegate(
        getClient: () => classicClient,
        getServer: () => classicServer,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final fallbackSongs = await classicDelegate.getChildren(
        AndroidAutoMediaIds.quickPicks,
      );
      expect(fallbackSongs.length, 2);
      expect(fallbackSongs.first.id, AndroidAutoMediaIds.trackId('t-rand-1'));
    });

    test('starred and downloads return expected items even while online', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final downloadsState = _makeOfflineDownloadsState();
      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        getDownloadsState: () => downloadsState,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final starred = await delegate.getChildren(AndroidAutoMediaIds.starred);
      expect(starred.length, 2);
      expect(starred.first.id, AndroidAutoMediaIds.starredTrackId(0));
      expect(starred.first.title, 'Starred First');

      final downloads = await delegate.getChildren(
        AndroidAutoMediaIds.downloads,
      );
      expect(downloads.length, 2);
      expect(downloads[0].id, AndroidAutoMediaIds.shuffleDownloads);
      expect(downloads[0].playable, isTrue);
      expect(downloads[1].id, AndroidAutoMediaIds.albumId('off-al-1'));
    });

    test('album and playlist children include Shuffle action at top followed by tracks', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final albumChildren = await delegate.getChildren(
        AndroidAutoMediaIds.albumId('al-1'),
      );
      expect(albumChildren.length, 4);
      expect(albumChildren[0].id, AndroidAutoMediaIds.albumShuffleId('al-1'));
      expect(albumChildren[0].title, 'Shuffle Album');
      expect(albumChildren[0].playable, isTrue);
      expect(albumChildren[1].id, AndroidAutoMediaIds.albumTrackId('al-1', 0));
      expect(albumChildren[3].id, AndroidAutoMediaIds.albumTrackId('al-1', 2));

      final playlistChildren = await delegate.getChildren(
        AndroidAutoMediaIds.playlistId('pl-1'),
      );
      expect(playlistChildren.length, 3);
      expect(
        playlistChildren[0].id,
        AndroidAutoMediaIds.playlistShuffleId('pl-1'),
      );
      expect(playlistChildren[0].title, 'Shuffle Playlist');
      expect(
        playlistChildren[1].id,
        AndroidAutoMediaIds.playlistTrackId('pl-1', 0),
      );
    });

    test('offline mode serves For You, Albums, Artists, Playlists from downloads', () async {
      final downloadsState = _makeOfflineDownloadsState();
      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => null,
        getServer: () => null,
        getDownloadsState: () => downloadsState,
        isOffline: () => true,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {},
      );

      final forYou = await delegate.getChildren(AndroidAutoMediaIds.forYou);
      expect(forYou.first.id, AndroidAutoMediaIds.shuffleDownloads);
      expect(forYou[1].id, AndroidAutoMediaIds.albumId('off-al-1'));

      final albums = await delegate.getChildren(AndroidAutoMediaIds.albums);
      expect(albums.length, 1);
      expect(albums.first.title, 'Offline Album');

      final artists = await delegate.getChildren(AndroidAutoMediaIds.artists);
      expect(artists.length, 1);
      expect(artists.first.title, 'Offline Artist');

      final playlists = await delegate.getChildren(
        AndroidAutoMediaIds.playlists,
      );
      expect(playlists.length, 1);
      expect(playlists.first.title, 'Offline Mix');

      final albumTracks = await delegate.getChildren(
        AndroidAutoMediaIds.albumId('off-al-1'),
      );
      expect(albumTracks.length, 3); // Shuffle Album + 2 tracks
      expect(albumTracks[1].title, 'Offline Song 1');
    });
  });

  group('AndroidAutoBrowseDelegate playback & custom actions', () {
    test('playFromMediaId plays album track at non-zero index and album shuffle', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      List<Track>? playedTracks;
      int? playedStart;
      bool? playedShuffle;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          playedTracks = tracks;
          playedStart = startIndex;
          playedShuffle = shuffle;
        },
      );

      await delegate.playFromMediaId(
        AndroidAutoMediaIds.albumTrackId('al-1', 2),
      );
      expect(playedTracks?.length, 3);
      expect(playedStart, 2);
      expect(playedShuffle, isFalse);

      await delegate.playFromMediaId(
        AndroidAutoMediaIds.albumShuffleId('al-1'),
      );
      expect(playedTracks?.length, 3);
      expect(playedStart, 0);
      expect(playedShuffle, isTrue);
    });

    test('playFromMediaId plays playlist track at non-zero index and shuffle_all', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      List<Track>? playedTracks;
      int? playedStart;
      bool? playedShuffle;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          playedTracks = tracks;
          playedStart = startIndex;
          playedShuffle = shuffle;
        },
      );

      await delegate.playFromMediaId(
        AndroidAutoMediaIds.playlistTrackId('pl-1', 1),
      );
      expect(playedTracks?.map((t) => t.id).toList(), ['t-pl-1', 't-pl-2']);
      expect(playedStart, 1);
      expect(playedShuffle, isFalse);

      await delegate.playFromMediaId(AndroidAutoMediaIds.shuffleAll);
      expect(playedTracks?.map((t) => t.id).toList(), [
        't-rand-1',
        't-rand-2',
      ]);
      expect(playedShuffle, isTrue);
    });

    test('playFromMediaId plays Onzoku quick pick and starred track', () async {
      final server = _makeServer(isOnzoku: true);
      final client = _makeMockClient(server);
      List<Track>? playedTracks;
      int? playedStart;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          playedTracks = tracks;
          playedStart = startIndex;
        },
      );

      await delegate.playFromMediaId(AndroidAutoMediaIds.quickPickId('qp-1'));
      expect(
        playedTracks?.map((t) => t.id).toList(),
        ['t-qp-seed', 't-qp-1', 't-qp-2'],
      );
      expect(playedStart, 0);

      await delegate.playFromMediaId(AndroidAutoMediaIds.starredTrackId(1));
      expect(
        playedTracks?.map((t) => t.id).toList(),
        ['t-star-1', 't-star-2'],
      );
      expect(playedStart, 1);
    });

    test('search and playFromSearch handle query, focus, and empty query', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      List<Track>? playedTracks;
      bool? playedShuffle;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          playedTracks = tracks;
          playedShuffle = shuffle;
        },
      );

      final results = await delegate.search('Drive');
      expect(results.length, 3);
      expect(results[0].id, AndroidAutoMediaIds.trackId('t-search-1'));
      expect(results[1].id, AndroidAutoMediaIds.albumId('al-search'));
      expect(results[2].id, AndroidAutoMediaIds.artistId('ar-1'));

      await delegate.playFromSearch('Drive');
      expect(playedTracks?.first.id, 't-search-1');
      expect(playedShuffle, isFalse);

      await delegate.playFromSearch(
        'Drive',
        const {'android.intent.extra.focus': 'vnd.android.cursor.item/artist'},
      );
      expect(playedTracks?.first.id, 't-top-1');

      await delegate.playFromSearch('');
      expect(playedTracks?.map((t) => t.id).toList(), [
        't-rand-1',
        't-rand-2',
      ]);
      expect(playedShuffle, isTrue);
    });

    test('handleCustomAction supports toggleFavorite and startMix', () async {
      final server = _makeServer();
      final client = _makeMockClient(server);
      String? toggledId;
      List<Track>? mixedTracks;

      final delegate = AndroidAutoBrowseDelegate(
        getClient: () => client,
        getServer: () => server,
        onToggleFavorite: (trackId) async {
          toggledId = trackId;
        },
        playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
          mixedTracks = tracks;
        },
      );

      await delegate.handleCustomAction(
        AndroidAutoCustomActions.toggleFavorite,
        const {'trackId': 't-1'},
      );
      expect(toggledId, 't-1');

      await delegate.handleCustomAction(
        AndroidAutoCustomActions.startMix,
        const {'trackId': 't-1'},
      );
      expect(
        mixedTracks?.map((t) => t.id).toList(),
        ['t-sim-1', 't-sim-2'],
      );
    });
  });

  group('AndroidAuto road-trip resilience & media session controls', () {
    SubsonicClient makeFailingClient(ServerConfig server) {
      final mockHttp = MockClient((_) async {
        throw const SocketException('Simulated highway signal drop');
      });
      return SubsonicClient(server, httpClient: mockHttp);
    }

    test(
      'patchy cellular drops fall back to offline downloads across all browse & playback paths',
      () async {
        final server = _makeServer();
        final failingClient = makeFailingClient(server);
        final downloads = _makeOfflineDownloadsState();
        List<Track>? played;
        bool? playedShuffle;

        final delegate = AndroidAutoBrowseDelegate(
          getClient: () => failingClient,
          getServer: () => server,
          getDownloadsState: () => downloads,
          isOffline: () => false, // Online flag still true during signal drop!
          playTracks: (tracks, {startIndex = 0, shuffle = false}) async {
            played = tracks;
            playedShuffle = shuffle;
          },
        );

        final albums = await delegate.getChildren(AndroidAutoMediaIds.albums);
        expect(albums.map((e) => e.title), ['Offline Album']);

        final artists = await delegate.getChildren(AndroidAutoMediaIds.artists);
        expect(artists.map((e) => e.title), ['Offline Artist']);

        final artistAlbums = await delegate.getChildren(
          AndroidAutoMediaIds.artistId('off-ar-1'),
        );
        expect(artistAlbums.map((e) => e.title), ['Offline Album']);

        final playlists = await delegate.getChildren(
          AndroidAutoMediaIds.playlists,
        );
        expect(playlists.map((e) => e.id), [
          AndroidAutoMediaIds.playlistId('off-pl-1'),
        ]);

        final starred = await delegate.getChildren(AndroidAutoMediaIds.starred);
        expect(starred.map((e) => e.title), ['Offline Song 1']);

        final quickPicks = await delegate.getChildren(
          AndroidAutoMediaIds.quickPicks,
        );
        expect(quickPicks.length, 2);

        // Voice search playback while online API throws falls back to offline tracks.
        await delegate.playFromSearch('Offline Song 2');
        expect(played?.map((t) => t.id).toList(), ['dl-t2']);
        expect(playedShuffle, isFalse);

        // Artist playback while online API throws falls back to offline artist tracks.
        played = null;
        await delegate.playFromMediaId(AndroidAutoMediaIds.artistId('off-ar-1'));
        expect(played?.length, 2);

        // Default quick pick playback while online API throws falls back to shuffling downloads.
        played = null;
        await delegate.playFromMediaId(AndroidAutoMediaIds.quickPicks);
        expect(played?.length, 2);
        expect(playedShuffle, isTrue);
      },
    );

    test(
      'recentRootId returns active track, then downloaded track, then Shuffle All',
      () async {
        final server = _makeServer();
        final downloads = _makeOfflineDownloadsState();
        const activeTrack = Track(
          id: 'cur-1',
          title: 'Active Highway Track',
          artist: 'Road Band',
          album: 'Highway',
          duration: 240,
        );

        final withActive = AndroidAutoBrowseDelegate(
          getClient: () => null,
          getServer: () => server,
          getDownloadsState: () => downloads,
          getCurrentTrack: () => activeTrack,
          playTracks: (_, {startIndex = 0, shuffle = false}) async {},
        );
        final activeRecent = await withActive.getChildren(
          asvc.AudioService.recentRootId,
        );
        expect(activeRecent.length, 1);
        expect(activeRecent.first.id, AndroidAutoMediaIds.trackId('cur-1'));
        expect(activeRecent.first.title, 'Active Highway Track');
        expect(activeRecent.first.playable, isTrue);

        final withDownloadsOnly = AndroidAutoBrowseDelegate(
          getClient: () => null,
          getServer: () => server,
          getDownloadsState: () => downloads,
          getCurrentTrack: () => null,
          playTracks: (_, {startIndex = 0, shuffle = false}) async {},
        );
        final dlRecent = await withDownloadsOnly.getChildren(
          asvc.AudioService.recentRootId,
        );
        expect(dlRecent.length, 1);
        expect(dlRecent.first.playable, isTrue);

        final emptyDelegate = AndroidAutoBrowseDelegate(
          getClient: () => null,
          getServer: () => server,
          getDownloadsState: () => const DownloadsState(),
          getCurrentTrack: () => null,
          playTracks: (_, {startIndex = 0, shuffle = false}) async {},
        );
        final fallbackRecent = await emptyDelegate.getChildren(
          asvc.AudioService.recentRootId,
        );
        expect(fallbackRecent.length, 1);
        expect(fallbackRecent.first.id, AndroidAutoMediaIds.shuffleAll);
      },
    );

    test(
      'KikiteMobileAudioHandler awaits late browseDelegate attachment on cold start and forwards repeat/shuffle/queue skip',
      () async {
        final fakePlayer = _StubJustAudioPlayer();
        final handler = KikiteMobileAudioHandler(player: fakePlayer);
        addTearDown(handler.shutdown);

        final server = _makeServer();
        final delegate = AndroidAutoBrowseDelegate(
          getClient: () => null,
          getServer: () => server,
          playTracks: (_, {startIndex = 0, shuffle = false}) async {},
        );

        // Call getChildren BEFORE browseDelegate is attached (cold start race).
        final rootFuture = handler.getChildren(AndroidAutoMediaIds.root);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        handler.setBrowseDelegate(delegate);

        final rootItems = await rootFuture;
        expect(rootItems.map((e) => e.id).toList(), [
          AndroidAutoMediaIds.forYou,
          AndroidAutoMediaIds.albums,
          AndroidAutoMediaIds.artists,
          AndroidAutoMediaIds.playlists,
          AndroidAutoMediaIds.upNext,
          AndroidAutoMediaIds.genres,
          AndroidAutoMediaIds.radio,
          AndroidAutoMediaIds.podcasts,
        ]);

        // Verify repeat, shuffle, and queue item skip hooks fire properly.
        RepeatMode? receivedRepeat;
        bool? receivedShuffle;
        int? receivedQueueIdx;
        handler.onSetRepeatModeRequested = (m) async => receivedRepeat = m;
        handler.onSetShuffleModeRequested = (s) async => receivedShuffle = s;
        handler.onSkipToQueueItemRequested = (i) async => receivedQueueIdx = i;

        await handler.setRepeatMode(asvc.AudioServiceRepeatMode.one);
        expect(receivedRepeat, RepeatMode.one);
        await handler.setRepeatMode(asvc.AudioServiceRepeatMode.all);
        expect(receivedRepeat, RepeatMode.all);
        await handler.setRepeatMode(asvc.AudioServiceRepeatMode.none);
        expect(receivedRepeat, RepeatMode.off);

        await handler.setShuffleMode(asvc.AudioServiceShuffleMode.all);
        expect(receivedShuffle, isTrue);
        await handler.setShuffleMode(asvc.AudioServiceShuffleMode.none);
        expect(receivedShuffle, isFalse);

        await handler.skipToQueueItem(3);
        expect(receivedQueueIdx, 3);
      },
    );
  });
}

class _StubJustAudioPlayer implements ja.AudioPlayer {
  final StreamController<bool> _playingCtrl =
      StreamController<bool>.broadcast();
  final StreamController<ja.ProcessingState> _procCtrl =
      StreamController<ja.ProcessingState>.broadcast();
  final StreamController<ja.IcyMetadata?> _icyCtrl =
      StreamController<ja.IcyMetadata?>.broadcast();
  final StreamController<ja.PlaybackEvent> _eventCtrl =
      StreamController<ja.PlaybackEvent>.broadcast();
  final StreamController<ja.PlayerState> _stateCtrl =
      StreamController<ja.PlayerState>.broadcast();
  final StreamController<Duration> _posCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<Duration?> _durCtrl =
      StreamController<Duration?>.broadcast();
  final StreamController<Duration> _bufCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<int?> _idxCtrl = StreamController<int?>.broadcast();
  final StreamController<ja.SequenceState> _seqCtrl =
      StreamController<ja.SequenceState>.broadcast();

  @override
  bool get playing => false;
  @override
  ja.ProcessingState get processingState => ja.ProcessingState.idle;
  @override
  Duration get position => Duration.zero;
  @override
  Duration get bufferedPosition => Duration.zero;
  @override
  Duration? get duration => Duration.zero;
  @override
  double get speed => 1.0;
  @override
  double get volume => 1.0;
  @override
  int? get currentIndex => null;
  @override
  List<ja.AudioSource> get audioSources => const [];
  @override
  ja.PlaybackEvent get playbackEvent => ja.PlaybackEvent();
  @override
  ja.SequenceState get sequenceState => ja.SequenceState(
    sequence: const [],
    currentIndex: null,
    shuffleIndices: const [],
    shuffleModeEnabled: false,
    loopMode: ja.LoopMode.off,
  );
  @override
  Stream<bool> get playingStream => _playingCtrl.stream;
  @override
  Stream<ja.ProcessingState> get processingStateStream => _procCtrl.stream;
  @override
  Stream<ja.IcyMetadata?> get icyMetadataStream => _icyCtrl.stream;
  @override
  Stream<ja.PlaybackEvent> get playbackEventStream => _eventCtrl.stream;
  @override
  Stream<ja.PlayerState> get playerStateStream => _stateCtrl.stream;
  @override
  Stream<Duration> get positionStream => _posCtrl.stream;
  @override
  Stream<Duration?> get durationStream => _durCtrl.stream;
  @override
  Stream<Duration> get bufferedPositionStream => _bufCtrl.stream;
  @override
  Stream<int?> get currentIndexStream => _idxCtrl.stream;
  @override
  Stream<ja.SequenceState> get sequenceStateStream => _seqCtrl.stream;
  @override
  Future<void> dispose() async {
    await _playingCtrl.close();
    await _procCtrl.close();
    await _icyCtrl.close();
    await _eventCtrl.close();
    await _stateCtrl.close();
    await _posCtrl.close();
    await _durCtrl.close();
    await _bufCtrl.close();
    await _idxCtrl.close();
    await _seqCtrl.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
