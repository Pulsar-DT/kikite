import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/desktop/discord_cover_resolver.dart';
import 'package:kikite/core/desktop/discord_rpc_service.dart';

void main() {
  const publicServer = ServerConfig(
    id: 'srv-pub',
    name: 'Onzoku Public',
    baseUrl: 'https://music.example.com',
    authMode: AuthMode.apiKey,
    username: 'alice',
    credential: 'key',
    isActive: true,
  );

  group('DiscordCoverResolver federated Listen-Along handling', () {
    test(
      'never queries getAlbumInfo2 with remote albumId and uses federated publicCover URL when supported',
      () async {
        final queriedIds = <String>[];
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getAlbumInfo2.view')) {
            final id = req.url.queryParameters['id'] ?? '';
            queriedIds.add(id);
            if (id == 'al-42') {
              // Local album that happens to share raw albumId with the remote server!
              return http.Response(
                jsonEncode({
                  'subsonic-response': {
                    'status': 'ok',
                    'version': '1.16.1',
                    'albumInfo': {
                      'largeImageUrl':
                          'https://music.example.com/rest/publicCover.view?id=al-42&token=local-wrong&size=384',
                    },
                  },
                }),
                200,
              );
            }
            if (id == 'fed:sess1:rtrack1') {
              return http.Response(
                jsonEncode({
                  'subsonic-response': {
                    'status': 'ok',
                    'version': '1.16.1',
                    'albumInfo': {
                      'largeImageUrl':
                          'https://music.example.com/rest/publicCover.view?id=fed%3Asess1%3Artrack1&token=fedtok&size=384',
                    },
                  },
                }),
                200,
              );
            }
          }
          return http.Response('not found', 404);
        });

        final resolver = DiscordCoverResolver(httpClient: mockHttp);
        final client = SubsonicClient(publicServer, httpClient: mockHttp);
        try {
          const fedTrack = Track(
            id: 'fed:sess1:rtrack1',
            title: 'Remote Song',
            artist: 'Remote Artist',
            album: 'Remote Album',
            albumId: 'al-42',
            coverArt: 'fed:sess1:rtrack1',
          );
          final fedUrl = await resolver.resolveCoverUrl(
            track: fedTrack,
            priority: DiscordImagePriority.server,
            server: publicServer,
            client: client,
          );
          expect(
            fedUrl,
            'https://music.example.com/rest/publicCover.view?id=fed%3Asess1%3Artrack1&token=fedtok&size=384',
          );
          expect(queriedIds, ['fed:sess1:rtrack1']);
          expect(queriedIds, isNot(contains('al-42')));

          // Local track with the same albumId resolves its own local cover without cache collision.
          const localTrack = Track(
            id: 'local-tr-1',
            title: 'Local Song',
            artist: 'Remote Artist',
            album: 'Remote Album',
            albumId: 'al-42',
            coverArt: 'al-42',
          );
          final localUrl = await resolver.resolveCoverUrl(
            track: localTrack,
            priority: DiscordImagePriority.server,
            server: publicServer,
            client: client,
          );
          expect(
            localUrl,
            'https://music.example.com/rest/publicCover.view?id=al-42&token=local-wrong&size=384',
          );
        } finally {
          resolver.dispose();
          client.close();
        }
      },
    );

    test(
      'falls through cleanly to MusicBrainz/CAA on federated getAlbumInfo2 miss without flagging transient error',
      () async {
        final queriedIds = <String>[];
        var mbzCalls = 0;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getAlbumInfo2.view')) {
            queriedIds.add(req.url.queryParameters['id'] ?? '');
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'failed',
                  'version': '1.16.1',
                  'error': {'code': 70, 'message': 'Data not found'},
                },
              }),
              200,
            );
          }
          if (req.url.host == 'musicbrainz.org') {
            mbzCalls++;
            if (req.url.queryParameters['query']?.contains('Unknown Album') ??
                false) {
              return http.Response(jsonEncode({'release-groups': []}), 200);
            }
            return http.Response(
              jsonEncode({
                'release-groups': [
                  {'id': '22222222-3333-4444-5555-666666666666'},
                ],
              }),
              200,
            );
          }
          if (req.url.host == 'coverartarchive.org') {
            return http.Response(
              jsonEncode({
                'images': [
                  {
                    'front': true,
                    'thumbnails': {
                      'large': 'https://archive.org/download/fed/front-500.jpg',
                    },
                  },
                ],
              }),
              200,
            );
          }
          return http.Response('not found', 404);
        });

        final resolver = DiscordCoverResolver(httpClient: mockHttp);
        final client = SubsonicClient(publicServer, httpClient: mockHttp);
        try {
          const fedTrack = Track(
            id: 'fed:sess2:rtrack2',
            title: 'Starlight',
            artist: 'Muse',
            album: 'Black Holes',
            albumId: 'remote-al-999',
            coverArt: 'fed:sess2:rtrack2',
          );
          final url = await resolver.resolveCoverUrl(
            track: fedTrack,
            priority: DiscordImagePriority.server,
            server: publicServer,
            client: client,
          );
          expect(url, 'https://archive.org/download/fed/front-500.jpg');
          expect(queriedIds, ['fed:sess2:rtrack2']);
          expect(queriedIds, isNot(contains('remote-al-999')));
          expect(mbzCalls, 1);

          // Definitive MBZ miss after expected federated getAlbumInfo2 miss must be cached (not treated as transient).
          const missingFedTrack = Track(
            id: 'fed:sess2:rtrack3',
            title: 'Mystery',
            artist: 'Nobody',
            album: 'Unknown Album',
            albumId: 'remote-al-1000',
            coverArt: 'fed:sess2:rtrack3',
          );
          final miss1 = await resolver.resolveCoverUrl(
            track: missingFedTrack,
            priority: DiscordImagePriority.server,
            server: publicServer,
            client: client,
          );
          final miss2 = await resolver.resolveCoverUrl(
            track: missingFedTrack,
            priority: DiscordImagePriority.server,
            server: publicServer,
            client: client,
          );
          expect(miss1, isNull);
          expect(miss2, isNull);
          expect(mbzCalls, 2);
        } finally {
          resolver.dispose();
          client.close();
        }
      },
    );

    test(
      'uses public HTTP coverArt directly when albumId is empty or track is federated',
      () async {
        var httpCalls = 0;
        final mockHttp = MockClient((req) async {
          httpCalls++;
          return http.Response('unexpected', 500);
        });

        final resolver = DiscordCoverResolver(httpClient: mockHttp);
        final client = SubsonicClient(publicServer, httpClient: mockHttp);
        try {
          const directEmptyAlbum = Track(
            id: 'tr-direct',
            title: 'Direct Art',
            artist: 'Artist',
            album: 'Album',
            albumId: '',
            coverArt:
                'https://music.example.com/rest/publicCover.view?id=mf-1&token=tok1&size=512',
          );
          final url1 = await resolver.resolveCoverUrl(
            track: directEmptyAlbum,
            priority: DiscordImagePriority.server,
            server: publicServer,
            client: client,
          );
          expect(
            url1,
            'https://music.example.com/rest/publicCover.view?id=mf-1&token=tok1&size=512',
          );

          const directFedTrack = Track(
            id: 'fed:sess3:rtrack9',
            title: 'Federated Direct Art',
            artist: 'Remote Artist',
            album: 'Remote Album',
            albumId: 'remote-al-5',
            coverArt:
                'https://remote.example.com/rest/publicCover.view?id=al-5&token=remtok&size=512',
          );
          final url2 = await resolver.resolveCoverUrl(
            track: directFedTrack,
            priority: DiscordImagePriority.server,
            server: publicServer,
            client: client,
          );
          expect(
            url2,
            'https://remote.example.com/rest/publicCover.view?id=al-5&token=remtok&size=512',
          );
          expect(httpCalls, 0);
        } finally {
          resolver.dispose();
          client.close();
        }
      },
    );
  });
}
