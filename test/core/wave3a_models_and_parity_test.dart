import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/features/detail/detail_screens.dart';
import 'package:kikite/features/playlists/playlist_dialogs.dart';

const _testServer = ServerConfig(
  id: 'srv-wave3a',
  name: 'Onzoku Test',
  baseUrl: 'https://music.example.test',
  authMode: AuthMode.apiKey,
  credential: 'secret-api-key',
  isActive: true,
  isAdmin: true,
);

http.Response _okResponse(Map<String, dynamic> body) {
  return http.Response(
    jsonEncode({
      'subsonic-response': {
        'status': 'ok',
        'version': '1.16.1',
        'type': 'Onzoku',
        ...body,
      },
    }),
    200,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  group('OpenSubsonic rich models', () {
    test('Track parses all extended metadata, contributors, and round-trips JSON', () {
      final raw = <String, dynamic>{
        'id': 'tr-99',
        'title': 'Symphony No. 9',
        'artist': 'Philharmonic',
        'artistId': 'ar-10',
        'album': 'Beethoven Complete',
        'albumId': 'al-20',
        'duration': 342,
        'track': 4,
        'discNumber': 2,
        'year': 2023,
        'genre': 'Classical',
        'genres': [
          {'name': 'Classical'},
          {'name': 'Orchestral'},
        ],
        'bitRate': 1411,
        'bitDepth': 24,
        'samplingRate': 96000,
        'channelCount': 2,
        'suffix': 'flac',
        'contentType': 'audio/flac',
        'size': 82341000,
        'userRating': 5,
        'averageRating': 4.75,
        'bpm': 118,
        'explicitStatus': 'explicit',
        'comment': 'Remastered from master tapes',
        'isrc': ['USRC17607839', 'GBUM71029604'],
        'displayComposer': 'Ludwig van Beethoven',
        'contributors': [
          {
            'role': 'conductor',
            'subRole': 'chief',
            'artist': {'id': 'ar-cond', 'name': 'Herbert von Karajan'},
          },
          {
            'role': 'producer',
            'artistId': 'ar-prod',
            'artistName': 'Walter Legge',
          },
        ],
        'works': [
          {'name': 'Symphony No. 9 in D minor, Op. 125'},
        ],
        'movements': [
          {'name': 'IV. Presto – Allegro assai', 'number': 4, 'count': 4},
        ],
        'groupings': ['Late Period', 'Choral'],
        'musicBrainzId': 'mbid-track-99',
        'played': '2026-03-14T18:30:00Z',
        'starred': '2026-03-10T12:00:00Z',
        'path': '/music/Beethoven/Symphony9/04.flac',
      };

      final track = Track.fromJson(raw);
      expect(track.id, 'tr-99');
      expect(track.contentType, 'audio/flac');
      expect(track.userRating, 5);
      expect(track.averageRating, 4.75);
      expect(track.bitDepth, 24);
      expect(track.samplingRate, 96000);
      expect(track.channelCount, 2);
      expect(track.bpm, 118);
      expect(track.explicitStatus, 'explicit');
      expect(track.isExplicit, isTrue);
      expect(track.isStarred, isTrue);
      expect(track.comment, 'Remastered from master tapes');
      expect(track.isrc, ['USRC17607839', 'GBUM71029604']);
      expect(track.displayComposer, 'Ludwig van Beethoven');
      expect(track.contributors, hasLength(2));
      expect(track.contributors[0].role, 'conductor');
      expect(track.contributors[0].subRole, 'chief');
      expect(track.contributors[0].artistId, 'ar-cond');
      expect(track.contributors[0].artistName, 'Herbert von Karajan');
      expect(track.contributors[1].role, 'producer');
      expect(track.contributors[1].artistId, 'ar-prod');
      expect(track.contributors[1].artistName, 'Walter Legge');
      expect(track.works, ['Symphony No. 9 in D minor, Op. 125']);
      expect(track.movements, ['4/4. IV. Presto – Allegro assai']);
      expect(track.groupings, ['Late Period', 'Choral']);
      expect(track.genres, ['Classical', 'Orchestral']);
      expect(track.musicBrainzId, 'mbid-track-99');
      expect(track.played, DateTime.utc(2026, 3, 14, 18, 30));
      expect(track.path, '/music/Beethoven/Symphony9/04.flac');

      final roundTripped = Track.fromJson(track.toJson());
      expect(roundTripped.userRating, 5);
      expect(roundTripped.bitDepth, 24);
      expect(roundTripped.samplingRate, 96000);
      expect(roundTripped.channelCount, 2);
      expect(roundTripped.contributors, hasLength(2));
      expect(roundTripped.isrc, ['USRC17607839', 'GBUM71029604']);
      expect(roundTripped.works, ['Symphony No. 9 in D minor, Op. 125']);
      expect(roundTripped.movements, ['4/4. IV. Presto – Allegro assai']);
      expect(roundTripped.groupings, ['Late Period', 'Choral']);
      expect(roundTripped.genres, ['Classical', 'Orchestral']);
      expect(roundTripped.played, DateTime.utc(2026, 3, 14, 18, 30));

      final copied = track.copyWith(userRating: 3, starred: '');
      expect(copied.userRating, 3);
      expect(copied.isStarred, isFalse);
      expect(copied.bitDepth, 24);
      expect(copied.contributors, hasLength(2));
    });

    test('Track parses string ISRC and string genres/works/movements', () {
      final track = Track.fromJson({
        'id': 'tr-str',
        'title': 'Single ISRC',
        'isrc': 'USABC1234567',
        'genres': ['Electronic', 'Ambient'],
        'works': ['Work A'],
        'movements': ['Movement I'],
        'explicitStatus': 'clean',
      });
      expect(track.isrc, ['USABC1234567']);
      expect(track.genres, ['Electronic', 'Ambient']);
      expect(track.works, ['Work A']);
      expect(track.movements, ['Movement I']);
      expect(track.isExplicit, isFalse);
    });

    test('Album parses discTitles, userRating, starred, explicitStatus and round-trips', () {
      final album = Album.fromJson({
        'id': 'al-disc',
        'name': 'The Wall',
        'artist': 'Pink Floyd',
        'userRating': 5,
        'starred': '2026-01-01T00:00:00Z',
        'explicitStatus': 'explicit',
        'discTitles': [
          {'disc': 1, 'title': 'Act I'},
          {'disc': 2, 'title': 'Act II'},
        ],
      });
      expect(album.discTitles, {1: 'Act I', 2: 'Act II'});
      expect(album.userRating, 5);
      expect(album.isStarred, isTrue);
      expect(album.isExplicit, isTrue);

      final rt = Album.fromJson(album.toJson());
      expect(rt.discTitles, {1: 'Act I', 2: 'Act II'});
      expect(rt.userRating, 5);
      expect(rt.isExplicit, isTrue);
    });

    test('Artist parses userRating and starred', () {
      final artist = Artist.fromJson({
        'id': 'ar-1',
        'name': 'Radiohead',
        'albumCount': 9,
        'userRating': 4,
        'starred': '2026-02-02T00:00:00Z',
      });
      expect(artist.userRating, 4);
      expect(artist.isStarred, isTrue);
      final updated = artist.copyWith(userRating: 5, starred: '');
      expect(updated.userRating, 5);
      expect(updated.isStarred, isFalse);
    });

    test('Bookmark, InternetRadioStation, PodcastChannel, ScrobbleEntry, NowPlayingEntry parse cleanly', () {
      final bm = Bookmark.fromJson({
        'position': 91500,
        'username': 'rain',
        'comment': 'Great solo',
        'created': '2026-03-01T10:00:00Z',
        'changed': '2026-03-02T11:00:00Z',
        'entry': {'id': 'tr-1', 'title': 'Solo Track', 'duration': 240},
      });
      expect(bm.position, 91500);
      expect(bm.username, 'rain');
      expect(bm.comment, 'Great solo');
      expect(bm.entry.id, 'tr-1');

      final radio1 = InternetRadioStation.fromJson({
        'id': 'rad-1',
        'name': 'SomaFM Groove Salad',
        'streamUrl': 'https://ice.somafm.com/groovesalad',
        'homePageUrl': 'https://somafm.com/groovesalad/',
      });
      expect(radio1.homePageUrl, 'https://somafm.com/groovesalad/');
      final radio2 = InternetRadioStation.fromJson({
        'id': 'rad-2',
        'name': 'NTS 1',
        'streamUrl': 'https://stream.nts.live/1',
        'homepageUrl': 'https://www.nts.live',
      });
      expect(radio2.homePageUrl, 'https://www.nts.live');

      final channel = PodcastChannel.fromJson({
        'id': 'pod-1',
        'url': 'https://feeds.example.com/music.xml',
        'title': 'Music Nerds',
        'description': 'Deep dives into albums',
        'coverArt': 'pod-art-1',
        'status': 'completed',
        'episode': [
          {
            'id': 'ep-1',
            'streamId': 'st-1',
            'channelId': 'pod-1',
            'title': 'Episode 1',
            'description': 'First show',
            'publishDate': '2026-03-10T09:00:00Z',
            'status': 'completed',
            'duration': 3600,
            'bitRate': 128,
            'suffix': 'mp3',
            'coverArt': 'pod-art-1',
          },
        ],
      });
      expect(channel.id, 'pod-1');
      expect(channel.episodes, hasLength(1));
      final epTrack = channel.episodes.first.track;
      expect(epTrack.id, 'st-1');
      expect(epTrack.title, 'Episode 1');
      expect(epTrack.duration, 3600);

      final onzokuScrobble = ScrobbleEntry.fromJson({
        'mediaFileId': 'tr-77',
        'time': '2026-03-15T20:15:00Z',
      });
      expect(onzokuScrobble.mediaFileId, 'tr-77');
      expect(onzokuScrobble.playedAt, DateTime.utc(2026, 3, 15, 20, 15));

      final richScrobble = ScrobbleEntry.fromJson({
        'entry': {'id': 'tr-88', 'title': 'Nightfall'},
        'playedAt': '2026-03-15T21:00:00Z',
        'username': 'rain',
        'client': 'Kikite',
      });
      expect(richScrobble.mediaFileId, 'tr-88');
      expect(richScrobble.entry?.title, 'Nightfall');
      expect(richScrobble.username, 'rain');
      expect(richScrobble.client, 'Kikite');

      final nowPlaying = NowPlayingEntry.fromJson({
        'id': 'tr-55',
        'title': 'Currently Spinning',
        'artist': 'Boards of Canada',
        'username': 'rain',
        'minutesAgo': 2,
        'playerId': 42,
        'playerName': 'Kikite Desktop',
      });
      expect(nowPlaying.track.id, 'tr-55');
      expect(nowPlaying.username, 'rain');
      expect(nowPlaying.minutesAgo, 2);
      expect(nowPlaying.playerId, 42);
      expect(nowPlaying.playerName, 'Kikite Desktop');
    });
  });

  group('SmartPlaylistRules nested rule groups', () {
    test('recursive groups round-trip without dropping any nested conditions', () {
      final originalJson = <String, dynamic>{
        'match': 'all',
        'conditions': [
          {'field': 'rating', 'op': 'gte', 'value': 4},
        ],
        'groups': [
          {
            'match': 'any',
            'conditions': [
              {'field': 'genre', 'op': 'contains', 'value': 'Jazz'},
              {'field': 'genre', 'op': 'contains', 'value': 'Ambient'},
            ],
            'groups': [
              {
                'match': 'all',
                'conditions': [
                  {'field': 'year', 'op': 'gte', 'value': 2010},
                  {'field': 'starred', 'op': 'is', 'value': true},
                ],
              },
            ],
          },
        ],
      };

      final parsed = SmartPlaylistRules.fromJson(originalJson);
      expect(parsed.match, 'all');
      expect(parsed.conditions, hasLength(1));
      expect(parsed.groups, hasLength(1));
      expect(parsed.groups.first.match, 'any');
      expect(parsed.groups.first.conditions, hasLength(2));
      expect(parsed.groups.first.groups, hasLength(1));
      expect(parsed.groups.first.groups.first.conditions, hasLength(2));

      final serialized = parsed.toJson();
      final reparsed = SmartPlaylistRules.fromJson(serialized);
      expect(reparsed.toJson(), equals(serialized));
      expect(
        reparsed.groups.first.groups.first.conditions[1].field,
        'starred',
      );
      expect(
        reparsed.groups.first.groups.first.conditions[1].value,
        true,
      );

      final summary = summarizeSmartPlaylistRules(reparsed);
      expect(summary, contains('rating >= 4'));
      expect(summary, contains('genre contains Jazz'));
      expect(summary, contains('genre contains Ambient'));
      expect(summary, contains('year >= 2010'));
      expect(summary, contains('starred = true'));
    });
  });

  group('SubsonicClient Wave 3A endpoints', () {
    test('setRating clamps to 0..5 and calls setRating.view', () async {
      final requests = <Uri>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          requests.add(req.url);
          return _okResponse({});
        }),
      );

      await client.setRating('tr-1', 4);
      await client.setRating('tr-1', 99);
      await client.setRating('tr-1', -3);

      expect(requests, hasLength(3));
      expect(requests[0].path, endsWith('/rest/setRating.view'));
      expect(requests[0].queryParameters['id'], 'tr-1');
      expect(requests[0].queryParameters['rating'], '4');
      expect(requests[1].queryParameters['rating'], '5');
      expect(requests[2].queryParameters['rating'], '0');
    });

    test('createShare and updateShare send password only when provided', () async {
      final requests = <Uri>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          requests.add(req.url);
          return _okResponse({
            'shares': {
              'share': [
                {
                  'id': 'sh-1',
                  'url': 'https://music.example.test/share/sh-1',
                  'description': 'Mix',
                  'hasPassword': true,
                },
              ],
            },
          });
        }),
      );

      await client.createShare(ids: ['tr-1'], description: 'No pass');
      await client.createShare(
        ids: ['tr-1'],
        description: 'With pass',
        password: 'secret',
      );
      await client.updateShare(id: 'sh-1', description: 'Keep pass');
      await client.updateShare(id: 'sh-1', password: '');
      await client.updateShare(id: 'sh-1', password: 'newpass');

      expect(requests[0].queryParameters.containsKey('password'), isFalse);
      expect(requests[1].queryParameters['password'], 'secret');
      expect(requests[2].queryParameters.containsKey('password'), isFalse);
      expect(requests[3].queryParameters.containsKey('password'), isTrue);
      expect(requests[3].queryParameters['password'], '');
      expect(requests[4].queryParameters['password'], 'newpass');
    });

    test('getScrobbles and getNowPlaying parse responses and pass params', () async {
      final requests = <Uri>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          requests.add(req.url);
          if (req.url.path.endsWith('/getScrobbles.view')) {
            return _okResponse({
              'scrobbles': {
                'scrobble': [
                  {'mediaFileId': 'tr-1', 'time': '2026-03-15T12:00:00Z'},
                ],
              },
            });
          }
          if (req.url.path.endsWith('/getNowPlaying.view')) {
            return _okResponse({
              'nowPlaying': {
                'entry': [
                  {
                    'id': 'tr-2',
                    'title': 'Live Track',
                    'username': 'rain',
                    'minutesAgo': 1,
                    'playerId': 7,
                    'playerName': 'Kikite',
                  },
                ],
              },
            });
          }
          return _okResponse({});
        }),
      );

      final scrobbles = await client.getScrobbles(count: 25, offset: 5, id: 'tr-1');
      expect(scrobbles, hasLength(1));
      expect(scrobbles.first.mediaFileId, 'tr-1');
      expect(requests[0].queryParameters['limit'], '25');
      expect(requests[0].queryParameters['offset'], '5');
      expect(requests[0].queryParameters['id'], 'tr-1');

      final playing = await client.getNowPlaying();
      expect(playing, hasLength(1));
      expect(playing.first.track.id, 'tr-2');
      expect(playing.first.playerName, 'Kikite');
    });

    test('bookmarks, internet radio, and podcast endpoints hit expected OpenSubsonic paths', () async {
      final requests = <Uri>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          requests.add(req.url);
          final p = req.url.path;
          if (p.endsWith('/getBookmarks.view')) {
            return _okResponse({
              'bookmarks': {
                'bookmark': [
                  {
                    'position': 42000,
                    'username': 'rain',
                    'comment': 'Resume here',
                    'entry': {'id': 'tr-1', 'title': 'Long Mix'},
                  },
                ],
              },
            });
          }
          if (p.endsWith('/getInternetRadioStations.view')) {
            return _okResponse({
              'internetRadioStations': {
                'internetRadioStation': [
                  {
                    'id': 'rad-1',
                    'name': 'KEXP',
                    'streamUrl': 'https://kexp.stream/1',
                    'homePageUrl': 'https://kexp.org',
                  },
                ],
              },
            });
          }
          if (p.endsWith('/getPodcasts.view')) {
            return _okResponse({
              'podcasts': {
                'channel': [
                  {
                    'id': 'ch-1',
                    'url': 'https://feeds.example.com/a.xml',
                    'title': 'Show A',
                    'status': 'completed',
                    'episode': [
                      {'id': 'ep-1', 'streamId': 'st-1', 'title': 'Ep 1'},
                    ],
                  },
                ],
              },
            });
          }
          if (p.endsWith('/getNewestPodcasts.view')) {
            return _okResponse({
              'newestPodcasts': {
                'episode': [
                  {'id': 'ep-2', 'streamId': 'st-2', 'title': 'Latest Ep'},
                ],
              },
            });
          }
          return _okResponse({});
        }),
      );

      final bookmarks = await client.getBookmarks();
      expect(bookmarks, hasLength(1));
      expect(bookmarks.first.position, 42000);
      await client.createBookmark('tr-1', 60000, comment: 'Part 2');
      await client.deleteBookmark('tr-1');

      final stations = await client.getInternetRadioStations();
      expect(stations, hasLength(1));
      expect(stations.first.name, 'KEXP');
      await client.createInternetRadioStation(
        streamUrl: 'https://kexp.stream/1',
        name: 'KEXP',
        homepageUrl: 'https://kexp.org',
      );
      await client.updateInternetRadioStation(
        id: 'rad-1',
        streamUrl: 'https://kexp.stream/2',
        name: 'KEXP HD',
      );
      await client.deleteInternetRadioStation('rad-1');

      final channels = await client.getPodcasts(includeEpisodes: false, id: 'ch-1');
      expect(channels, hasLength(1));
      final newest = await client.getNewestPodcasts(count: 10);
      expect(newest, hasLength(1));
      expect(newest.first.id, 'ep-2');
      await client.refreshPodcasts();
      await client.createPodcastChannel('https://feeds.example.com/new.xml');
      await client.deletePodcastChannel('ch-1');
      await client.downloadPodcastEpisode('ep-1');
      await client.deletePodcastEpisode('ep-1');

      expect(
        requests.map((u) => u.path.split('/').last).toList(),
        [
          'getBookmarks.view',
          'createBookmark.view',
          'deleteBookmark.view',
          'getInternetRadioStations.view',
          'createInternetRadioStation.view',
          'updateInternetRadioStation.view',
          'deleteInternetRadioStation.view',
          'getPodcasts.view',
          'getNewestPodcasts.view',
          'refreshPodcasts.view',
          'createPodcastChannel.view',
          'deletePodcastChannel.view',
          'downloadPodcastEpisode.view',
          'deletePodcastEpisode.view',
        ],
      );
      expect(requests[1].queryParameters['position'], '60000');
      expect(requests[1].queryParameters['comment'], 'Part 2');
      expect(requests[7].queryParameters['includeEpisodes'], 'false');
      expect(requests[7].queryParameters['id'], 'ch-1');
      expect(requests[8].queryParameters['count'], '10');
    });

    test('musicFolderId is forwarded across library and search endpoints', () async {
      final requests = <Uri>[];
      final client = SubsonicClient(
        _testServer,
        httpClient: MockClient((req) async {
          requests.add(req.url);
          return _okResponse({});
        }),
      );

      await client.getAlbumList2(type: 'highest', musicFolderId: 'mf-2');
      await client.getArtists(musicFolderId: 'mf-2');
      await client.getRandomSongs(size: 10, musicFolderId: 'mf-2');
      await client.getSongsByGenre('Jazz', musicFolderId: 'mf-2');
      await client.search3('miles', musicFolderId: 'mf-2');
      await client.search3Paged('miles', musicFolderId: 'mf-2');

      expect(requests, hasLength(6));
      for (final uri in requests) {
        expect(uri.queryParameters['musicFolderId'], 'mf-2');
      }
      expect(requests[0].queryParameters['type'], 'highest');
    });
  });

  group('Playlist maintenance & multi-disc helpers', () {
    const t1 = Track(
      id: 't1',
      title: 'Beta',
      artist: 'Zeta',
      album: 'Album B',
      year: 2021,
      duration: 200,
      userRating: 3,
      discNumber: 1,
      track: 1,
    );
    const t2 = Track(
      id: 't2',
      title: 'Alpha',
      artist: 'Aardvark',
      album: 'Album A',
      year: 2024,
      duration: 150,
      userRating: 5,
      discNumber: 1,
      track: 2,
    );
    const t3 = Track(
      id: 't3',
      title: 'Gamma',
      artist: 'Mid',
      album: 'Album C',
      year: 2018,
      duration: 300,
      userRating: 1,
      discNumber: 2,
      track: 1,
    );

    test('findDuplicatePlaylistIndices preserves first occurrence', () {
      expect(findDuplicatePlaylistIndices([t1, t2, t1, t3, t2, t1]), [2, 4, 5]);
      expect(findDuplicatePlaylistIndices([t1, t2, t3]), isEmpty);
    });

    test('partitionDuplicateSongIds separates duplicates and unique IDs', () {
      final res = partitionDuplicateSongIds(
        ['t1', 't2'],
        ['t2', 't3', 't1', 't4'],
      );
      expect(res.duplicateCount, 2);
      expect(res.uniqueNewIds, ['t3', 't4']);
    });

    test('sortPlaylistTracks supports all sort fields ascending and descending', () {
      final list = [t1, t2, t3];
      expect(
        sortPlaylistTracks(list, PlaylistSortField.title, ascending: true)
            .map((t) => t.id),
        ['t2', 't1', 't3'],
      );
      expect(
        sortPlaylistTracks(list, PlaylistSortField.title, ascending: false)
            .map((t) => t.id),
        ['t3', 't1', 't2'],
      );
      expect(
        sortPlaylistTracks(list, PlaylistSortField.artist, ascending: true)
            .map((t) => t.id),
        ['t2', 't3', 't1'],
      );
      expect(
        sortPlaylistTracks(list, PlaylistSortField.album, ascending: true)
            .map((t) => t.id),
        ['t2', 't1', 't3'],
      );
      expect(
        sortPlaylistTracks(list, PlaylistSortField.year, ascending: true)
            .map((t) => t.id),
        ['t3', 't1', 't2'],
      );
      expect(
        sortPlaylistTracks(list, PlaylistSortField.rating, ascending: false)
            .map((t) => t.id),
        ['t2', 't1', 't3'],
      );
      expect(
        sortPlaylistTracks(list, PlaylistSortField.duration, ascending: true)
            .map((t) => t.id),
        ['t2', 't1', 't3'],
      );
    });

    test('buildAlbumTrackListItems emits disc headers only for multi-disc albums', () {
      final singleDisc = buildAlbumTrackListItems(
        [t1, t2],
        [0, 1],
        const {},
      );
      expect(singleDisc.whereType<AlbumDiscHeaderItem>(), isEmpty);
      expect(singleDisc.whereType<AlbumTrackEntryItem>().map((e) => e.songIndex), [0, 1]);

      final multiDisc = buildAlbumTrackListItems(
        [t1, t2, t3],
        [0, 1, 2],
        const {1: 'Opening Night', 2: 'Encore'},
      );
      expect(multiDisc, hasLength(5));
      expect((multiDisc[0] as AlbumDiscHeaderItem).label, 'Disc 1 — Opening Night');
      expect((multiDisc[1] as AlbumTrackEntryItem).songIndex, 0);
      expect((multiDisc[2] as AlbumTrackEntryItem).songIndex, 1);
      expect((multiDisc[3] as AlbumDiscHeaderItem).label, 'Disc 2 — Encore');
      expect((multiDisc[4] as AlbumTrackEntryItem).songIndex, 2);

      final untitledDisc = buildAlbumTrackListItems(
        [t1, t3],
        [0, 1],
        const {},
      );
      expect((untitledDisc[0] as AlbumDiscHeaderItem).label, 'Disc 1');
      expect((untitledDisc[2] as AlbumDiscHeaderItem).label, 'Disc 2');
    });
  });
}
