import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/downloads/download_storage.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:path/path.dart' as p;

import '../helpers/fake_player_service.dart';

void main() {
  const server = ServerConfig(
    id: 'srv-1',
    name: 'Test Server',
    baseUrl: 'http://127.0.0.1:4500',
    authMode: AuthMode.apiKey,
    username: 'rapid',
    credential: 'secret-key',
    isActive: true,
  );

  late Directory tempRoot;
  late AppDatabase db;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('kikite_dl_test_');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  Track makeTrack(String id, {int size = 1024, String suffix = 'flac'}) => Track(
    id: id,
    title: 'Track $id',
    artist: 'Artist $id',
    album: 'Album 1',
    albumId: 'al-1',
    coverArt: 'cv-$id',
    duration: 180,
    bitRate: 900,
    suffix: suffix,
    size: size,
  );

  group('DownloadStorage HTTP Range resume', () {
    test('resumes partial .part file using Range 206', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));

      final payload = List<int>.generate(64, (i) => (i * 7) & 0xFF);
      var sawRangeHeader = '';
      unawaited(
        server.forEach((req) async {
          final range = req.headers.value(HttpHeaders.rangeHeader);
          if (range != null && range.startsWith('bytes=20-')) {
            sawRangeHeader = range;
            req.response.statusCode = HttpStatus.partialContent;
            req.response.headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes 20-${payload.length - 1}/${payload.length}',
            );
            req.response.contentLength = payload.length - 20;
            req.response.add(payload.sublist(20));
          } else {
            req.response.statusCode = HttpStatus.ok;
            req.response.contentLength = payload.length;
            req.response.add(payload);
          }
          await req.response.close();
        }),
      );

      final finalPath = p.join(tempRoot.path, 'audio.flac');
      final partFile = File('$finalPath.part');
      await partFile.writeAsBytes(payload.sublist(0, 20), flush: true);

      final client = http.Client();
      addTearDown(client.close);
      final res = await DownloadStorage.downloadToFile(
        client: client,
        uri: Uri.parse('http://127.0.0.1:${server.port}/stream'),
        finalPath: finalPath,
        cancelToken: DownloadTransferCancelToken(),
      );

      expect(sawRangeHeader, 'bytes=20-');
      expect(res.bytes, payload.length);
      expect(File(finalPath).readAsBytesSync(), payload);
      expect(partFile.existsSync(), isFalse);
    });
  });

  group('DownloadManager & offline integration', () {
    test(
      'downloads track + cover + lyrics, enforces LRU cap, backfills missing lyrics, and feeds offline PlaybackController',
      () async {
        var capMb = 0; // unlimited initially
        final audioPayload = List<int>.generate(600 * 1024, (i) => i & 0xFF);
        final coverPayload = <int>[137, 80, 78, 71, 1, 2, 3, 4];
        var lyricsCalls = 0;
        var serveLyrics = false;
        final mockHttpServer = await HttpServer.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        addTearDown(() => mockHttpServer.close(force: true));
        unawaited(
          mockHttpServer.forEach((req) async {
            if (req.uri.path.contains('/rest/getLyricsBySongId')) {
              lyricsCalls++;
              final body = jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'lyricsList': {
                    'structuredLyrics': serveLyrics
                        ? [
                            {
                              'lang': 'eng',
                              'synced': true,
                              'source': 'lrc.red',
                              'line': [
                                {'start': 0, 'value': 'Offline hello'},
                              ],
                            },
                          ]
                        : [],
                  },
                },
              });
              req.response.statusCode = 200;
              req.response.headers.contentType = ContentType.json;
              req.response.write(body);
            } else {
              req.response.statusCode = 404;
            }
            await req.response.close();
          }),
        );
        final subClient = SubsonicClient(
          server.copyWith(
            baseUrl: 'http://127.0.0.1:${mockHttpServer.port}',
          ),
        );

        http.Client createHttp() => MockClient.streaming((req, _) async {
          final path = req.url.path;
          if (path.contains('/rest/stream')) {
            return http.StreamedResponse(
              Stream.value(audioPayload),
              200,
              headers: {'content-length': '${audioPayload.length}'},
            );
          }
          if (path.contains('/rest/getCoverArt')) {
            return http.StreamedResponse(
              Stream.value(coverPayload),
              200,
              headers: {'content-length': '${coverPayload.length}'},
            );
          }
          return http.StreamedResponse(const Stream.empty(), 404);
        });

        DownloadsState latest = const DownloadsState();
        final mgr = DownloadManager(
          db: db,
          getServer: () => server,
          getClient: () => subClient,
          getQualityPreset: () => AudioQualityPreset.max,
          getCapMb: () => capMb,
          resolveRootDir: () async => tempRoot.path,
          createHttpClient: createHttp,
          onStateChanged: (s) => latest = s,
        );
        addTearDown(mgr.dispose);

        await mgr.bindServer(server);
        final t1 = makeTrack('t1');
        final t2 = makeTrack('t2');
        await mgr.enqueueAlbum(
          const Album(id: 'al-1', name: 'Album 1', artist: 'Artist'),
          [t1, t2],
        );

        // Wait until both tracks complete cleanly.
        for (var i = 0; i < 40 && mgr.state.completedTracks.length < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }

        expect(mgr.state.completedTracks, hasLength(2));
        expect(mgr.state.albums, hasLength(1));
        expect(latest.isTrackDownloaded('t1'), isTrue);
        expect(latest.localAudioPath('t1'), isNotNull);
        expect(latest.localCoverPathFor('cv-t1'), isNotNull);
        expect(mgr.state.missingLyricsCount, 2);

        // Backfill missing lyrics cleanly via SubsonicClient.
        serveLyrics = true;
        final updated = await mgr.backfillMissingLyrics();
        expect(updated, 2);
        expect(lyricsCalls, greaterThanOrEqualTo(2));
        await Future<void>.delayed(const Duration(milliseconds: 25));
        expect(mgr.state.missingLyricsCount, 0);
        expect(
          mgr.state.tracks['t1']?.decodeLyrics().first.lines.first.value,
          'Offline hello',
        );

        // PlaybackController resolves local offline path with DOWNLOADED badge even with no network.
        final player = FakePlayerService();
        final playedIds = <String>[];
        final playback = PlaybackController(
          player: player,
          getServer: () => null, // simulate offline / disconnected
          getClient: () => null,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getLocalAudioPath: (id) => mgr.state.localAudioPath(id),
          getLocalCoverPath: (t) => mgr.state.localCoverPathFor(t.coverArt),
          onLocalTrackPlayed: playedIds.add,
        );
        addTearDown(playback.dispose);

        await playback.playTrack(t1);
        expect(player.sources, hasLength(1));
        expect(player.sources.first.isLocalFile, isTrue);
        expect(
          player.sources.first.quality.source,
          PlaybackSource.download,
        );
        expect(playback.state.effectiveQuality?.chipLabel, 'DOWNLOADED');
        expect(playedIds, ['t1']);

        // Mark t2 as more recently played so t1 becomes oldest and is evicted by 1 MB cap (each track ~600 KB -> 1.2 MB total).
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await mgr.touchPlayed('t2');
        capMb = 1;
        final evicted = await mgr.enforceStorageCap();
        expect(evicted, 1);
        await Future<void>.delayed(const Duration(milliseconds: 25));
        expect(mgr.state.isTrackDownloaded('t1'), isFalse);
        expect(mgr.state.isTrackDownloaded('t2'), isTrue);
      },
    );
  });
}
