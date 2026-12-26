import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/persistence/app_database.dart';

void main() {
  const server = ServerConfig(
    id: 'srv-resilience',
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
    tempRoot = await Directory.systemTemp.createTemp('kikite_k38_k39_test_');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  Track makeTrack(String id, {int size = 512, String suffix = 'flac'}) => Track(
    id: id,
    title: 'Track $id',
    artist: 'Artist $id',
    album: 'Album 1',
    albumId: 'al-1',
    coverArt: '',
    duration: 180,
    bitRate: 900,
    suffix: suffix,
    size: size,
  );

  Future<void> waitUntil(
    bool Function() predicate, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (!predicate() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
  }

  group('#K-38 Backoff helpers', () {
    test('isTransientDownloadError classifies transient vs permanent errors', () {
      expect(isTransientDownloadError(TimeoutException('timed out')), isTrue);
      expect(
        isTransientDownloadError(http.ClientException('connection reset')),
        isTrue,
      );
      expect(
        isTransientDownloadError(
          const HttpException('HTTP 503 downloading http://example/stream'),
        ),
        isTrue,
      );
      expect(
        isTransientDownloadError(
          const HttpException('HTTP 500 downloading http://example/stream'),
        ),
        isTrue,
      );
      expect(
        isTransientDownloadError(
          const HttpException('HTTP 429 downloading http://example/stream'),
        ),
        isTrue,
      );
      expect(
        isTransientDownloadError(
          const HttpException('HTTP 408 downloading http://example/stream'),
        ),
        isTrue,
      );
      expect(
        isTransientDownloadError(
          const HttpException('Incomplete download (10/100 bytes)'),
        ),
        isTrue,
      );
      expect(
        isTransientDownloadError(const SocketException('Connection refused')),
        isTrue,
      );

      // Permanent 4xx errors must NOT be retried automatically.
      expect(
        isTransientDownloadError(
          const HttpException('HTTP 404 downloading http://example/stream'),
        ),
        isFalse,
      );
      expect(
        isTransientDownloadError(
          const HttpException('HTTP 403 downloading http://example/stream'),
        ),
        isFalse,
      );
      expect(
        isTransientDownloadError(
          const HttpException('HTTP 401 downloading http://example/stream'),
        ),
        isFalse,
      );
      expect(
        isTransientDownloadError(StateError('unexpected local bug')),
        isFalse,
      );
    });

    test('computeRetryBackoffDelay grows exponentially with bounded jitter', () {
      // jitterFactor = 0.5 -> multiplier 1.0 (exact exponential)
      expect(
        computeRetryBackoffDelay(
          0,
          baseDelay: const Duration(seconds: 1),
          maxDelay: const Duration(seconds: 10),
          jitterFactor: 0.5,
        ),
        const Duration(seconds: 1),
      );
      expect(
        computeRetryBackoffDelay(
          1,
          baseDelay: const Duration(seconds: 1),
          maxDelay: const Duration(seconds: 10),
          jitterFactor: 0.5,
        ),
        const Duration(seconds: 2),
      );
      expect(
        computeRetryBackoffDelay(
          2,
          baseDelay: const Duration(seconds: 1),
          maxDelay: const Duration(seconds: 10),
          jitterFactor: 0.5,
        ),
        const Duration(seconds: 4),
      );
      // Capped at maxDelay even with high jitter.
      expect(
        computeRetryBackoffDelay(
          5,
          baseDelay: const Duration(seconds: 1),
          maxDelay: const Duration(seconds: 10),
          jitterFactor: 1.0,
        ),
        const Duration(seconds: 10),
      );
      // Low jitter = 0.75x
      expect(
        computeRetryBackoffDelay(
          1,
          baseDelay: const Duration(seconds: 1),
          maxDelay: const Duration(seconds: 10),
          jitterFactor: 0.0,
        ),
        const Duration(milliseconds: 1500),
      );
    });
  });

  group('#K-38 Resilient backoff retry & retryAllFailed', () {
    test(
      'retries transient 503 failures with exponential backoff and succeeds on 3rd attempt',
      () async {
        final payload = List<int>.generate(256, (i) => i & 0xFF);
        var streamAttempts = 0;
        final recordedDelays = <Duration>[];

        final subClient = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final mgr = DownloadManager(
          db: db,
          getServer: () => server,
          getClient: () => subClient,
          getQualityPreset: () => AudioQualityPreset.max,
          resolveRootDir: () async => tempRoot.path,
          maxRetryAttempts: 3,
          retryBaseDelay: const Duration(milliseconds: 100),
          retryMaxDelay: const Duration(seconds: 5),
          retryDelay: (d) async => recordedDelays.add(d),
          randomDouble: () => 0.5,
          createHttpClient: () => MockClient.streaming((req, _) async {
            if (req.url.path.contains('/rest/stream')) {
              streamAttempts++;
              if (streamAttempts < 3) {
                return http.StreamedResponse(const Stream.empty(), 503);
              }
              return http.StreamedResponse(
                Stream.value(payload),
                200,
                headers: {'content-length': '${payload.length}'},
              );
            }
            return http.StreamedResponse(const Stream.empty(), 404);
          }),
        );
        addTearDown(mgr.dispose);

        await mgr.bindServer(server);
        await mgr.enqueueTracks([makeTrack('t-retry')]);

        await waitUntil(() => mgr.state.isTrackDownloaded('t-retry'));

        expect(streamAttempts, 3);
        expect(recordedDelays, [
          const Duration(milliseconds: 100),
          const Duration(milliseconds: 200),
        ]);
        expect(mgr.state.isTrackDownloaded('t-retry'), isTrue);
        expect(mgr.state.failedTransfers, isEmpty);
      },
    );

    test(
      'marks failed after exhausting retries on 503 and does not retry permanent 404',
      () async {
        var attempts503 = 0;
        var attempts404 = 0;
        final recordedDelays = <Duration>[];

        final subClient = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final mgr = DownloadManager(
          db: db,
          getServer: () => server,
          getClient: () => subClient,
          getQualityPreset: () => AudioQualityPreset.max,
          resolveRootDir: () async => tempRoot.path,
          maxRetryAttempts: 3,
          retryBaseDelay: const Duration(milliseconds: 50),
          retryDelay: (d) async => recordedDelays.add(d),
          randomDouble: () => 0.5,
          createHttpClient: () => MockClient.streaming((req, _) async {
            final id = req.url.queryParameters['id'];
            if (id == 't-503') {
              attempts503++;
              return http.StreamedResponse(const Stream.empty(), 503);
            }
            if (id == 't-404') {
              attempts404++;
              return http.StreamedResponse(const Stream.empty(), 404);
            }
            return http.StreamedResponse(const Stream.empty(), 404);
          }),
        );
        addTearDown(mgr.dispose);

        await mgr.bindServer(server);
        await mgr.enqueueTracks([makeTrack('t-503'), makeTrack('t-404')]);

        await waitUntil(() => mgr.state.failedTransfers.length == 2);

        expect(attempts503, 3);
        expect(attempts404, 1);
        expect(recordedDelays, [
          const Duration(milliseconds: 50),
          const Duration(milliseconds: 100),
        ]);
      },
    );

    test('retryAllFailed re-queues all failed downloads and completes them', () async {
      final payload = List<int>.generate(128, (i) => (i * 3) & 0xFF);
      var shouldFail = true;

      final subClient = SubsonicClient(
        server,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      final mgr = DownloadManager(
        db: db,
        getServer: () => server,
        getClient: () => subClient,
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => tempRoot.path,
        maxRetryAttempts: 2,
        retryDelay: (_) async {},
        createHttpClient: () => MockClient.streaming((req, _) async {
          if (req.url.path.contains('/rest/stream')) {
            if (shouldFail) {
              return http.StreamedResponse(const Stream.empty(), 503);
            }
            return http.StreamedResponse(
              Stream.value(payload),
              200,
              headers: {'content-length': '${payload.length}'},
            );
          }
          return http.StreamedResponse(const Stream.empty(), 404);
        }),
      );
      addTearDown(mgr.dispose);

      await mgr.bindServer(server);
      await mgr.enqueueTracks([
        makeTrack('f1'),
        makeTrack('f2'),
        makeTrack('f3'),
      ]);

      await waitUntil(() => mgr.state.failedTransfers.length == 3);
      expect(mgr.state.completedTracks, isEmpty);

      shouldFail = false;
      final retried = await mgr.retryAllFailed();
      expect(retried, 3);

      await waitUntil(() => mgr.state.completedTracks.length == 3);
      expect(mgr.state.failedTransfers, isEmpty);
      expect(mgr.state.isTrackDownloaded('f1'), isTrue);
      expect(mgr.state.isTrackDownloaded('f2'), isTrue);
      expect(mgr.state.isTrackDownloaded('f3'), isTrue);
    });
  });

  group('#K-38 Configurable concurrency cap', () {
    test('clamps concurrency to 1..6, persists across bindServer, and enforces cap', () async {
      final payload = List<int>.generate(64, (i) => i);
      var activeStreams = 0;
      var peakConcurrent = 0;
      final gate = Completer<void>();

      final subClient = SubsonicClient(
        server,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      final mgr = DownloadManager(
        db: db,
        getServer: () => server,
        getClient: () => subClient,
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => tempRoot.path,
        maxConcurrent: 2,
        createHttpClient: () => MockClient.streaming((req, _) async {
          if (req.url.path.contains('/rest/stream')) {
            activeStreams++;
            if (activeStreams > peakConcurrent) {
              peakConcurrent = activeStreams;
            }
            await gate.future;
            activeStreams--;
            return http.StreamedResponse(
              Stream.value(payload),
              200,
              headers: {'content-length': '${payload.length}'},
            );
          }
          return http.StreamedResponse(const Stream.empty(), 404);
        }),
      );
      addTearDown(mgr.dispose);

      await mgr.bindServer(server);

      // Verify clamping bounds.
      await mgr.setMaxConcurrent(99);
      expect(mgr.maxConcurrent, kMaxDownloadConcurrency);
      expect(mgr.state.maxConcurrent, kMaxDownloadConcurrency);
      await mgr.setMaxConcurrent(0);
      expect(mgr.maxConcurrent, kMinDownloadConcurrency);
      await mgr.setMaxConcurrent(2);
      expect(mgr.maxConcurrent, 2);

      // Enqueue 4 tracks while gate holds streams open -> peak must stay 2.
      await mgr.enqueueTracks([
        makeTrack('c1'),
        makeTrack('c2'),
        makeTrack('c3'),
        makeTrack('c4'),
      ]);
      await waitUntil(() => activeStreams == 2);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(peakConcurrent, 2);

      // Increase concurrency to 3 while transfers are active -> 3rd starts.
      await mgr.setMaxConcurrent(3);
      await waitUntil(() => activeStreams == 3);
      expect(peakConcurrent, 3);

      gate.complete();
      await waitUntil(() => mgr.state.completedTracks.length == 4);

      // Verify persisted concurrency survives a fresh manager instance.
      final mgr2 = DownloadManager(
        db: db,
        getServer: () => server,
        getClient: () => subClient,
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => tempRoot.path,
      );
      addTearDown(mgr2.dispose);
      await mgr2.bindServer(server);
      expect(mgr2.maxConcurrent, 3);
      expect(mgr2.state.maxConcurrent, 3);
    });
  });

  group('#K-38 verifyAndRepairDownloads', () {
    test(
      're-queues missing and 0-byte corrupt files and removes unrecoverable orphan DB rows',
      () async {
        final payload = List<int>.generate(256, (i) => (i + 1) & 0xFF);
        final subClient = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final mgr = DownloadManager(
          db: db,
          getServer: () => server,
          getClient: () => subClient,
          getQualityPreset: () => AudioQualityPreset.max,
          resolveRootDir: () async => tempRoot.path,
          createHttpClient: () => MockClient.streaming((req, _) async {
            if (req.url.path.contains('/rest/stream')) {
              return http.StreamedResponse(
                Stream.value(payload),
                200,
                headers: {'content-length': '${payload.length}'},
              );
            }
            return http.StreamedResponse(const Stream.empty(), 404);
          }),
        );
        addTearDown(mgr.dispose);

        await mgr.bindServer(server);
        await mgr.enqueueTracks([
          makeTrack('v-healthy'),
          makeTrack('v-missing'),
          makeTrack('v-corrupt'),
        ]);
        await waitUntil(() => mgr.state.completedTracks.length == 3);

        // Corrupt the local state:
        // 1. Delete v-missing file from disk.
        final missingPath = mgr.state.tracks['v-missing']!.localPath;
        await File(missingPath).delete();
        // 2. Truncate v-corrupt file to 0 bytes.
        final corruptPath = mgr.state.tracks['v-corrupt']!.localPath;
        await File(corruptPath).writeAsBytes(const [], flush: true);
        // 3. Insert an unrecoverable orphan DB entry with invalid JSON and missing path.
        await db.upsertDownloadedTrack(
          DownloadedTracksCompanion.insert(
            serverId: server.id,
            trackId: 'v-orphan',
            title: 'Corrupt Orphan',
            trackJson: '<<<not valid json>>>',
            localPath: const Value('/nonexistent/v-orphan.flac'),
            status: const Value('completed'),
            fileBytes: const Value(100),
          ),
        );

        final result = await mgr.verifyAndRepairDownloads();
        expect(result.checkedCount, 4);
        expect(result.healthyCount, 1);
        expect(result.requeuedCount, 2);
        expect(result.removedOrphanCount, 1);
        expect(
          result.requeuedTrackIds,
          containsAll(['v-missing', 'v-corrupt']),
        );
        expect(result.removedOrphanTrackIds, ['v-orphan']);
        expect(result.hasIssues, isTrue);

        // Wait for the 2 re-queued tracks to re-download and become healthy.
        await waitUntil(() => mgr.state.completedTracks.length == 3);
        expect(mgr.state.tracks.containsKey('v-orphan'), isFalse);
        expect(File(missingPath).existsSync(), isTrue);
        expect(File(missingPath).lengthSync(), payload.length);
        expect(File(corruptPath).lengthSync(), payload.length);

        // Re-running verifyAndRepairDownloads now reports all healthy.
        final secondPass = await mgr.verifyAndRepairDownloads();
        expect(secondPass.checkedCount, 3);
        expect(secondPass.healthyCount, 3);
        expect(secondPass.hasIssues, isFalse);
      },
    );

    test('requeueMissing: false cleans up missing entries instead of re-queueing', () async {
      final payload = List<int>.generate(128, (i) => i);
      final subClient = SubsonicClient(
        server,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      final mgr = DownloadManager(
        db: db,
        getServer: () => server,
        getClient: () => subClient,
        getQualityPreset: () => AudioQualityPreset.max,
        resolveRootDir: () async => tempRoot.path,
        createHttpClient: () => MockClient.streaming((req, _) async {
          if (req.url.path.contains('/rest/stream')) {
            return http.StreamedResponse(
              Stream.value(payload),
              200,
              headers: {'content-length': '${payload.length}'},
            );
          }
          return http.StreamedResponse(const Stream.empty(), 404);
        }),
      );
      addTearDown(mgr.dispose);

      await mgr.bindServer(server);
      await mgr.enqueueTracks([makeTrack('rm-1')]);
      await waitUntil(() => mgr.state.isTrackDownloaded('rm-1'));

      final path = mgr.state.tracks['rm-1']!.localPath;
      await File(path).delete();

      final result = await mgr.verifyAndRepairDownloads(requeueMissing: false);
      expect(result.checkedCount, 1);
      expect(result.healthyCount, 0);
      expect(result.requeuedCount, 0);
      expect(result.removedOrphanCount, 1);
      expect(mgr.state.tracks.containsKey('rm-1'), isFalse);
    });
  });

  group('#K-39 SyncedCollectionStore & two-way pruning with reference counting', () {
    test('SyncedCollectionStore persists collections and pinned tracks per server', () async {
      final store = SyncedCollectionStore(db);
      final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
      await store.upsertCollection(
        server.id,
        SyncedCollection(
          id: 'pl-1',
          type: 'playlist',
          title: 'Road Trip',
          trackIds: const ['t1', 't2'],
          lastSyncedAt: now,
        ),
      );
      await store.addPinnedTrackIds(server.id, const ['t-pin-1', 't-pin-2']);

      final loaded = await store.loadCollections(server.id);
      expect(loaded, hasLength(1));
      expect(loaded.first.id, 'pl-1');
      expect(loaded.first.title, 'Road Trip');
      expect(loaded.first.trackIds, ['t1', 't2']);
      expect(loaded.first.keepSynced, isTrue);
      expect(loaded.first.lastSyncedAt, now);

      final pinned = await store.loadPinnedTrackIds(server.id);
      expect(pinned, {'t-pin-1', 't-pin-2'});

      await store.removePinnedTrackId(server.id, 't-pin-1');
      expect(await store.loadPinnedTrackIds(server.id), {'t-pin-2'});

      await store.removeCollection(server.id, 'playlist', 'pl-1');
      expect(await store.loadCollections(server.id), isEmpty);
    });

    test(
      'syncCollection downloads added tracks and prunes removed tracks ONLY when unreferenced by other synced collections or pinned downloads',
      () async {
        final payload = List<int>.generate(200, (i) => (i * 5) & 0xFF);
        final subClient = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final mgr = DownloadManager(
          db: db,
          getServer: () => server,
          getClient: () => subClient,
          getQualityPreset: () => AudioQualityPreset.max,
          resolveRootDir: () async => tempRoot.path,
          createHttpClient: () => MockClient.streaming((req, _) async {
            if (req.url.path.contains('/rest/stream')) {
              return http.StreamedResponse(
                Stream.value(payload),
                200,
                headers: {'content-length': '${payload.length}'},
              );
            }
            return http.StreamedResponse(const Stream.empty(), 404);
          }),
        );
        addTearDown(mgr.dispose);

        await mgr.bindServer(server);

        final t1 = makeTrack('t1'); // exclusive to Playlist A -> should prune
        final t2 = makeTrack('t2'); // shared between Playlist A & Playlist B -> keep
        final t3 = makeTrack('t3'); // in Playlist A AND individually pinned -> keep
        final t4 = makeTrack('t4'); // in Playlist B -> keep
        final t5 = makeTrack('t5'); // newly added to Playlist A -> download

        // Download Playlist A [t1, t2, t3] and mark Keep Synced Offline.
        await mgr.enqueuePlaylist(
          const Playlist(id: 'pl-a', name: 'Playlist A', songCount: 3),
          [t1, t2, t3],
        );
        await mgr.setCollectionKeepSynced(
          type: 'playlist',
          id: 'pl-a',
          keepSynced: true,
        );

        // Download Playlist B [t2, t4] and mark Keep Synced Offline.
        await mgr.enqueuePlaylist(
          const Playlist(id: 'pl-b', name: 'Playlist B', songCount: 2),
          [t2, t4],
        );
        await mgr.setCollectionKeepSynced(
          type: 'playlist',
          id: 'pl-b',
          keepSynced: true,
        );

        // Individually download/pin t3.
        await mgr.enqueueTracks([t3]);

        await waitUntil(() => mgr.state.completedTracks.length == 4);
        final t1Path = mgr.state.tracks['t1']!.localPath;
        final t2Path = mgr.state.tracks['t2']!.localPath;
        final t3Path = mgr.state.tracks['t3']!.localPath;
        expect(File(t1Path).existsSync(), isTrue);
        expect(mgr.state.isCollectionSynced('playlist', 'pl-a'), isTrue);
        expect(mgr.state.isTrackPinned('t3'), isTrue);

        // Two-way sync Playlist A: remote now has [t4, t5] (removed t1, t2, t3; added t5).
        final syncRes = await mgr.syncCollection(
          'pl-a',
          ['t4', 't5'],
          collectionType: 'playlist',
          remoteTracks: [t4, t5],
        );

        expect(syncRes.collectionId, 'pl-a');
        expect(syncRes.addedTrackIds, ['t5']);
        expect(syncRes.prunedTrackIds, ['t1']);
        expect(syncRes.keptSharedTrackIds, unorderedEquals(['t2', 't3']));

        // Wait for t5 to finish downloading.
        await waitUntil(() => mgr.state.isTrackDownloaded('t5'));

        // t1 was pruned from DB and disk.
        expect(mgr.state.tracks.containsKey('t1'), isFalse);
        expect(File(t1Path).existsSync(), isFalse);

        // t2 (shared with pl-b) and t3 (individually pinned) remain intact.
        expect(mgr.state.isTrackDownloaded('t2'), isTrue);
        expect(File(t2Path).existsSync(), isTrue);
        expect(mgr.state.isTrackDownloaded('t3'), isTrue);
        expect(File(t3Path).existsSync(), isTrue);

        // t4 and t5 are downloaded.
        expect(mgr.state.isTrackDownloaded('t4'), isTrue);
        expect(mgr.state.isTrackDownloaded('t5'), isTrue);

        // SyncedCollection state persisted with updated trackIds & lastSyncedAt.
        final syncedA = mgr.state.syncedCollectionFor('playlist', 'pl-a');
        expect(syncedA, isNotNull);
        expect(syncedA!.trackIds, ['t4', 't5']);
        expect(syncedA.lastSyncedAt, isNotNull);

        // If t3 is later unpinned and no longer in any collection, syncing pl-b
        // with [t4] prunes t2 (since pl-a no longer references t2 either).
        final syncResB = await mgr.syncCollection(
          'pl-b',
          ['t4'],
          collectionType: 'playlist',
          remoteTracks: [t4],
        );
        expect(syncResB.prunedTrackIds, ['t2']);
        expect(mgr.state.tracks.containsKey('t2'), isFalse);
        expect(File(t2Path).existsSync(), isFalse);
      },
    );
  });
}
