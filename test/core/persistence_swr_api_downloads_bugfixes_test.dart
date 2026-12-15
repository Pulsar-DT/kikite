import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/cache/swr_notifier.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/lyrics/lyrics_engine.dart';
import 'package:kikite/core/mobile/android_auto_service.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:path/path.dart' as p;

class _HangingBodyClient extends http.BaseClient {
  final StreamController<List<int>> bodyController =
      StreamController<List<int>>();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(bodyController.stream, 200);
  }

  @override
  void close() {
    if (!bodyController.isClosed) {
      unawaited(bodyController.close());
    }
    super.close();
  }
}

class _ServerBumpNotifier extends Notifier<ServerConfig> {
  _ServerBumpNotifier(this._initial);
  final ServerConfig _initial;

  @override
  ServerConfig build() => _initial;

  void update(ServerConfig next) => state = next;
}

class _TestSwrNotifier extends StaleWhileRevalidateNotifier<List<String>> {
  _TestSwrNotifier(this._remoteFetcher)
    : super(minRevalidateInterval: Duration.zero);

  final Future<List<String>> Function(ServerConfig srv, SubsonicClient client)
  _remoteFetcher;

  @override
  String get cacheKey => 'testSwrRace';

  @override
  List<String> get emptyValue => const [];

  @override
  List<String> decodePayload(Object? decoded) =>
      decoded is List ? decoded.map((e) => e.toString()).toList() : const [];

  @override
  Object? encodePayload(List<String> value) => value;

  @override
  Future<List<String>> fetchRemote(ServerConfig srv, SubsonicClient client) =>
      _remoteFetcher(srv, client);
}

void main() {
  const baseServer = ServerConfig(
    id: 'srv-1',
    name: 'Test Server',
    baseUrl: 'https://music.example.com',
    authMode: AuthMode.apiKey,
    username: 'alice',
    credential: 'secret-key',
    isActive: true,
    extensions: [
      OpenSubsonicExtension(name: 'songLyrics', versions: [1, 2]),
    ],
  );

  group('1. probeServer network error rethrow & extensionsProbed', () {
    test('rethrows network error during getOpenSubsonicExtensions', () async {
      final mock = MockClient((req) async {
        if (req.url.path.endsWith('/ping.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'openSubsonic': true,
                'type': 'onzoku',
                'serverVersion': '1.0.0',
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/getOpenSubsonicExtensions.view')) {
          throw const SocketException('Connection reset');
        }
        return http.Response('{}', 200);
      });
      final client = SubsonicClient(baseServer, httpClient: mock);
      await expectLater(
        client.probeServer(),
        throwsA(
          isA<SubsonicException>().having((e) => e.isNetworkError, 'net', true),
        ),
      );
    });

    test('sets extensionsProbed=false on non-network API error', () async {
      final mock = MockClient((req) async {
        if (req.url.path.endsWith('/ping.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'openSubsonic': true,
                'type': 'classic',
                'serverVersion': '1.0',
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/getOpenSubsonicExtensions.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'failed',
                'error': {'code': 70, 'message': 'Unsupported'},
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/tokenInfo.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'tokenInfo': {'username': 'alice'},
              },
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/getUser.view')) {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'user': {'username': 'alice', 'adminRole': true},
              },
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      });
      final client = SubsonicClient(baseServer, httpClient: mock);
      final probe = await client.probeServer();
      expect(probe.extensionsProbed, isFalse);
      expect(probe.isAdmin, isTrue);
    });
  });

  group('2. uploadFile & finalizeUploadBatch timeout stream handling', () {
    test('uploadFile times out cleanly without StateError', () async {
      final hanging = _HangingBodyClient();
      addTearDown(hanging.close);
      final client = SubsonicClient(baseServer, httpClient: hanging);
      await expectLater(
        client.uploadFile(
          filename: 'track.flac',
          bytes: [1, 2, 3, 4],
          responseTimeout: const Duration(milliseconds: 50),
        ),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.isNetworkError, 'isNetworkError', true)
              .having((e) => e.message, 'message', contains('timed out')),
        ),
      );
    });

    test('finalizeUploadBatch times out cleanly without StateError', () async {
      final hanging = _HangingBodyClient();
      addTearDown(hanging.close);
      final client = SubsonicClient(baseServer, httpClient: hanging);
      await expectLater(
        client.finalizeUploadBatch(
          batchId: 'batch-1',
          requestTimeout: const Duration(milliseconds: 50),
        ),
        throwsA(
          isA<SubsonicException>()
              .having((e) => e.isNetworkError, 'isNetworkError', true)
              .having((e) => e.message, 'message', contains('timed out')),
        ),
      );
    });
  });

  group('3. updateOnzokuDiscordPresence clearToken payload', () {
    test('sends empty token and omits clearToken when clearToken=true', () async {
      Map<String, dynamic>? captured;
      final mock = MockClient((req) async {
        captured = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'discordPresence': {'enabled': false, 'hasToken': false},
            },
          }),
          200,
        );
      });
      final client = SubsonicClient(baseServer, httpClient: mock);
      await client.updateOnzokuDiscordPresence(
        enabled: false,
        clearToken: true,
      );
      expect(captured, isNotNull);
      expect(captured!['token'], '');
      expect(captured!.containsKey('clearToken'), isFalse);
    });
  });

  group('4. normalizeServerUrl & Uri.tryParse safety', () {
    test('normalizes scheme case-insensitively and strips slashes after /rest', () {
      expect(
        normalizeServerUrl('HTTPS://Music.Example.com///rest///'),
        'https://Music.Example.com',
      );
      expect(
        normalizeServerUrl('HTTP://localhost:4533/sub/REST/'),
        'http://localhost:4533/sub',
      );
    });

    test('auth URI builders return null on malformed URLs', () {
      const badServer = ServerConfig(
        id: 'bad',
        name: 'Bad',
        baseUrl: 'http://[::1',
        authMode: AuthMode.apiKey,
        username: 'u',
        credential: 'k',
      );
      expect(buildCoverArtUri(badServer, 'c1'), isNull);
      expect(buildStreamUri(badServer, 't1'), isNull);
      expect(buildPublicShareCoverUri('http://[::1', 's1', 'c1'), isNull);
      expect(buildPublicShareStreamUri('http://[::1', 's1', 't1'), isNull);
    });

    test('SubsonicClient throws SubsonicException on malformed URL', () async {
      const badServer = ServerConfig(
        id: 'bad',
        name: 'Bad',
        baseUrl: 'http://[::1',
        authMode: AuthMode.apiKey,
        username: 'u',
        credential: 'k',
      );
      final client = SubsonicClient(badServer);
      await expectLater(
        client.call('ping'),
        throwsA(
          isA<SubsonicException>().having((e) => e.isNetworkError, 'net', true),
        ),
      );
      expect(
        () => client.buildSharedSessionEventsUri('s1'),
        throwsA(isA<SubsonicException>()),
      );
    });
  });

  group('5. OnzokuUserInviteResult path fallback & reset defaultKind', () {
    test('falls back to path and supports defaultKind=reset', () async {
      final mock = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'invite': {
                'token': 'tok-1',
                'username': 'bob',
                'path': '/reset/tok-1',
              },
            },
          }),
          200,
        );
      });
      final client = SubsonicClient(baseServer, httpClient: mock);
      final res = await client.createOnzokuUserResetLink(username: 'bob');
      expect(res.inviteUrl, '/reset/tok-1');
      expect(res.kind, 'reset');
      expect(res.isReset, isTrue);
    });
  });

  group('6. StaleWhileRevalidateNotifier cold-start L2->L1 race', () {
    test('still revalidates when build() re-runs on L1 before first revalidation finishes', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.writeUiCache(
        'srv-1::alice',
        'testSwrRace',
        jsonEncode(['stale-item']),
      );

      final firstFetchGate = Completer<void>();
      final secondFetchGate = Completer<void>();
      var fetchCount = 0;
      final provider = AsyncNotifierProvider<_TestSwrNotifier, List<String>>(
        () => _TestSwrNotifier((srv, client) async {
          fetchCount++;
          if (fetchCount == 1) {
            await firstFetchGate.future;
          } else if (fetchCount == 2) {
            await secondFetchGate.future;
          }
          return const ['fresh-item'];
        }),
      );

      final mockClient = SubsonicClient(
        baseServer,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      final serverBump = NotifierProvider<_ServerBumpNotifier, ServerConfig>(
        () => _ServerBumpNotifier(baseServer),
      );
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          activeServerProvider.overrideWith((ref) => ref.watch(serverBump)),
          subsonicClientProvider.overrideWithValue(mockClient),
          isDeviceOfflineProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      // 1. Cold start hits L2, populates L1, and starts _revalidate (blocked on firstFetchGate).
      final initial = await container.read(provider.future);
      expect(initial, ['stale-item']);
      expect(fetchCount, 1);

      // 2. Trigger build() re-run on the SAME notifier (e.g. probe updates serverVersion)
      //    while L1 has the stale value and first revalidation has not finished yet.
      container
          .read(serverBump.notifier)
          .update(baseServer.copyWith(serverVersion: '2.0.0'));
      final rebuilt = await container.read(provider.future);
      expect(rebuilt, ['stale-item']);

      // Unblock both fetches; second revalidation completes and updates state to fresh-item.
      firstFetchGate.complete();
      secondFetchGate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(fetchCount, 2);
      expect(container.read(provider).asData?.value, ['fresh-item']);
    });
  });

  group('7. DownloadManager lyrics cache, server removal, Wi-Fi-only & backfill', () {
    late AppDatabase db;
    late Directory tempDir;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      tempDir = await Directory.systemTemp.createTemp('kikite_dl_fixes_');
    });

    tearDown(() async {
      await db.close();
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> seedCompletedTrack(
      String serverId,
      String trackId, {
      String? lyricsJson,
    }) async {
      final audioFile = File(p.join(tempDir.path, '${serverId}_$trackId.mp3'))
        ..writeAsBytesSync([1, 2, 3]);
      final coverFile = File(p.join(tempDir.path, '${serverId}_$trackId.jpg'))
        ..writeAsBytesSync([4, 5, 6]);
      final now = DateTime.now();
      await db.upsertDownloadedTrack(
        DownloadedTracksCompanion.insert(
          serverId: serverId,
          trackId: trackId,
          title: 'Song $trackId',
          artist: const Value('Artist'),
          album: const Value('Album'),
          localPath: Value(audioFile.path),
          coverPath: Value(coverFile.path),
          lyricsJson: Value(lyricsJson),
          status: const Value('completed'),
          fileBytes: const Value(3),
          bytesReceived: const Value(3),
          totalBytes: const Value(3),
          addedAt: Value(now),
          lastPlayedAt: Value(now),
          completedAt: Value(now),
          trackJson: jsonEncode(Track(id: trackId, title: 'Song $trackId').toJson()),
        ),
      );
    }

    test('updateCachedLyrics and clearCachedLyrics sync SQLite and DownloadsState', () async {
      await seedCompletedTrack('srv-1', 't1');
      final dm = DownloadManager(
        db: db,
        getServer: () => baseServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => tempDir.path,
      );
      addTearDown(dm.dispose);
      await dm.bindServer(baseServer);

      const lyrics = [
        StructuredLyrics(
          synced: true,
          lines: [LyricLine(start: 1000, value: 'Hello world')],
        ),
      ];
      await dm.updateCachedLyrics('t1', lyrics);
      expect(dm.state.tracks['t1']?.hasLyrics, isTrue);
      expect(dm.state.tracks['t1']?.decodeLyrics().first.lines.first.value, 'Hello world');
      final dbRow = await db.getDownloadedTrack('srv-1', 't1');
      expect(dbRow?.lyricsJson, isNotEmpty);

      await dm.clearCachedLyrics('t1');
      expect(dm.state.tracks['t1']?.hasLyrics, isFalse);
      final clearedRow = await db.getDownloadedTrack('srv-1', 't1');
      expect(clearedRow?.lyricsJson, isEmpty);
    });

    test('removeAllDownloadsForServer deletes files and DB rows even when unbound', () async {
      await seedCompletedTrack('srv-other', 't9');
      final audioPath = p.join(tempDir.path, 'srv-other_t9.mp3');
      final coverPath = p.join(tempDir.path, 'srv-other_t9.jpg');
      expect(File(audioPath).existsSync(), isTrue);
      expect(File(coverPath).existsSync(), isTrue);

      final dm = DownloadManager(
        db: db,
        getServer: () => baseServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => tempDir.path,
      );
      addTearDown(dm.dispose);
      await dm.bindServer(baseServer);

      await dm.removeAllDownloadsForServer('srv-other');
      expect(File(audioPath).existsSync(), isFalse);
      expect(File(coverPath).existsSync(), isFalse);
      expect(await db.loadDownloadedTracks('srv-other'), isEmpty);
    });

    test('updatePolicy(wifiOnlyDownloads: true) cancels active cellular transfers and sets waitingForWifi', () async {
      final hanging = _HangingBodyClient();
      addTearDown(hanging.close);
      final dm = DownloadManager(
        db: db,
        getServer: () => baseServer,
        getClient: () => SubsonicClient(baseServer, httpClient: hanging),
        getQualityPreset: () => AudioQualityPreset.max,
        createHttpClient: () => hanging,
        resolveRootDir: () async => tempDir.path,
        wifiOnlyDownloads: false,
        isOnWifi: () async => false,
      );
      addTearDown(dm.dispose);
      await dm.bindServer(baseServer);

      await dm.enqueueTracks(const [Track(id: 't1', title: 'Track 1')]);
      // Wait briefly for download to enter active state.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await dm.updatePolicy(wifiOnlyDownloads: true);
      expect(dm.state.waitingForWifi, isTrue);
      expect(dm.state.tracks['t1']?.status, DownloadTaskStatus.queued);
    });

    test('backfillMissingLyrics refreshes entries lacking cues when useEnhanced is enabled', () async {
      final lineSyncedOnly = jsonEncode([
        const StructuredLyrics(
          synced: true,
          lines: [LyricLine(start: 0, value: 'Line only')],
        ).toJson(),
      ]);
      await seedCompletedTrack('srv-1', 't1', lyricsJson: lineSyncedOnly);

      final mockClient = SubsonicClient(
        baseServer,
        httpClient: MockClient((req) async {
          return http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'lyricsList': {
                  'structuredLyrics': [
                    {
                      'synced': true,
                      'lang': 'en',
                      'line': [
                        {'start': 0, 'value': 'Word synced'},
                      ],
                      'cueLine': [
                        {
                          'index': 0,
                          'value': 'Word synced',
                          'cues': [
                            {'start': 0, 'end': 500, 'value': 'Word'},
                            {'start': 500, 'end': 1000, 'value': 'synced'},
                          ],
                        },
                      ],
                    },
                  ],
                },
              },
            }),
            200,
          );
        }),
      );

      final dm = DownloadManager(
        db: db,
        getServer: () => baseServer,
        getClient: () => mockClient,
        getQualityPreset: () => AudioQualityPreset.max,
        getUseSongLyricsV2: () => true,
        resolveRootDir: () async => tempDir.path,
      );
      addTearDown(dm.dispose);
      await dm.bindServer(baseServer);

      final filled = await dm.backfillMissingLyrics();
      expect(filled, 1);
      expect(dm.state.tracks['t1']?.decodeLyrics().any((l) => l.hasCues), isTrue);
    });
  });

  group('8. LyricCue missing byteStart/byteEnd prevents text duplication', () {
    test('defaults byteStart/byteEnd to -1 and does not duplicate line text', () {
      final cue1 = LyricCue.fromJson(const {'start': 0, 'end': 400, 'value': 'Hello'});
      final cue2 = LyricCue.fromJson(const {'start': 400, 'end': 900, 'value': 'world'});
      expect(cue1.byteStart, -1);
      expect(cue1.byteEnd, -1);

      final lyrics = StructuredLyrics(
        synced: true,
        lines: const [LyricLine(start: 0, value: 'Hello world')],
        cueLines: [
          LyricCueLine(
            index: 0,
            start: 0,
            end: 900,
            value: 'Hello world',
            cues: [cue1, cue2],
          ),
        ],
      );
      final prepared = prepareLyrics(lyrics);
      expect(prepared.lines.length, 1);
      final reconstructed = prepared.lines.first.columns.first.cues
          .map((c) => '${c.leadingGap}${c.value}${c.trailingGap}')
          .join();
      expect(reconstructed, 'Hello world');
    });
  });

  group('9. Providers: trackLyricsProvider offline return & setDownloadCapMb', () {
    test('trackLyricsProvider returns offline lyrics immediately when offline even with useEnhanced', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp('kikite_prov_');
      addTearDown(() => tempDir.delete(recursive: true));

      final now = DateTime.now();
      final lineLyricsJson = jsonEncode([
        const StructuredLyrics(
          synced: true,
          lines: [LyricLine(start: 1000, value: 'Offline line')],
        ).toJson(),
      ]);
      final audioPath = p.join(tempDir.path, 't1.mp3');
      File(audioPath).writeAsBytesSync([1, 2, 3]);
      await db.upsertDownloadedTrack(
        DownloadedTracksCompanion.insert(
          serverId: baseServer.id,
          trackId: 't1',
          title: 'Offline Song',
          localPath: Value(audioPath),
          lyricsJson: Value(lineLyricsJson),
          status: const Value('completed'),
          fileBytes: const Value(3),
          bytesReceived: const Value(3),
          totalBytes: const Value(3),
          addedAt: Value(now),
          lastPlayedAt: Value(now),
          completedAt: Value(now),
          trackJson: jsonEncode(const Track(id: 't1', title: 'Offline Song').toJson()),
        ),
      );

      var remoteCalled = false;
      final mockClient = SubsonicClient(
        baseServer,
        httpClient: MockClient((_) async {
          remoteCalled = true;
          return http.Response('{}', 200);
        }),
      );
      final dm = DownloadManager(
        db: db,
        getServer: () => baseServer,
        getClient: () => mockClient,
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => tempDir.path,
      );
      addTearDown(dm.dispose);
      await dm.bindServer(baseServer);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          activeServerProvider.overrideWithValue(baseServer),
          subsonicClientProvider.overrideWithValue(mockClient),
          downloadManagerProvider.overrideWithValue(dm),
          isDeviceOfflineProvider.overrideWithValue(true),
        ],
      );
      addTearDown(container.dispose);

      final result = await container.read(trackLyricsProvider('t1').future);
      expect(remoteCalled, isFalse);
      expect(result, isNotEmpty);
      expect(result.first.lines.first.value, 'Offline line');
    });

    test('K6: trackLyricsProvider does not restart in-flight fetch on download progress ticks', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp('kikite_k6_');
      addTearDown(() => tempDir.delete(recursive: true));

      var fetchCount = 0;
      final firstFetchStarted = Completer<void>();
      final firstFetchResponse = Completer<http.Response>();

      final mockClient = SubsonicClient(
        baseServer,
        httpClient: MockClient((req) {
          if (req.url.path.contains('/rest/getLyricsBySongId')) {
            fetchCount++;
            if (!firstFetchStarted.isCompleted) {
              firstFetchStarted.complete();
            }
            return firstFetchResponse.future;
          }
          return Future.value(
            http.Response(
              jsonEncode({'subsonic-response': {'status': 'ok'}}),
              200,
            ),
          );
        }),
      );

      final dm = DownloadManager(
        db: db,
        getServer: () => baseServer,
        getClient: () => mockClient,
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => tempDir.path,
      );
      addTearDown(dm.dispose);

      final now = DateTime.now();
      OfflineTrackEntry makeDownloadingEntry(int bytesReceived) =>
          OfflineTrackEntry(
            track: const Track(id: 't-dl', title: 'Downloading Song'),
            status: DownloadTaskStatus.downloading,
            localPath: '',
            coverPath: null,
            lyricsJson: null,
            qualityPreset: AudioQualityPreset.max.name,
            format: 'flac',
            bitRate: 1000,
            fileBytes: 0,
            bytesReceived: bytesReceived,
            totalBytes: 1000,
            addedAt: now,
            lastPlayedAt: now,
          );

      final initialState = DownloadsState(
        serverId: baseServer.id,
        tracks: {'t-dl': makeDownloadingEntry(100)},
      );
      final testNotifier = _ControllableDownloadsNotifier(initialState);

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          activeServerProvider.overrideWithValue(baseServer),
          subsonicClientProvider.overrideWithValue(mockClient),
          downloadManagerProvider.overrideWithValue(dm),
          isDeviceOfflineProvider.overrideWithValue(false),
          downloadsProvider.overrideWith(() => testNotifier),
        ],
      );
      addTearDown(container.dispose);

      // Keep trackLyricsProvider active while simulating 150ms progress ticks.
      final sub = container.listen(
        trackLyricsProvider('t-dl'),
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(sub.close);

      await firstFetchStarted.future;
      expect(fetchCount, 1);

      // Emit repeated progress updates on the same track (different OfflineTrackEntry
      // instances, same hasTrack=true and lyricsJson=null).
      for (final received in const [250, 500, 750, 900]) {
        testNotifier.emit(
          DownloadsState(
            serverId: baseServer.id,
            tracks: {'t-dl': makeDownloadingEntry(received)},
          ),
        );
        await Future<void>.delayed(Duration.zero);
      }

      expect(
        fetchCount,
        1,
        reason: 'Progress updates must not rebuild trackLyricsProvider or restart HTTP fetch',
      );

      firstFetchResponse.complete(
        http.Response(
          jsonEncode({
            'subsonic-response': {
              'status': 'ok',
              'lyricsList': {
                'structuredLyrics': [
                  {
                    'synced': true,
                    'lang': 'en',
                    'line': [
                      {'start': 1000, 'value': 'Streamed line'},
                    ],
                  },
                ],
              },
            },
          }),
          200,
        ),
      );

      final resolved = await container.read(trackLyricsProvider('t-dl').future);
      expect(fetchCount, 1);
      expect(resolved, hasLength(1));
      expect(resolved.first.lines.first.value, 'Streamed line');

      // Direct coverage for OfflineTrackEntry.decodeLyricsJson helper.
      expect(OfflineTrackEntry.decodeLyricsJson(null), isEmpty);
      expect(OfflineTrackEntry.decodeLyricsJson(''), isEmpty);
      expect(OfflineTrackEntry.decodeLyricsJson('{bad-json'), isEmpty);
      final decoded = OfflineTrackEntry.decodeLyricsJson(
        jsonEncode([resolved.first.toJson()]),
      );
      expect(decoded, hasLength(1));
      expect(decoded.first.lines.first.value, 'Streamed line');
    });
  });

  group('10. AndroidMediaProviderBridge authority & origin normalization', () {
    test('uses debug authority in debug mode and normalizes server origins', () async {
      if (kDebugMode) {
        expect(defaultAndroidAutoArtAuthority, debugAndroidAutoArtAuthority);
      }
      final origins = AndroidMediaProviderBridge.normalizeAllowedOrigins([
        'HTTPS://Music.Example.com/rest/',
        'https://music.example.com/',
        'http://192.168.1.5:4533/sub',
        'http://[::1',
        '',
      ]);
      expect(origins, [
        'https://music.example.com',
        'http://192.168.1.5:4533',
      ]);
      // Gracefully falls back / no-ops when MethodChannel is unavailable in tests.
      expect(
        await AndroidMediaProviderBridge.resolveAuthority(),
        defaultAndroidAutoArtAuthority,
      );
      await AndroidMediaProviderBridge.setAllowedOrigins(origins);
    });
  });
}

class _ControllableDownloadsNotifier extends DownloadsNotifier {
  _ControllableDownloadsNotifier(this._initial);

  final DownloadsState _initial;

  @override
  DownloadsState build() => _initial;

  void emit(DownloadsState next) {
    state = next;
  }
}
