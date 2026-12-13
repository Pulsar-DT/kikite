import 'dart:async';
import 'dart:io';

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
    id: 'srv-offline',
    name: 'Offline Test Server',
    baseUrl: 'http://127.0.0.1:4533',
    authMode: AuthMode.apiKey,
    username: 'tester',
    credential: 'secret',
    isActive: true,
  );

  late Directory tempRoot;
  late AppDatabase db;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('kikite_offline_up_');
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    if (tempRoot.existsSync()) {
      await tempRoot.delete(recursive: true);
    }
  });

  Track makeTrack(String id) => Track(
    id: id,
    title: 'Track $id',
    artist: 'Artist $id',
    album: 'Album',
    albumId: 'al-1',
    coverArt: '',
    duration: 180,
    bitRate: 320,
    suffix: 'mp3',
    size: 4096,
  );

  Future<void> waitUntil(
    bool Function() condition, {
    int maxSteps = 80,
    Duration step = const Duration(milliseconds: 20),
  }) async {
    for (var i = 0; i < maxSteps && !condition(); i++) {
      await Future<void>.delayed(step);
    }
  }

  DownloadManager createManager({
    required int payloadBytes,
    int maxStorageBytes = 0,
    bool wifiOnlyDownloads = false,
    bool autoDownloadStarred = false,
    Future<bool> Function()? isOnWifi,
    void Function(http.BaseRequest req)? onHttpRequest,
  }) {
    final payload = List<int>.generate(payloadBytes, (i) => i & 0xFF);
    final subClient = SubsonicClient(server);
    return DownloadManager(
      db: db,
      getServer: () => server,
      getClient: () => subClient,
      getQualityPreset: () => AudioQualityPreset.max,
      maxStorageBytes: maxStorageBytes,
      wifiOnlyDownloads: wifiOnlyDownloads,
      autoDownloadStarred: autoDownloadStarred,
      isOnWifi: isOnWifi,
      maxConcurrent: 1,
      resolveRootDir: () async => tempRoot.path,
      createHttpClient: () => MockClient.streaming((req, _) async {
        onHttpRequest?.call(req);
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
  }

  group('Storage cap & LRU eviction', () {
    test('maxStorageBytes=0 means unlimited and evicts nothing', () async {
      final mgr = createManager(payloadBytes: 1000, maxStorageBytes: 0);
      addTearDown(mgr.dispose);
      await mgr.bindServer(server);

      await mgr.enqueueTracks([makeTrack('t1'), makeTrack('t2')]);
      await waitUntil(() => mgr.state.completedTracks.length == 2);

      expect(mgr.totalCompletedBytes, 2000);
      final evicted = await mgr.enforceStorageCap();
      expect(evicted, 0);
      expect(mgr.state.completedTracks, hasLength(2));
    });

    test('evicts oldest completed tracks first and spares protectedTrackIds', () async {
      final mgr = createManager(payloadBytes: 1000, maxStorageBytes: 0);
      addTearDown(mgr.dispose);
      await mgr.bindServer(server);

      await mgr.enqueueTracks([makeTrack('t1')]);
      await waitUntil(() => mgr.state.isTrackDownloaded('t1'));
      await Future<void>.delayed(const Duration(milliseconds: 15));

      await mgr.enqueueTracks([makeTrack('t2')]);
      await waitUntil(() => mgr.state.isTrackDownloaded('t2'));
      await Future<void>.delayed(const Duration(milliseconds: 15));

      await mgr.enqueueTracks([makeTrack('t3')]);
      await waitUntil(() => mgr.state.isTrackDownloaded('t3'));

      expect(mgr.totalCompletedBytes, 3000);
      final t2Path = mgr.state.localAudioPath('t2')!;
      expect(File(t2Path).existsSync(), isTrue);

      // Lower cap to 2000 bytes via updatePolicy — t1 is oldest, but let's first
      // verify protectedTrackIds spares t1 and evicts t2 instead.
      await mgr.updatePolicy(maxStorageBytes: 5000); // still above 3000
      expect(mgr.state.completedTracks, hasLength(3));

      // Now set cap to 2000 without triggering automatic eviction first by
      // calling enforceStorageCap directly with t1 protected.
      await mgr.updatePolicy(maxStorageBytes: 0);
      await mgr.updatePolicy(maxStorageBytes: 3000);
      // Verify explicit protectedTrackIds call when over cap:
      final mgr2 = createManager(payloadBytes: 1000, maxStorageBytes: 2000);
      addTearDown(mgr2.dispose);
      await mgr2.bindServer(server);
      // mgr2 sees the same 3 tracks in DB (3000 bytes > 2000 cap).
      final evicted = await mgr2.enforceStorageCap(protectedTrackIds: {'t1'});
      expect(evicted, 1);
      expect(mgr2.state.isTrackDownloaded('t1'), isTrue);
      expect(mgr2.state.isTrackDownloaded('t2'), isFalse);
      expect(mgr2.state.isTrackDownloaded('t3'), isTrue);
      expect(File(t2Path).existsSync(), isFalse);
      expect(mgr2.totalCompletedBytes, 2000);
    });

    test('automatically enforces cap on download completion and when updatePolicy lowers cap', () async {
      final mgr = createManager(payloadBytes: 1000, maxStorageBytes: 2000);
      addTearDown(mgr.dispose);
      await mgr.bindServer(server);

      await mgr.enqueueTracks([makeTrack('t1')]);
      await waitUntil(() => mgr.state.isTrackDownloaded('t1'));
      await Future<void>.delayed(const Duration(milliseconds: 15));

      await mgr.enqueueTracks([makeTrack('t2')]);
      await waitUntil(() => mgr.state.isTrackDownloaded('t2'));
      await Future<void>.delayed(const Duration(milliseconds: 15));

      // Completing t3 pushes total to 3000 > 2000 -> auto-evicts oldest (t1).
      await mgr.enqueueTracks([makeTrack('t3')]);
      await waitUntil(() => mgr.state.isTrackDownloaded('t3'));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(mgr.state.isTrackDownloaded('t1'), isFalse);
      expect(mgr.state.isTrackDownloaded('t2'), isTrue);
      expect(mgr.state.isTrackDownloaded('t3'), isTrue);
      expect(mgr.totalCompletedBytes, 2000);

      // Lowering cap to 1000 via updatePolicy immediately evicts t2.
      await mgr.updatePolicy(maxStorageBytes: 1000);
      expect(mgr.state.isTrackDownloaded('t2'), isFalse);
      expect(mgr.state.isTrackDownloaded('t3'), isTrue);
      expect(mgr.totalCompletedBytes, 1000);
    });
  });

  group('Wi-Fi only download gating', () {
    test('defers queued tracks without failing when off Wi-Fi and resumes when Wi-Fi returns', () async {
      var onWifi = false;
      var httpCalls = 0;
      final mgr = createManager(
        payloadBytes: 512,
        wifiOnlyDownloads: true,
        isOnWifi: () async => onWifi,
        onHttpRequest: (_) => httpCalls++,
      );
      addTearDown(mgr.dispose);
      await mgr.bindServer(server);

      await mgr.enqueueTracks([makeTrack('w1'), makeTrack('w2')]);
      await waitUntil(() => mgr.state.waitingForWifi);
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(mgr.state.waitingForWifi, isTrue);
      expect(httpCalls, 0);
      expect(mgr.state.tracks['w1']?.status, DownloadTaskStatus.queued);
      expect(mgr.state.tracks['w2']?.status, DownloadTaskStatus.queued);

      // Calling resume while still off Wi-Fi keeps queue deferred.
      expect(await mgr.resumeIfNetworkAllows(), isFalse);
      expect(mgr.state.waitingForWifi, isTrue);
      expect(httpCalls, 0);

      // Wi-Fi reconnects -> resumeIfNetworkAllows starts downloads.
      onWifi = true;
      expect(await mgr.resumeIfNetworkAllows(), isTrue);
      await waitUntil(() => mgr.state.completedTracks.length == 2);

      expect(mgr.state.waitingForWifi, isFalse);
      expect(mgr.state.isTrackDownloaded('w1'), isTrue);
      expect(mgr.state.isTrackDownloaded('w2'), isTrue);
      expect(httpCalls, greaterThanOrEqualTo(2));
    });

    test('disabling wifiOnlyDownloads via updatePolicy resumes deferred queue', () async {
      final mgr = createManager(
        payloadBytes: 512,
        wifiOnlyDownloads: true,
        isOnWifi: () async => false,
      );
      addTearDown(mgr.dispose);
      await mgr.bindServer(server);

      await mgr.enqueueTracks([makeTrack('w3')]);
      await waitUntil(() => mgr.state.waitingForWifi);
      expect(mgr.state.tracks['w3']?.status, DownloadTaskStatus.queued);

      await mgr.updatePolicy(wifiOnlyDownloads: false);
      await waitUntil(() => mgr.state.isTrackDownloaded('w3'));

      expect(mgr.state.waitingForWifi, isFalse);
      expect(mgr.state.isTrackDownloaded('w3'), isTrue);
    });
  });

  group('Auto-download starred tracks', () {
    test('respects autoDownloadStarred toggle and skips already downloaded or queued tracks', () async {
      final mgr = createManager(
        payloadBytes: 512,
        autoDownloadStarred: false,
      );
      addTearDown(mgr.dispose);
      await mgr.bindServer(server);

      final s1 = makeTrack('s1');
      final s2 = makeTrack('s2');
      final s3 = makeTrack('s3');

      // Disabled -> enqueues nothing.
      expect(await mgr.syncStarredDownloads([s1, s2]), 0);
      expect(mgr.state.tracks, isEmpty);

      // Pre-download s1.
      await mgr.enqueueTracks([s1]);
      await waitUntil(() => mgr.state.isTrackDownloaded('s1'));

      // Enable auto-download starred and sync [s1, s2, s2, s3].
      await mgr.updatePolicy(autoDownloadStarred: true);
      final enqueued = await mgr.syncStarredDownloads([s1, s2, s2, s3]);
      expect(enqueued, 2);

      await waitUntil(() => mgr.state.completedTracks.length == 3);
      expect(mgr.state.isTrackDownloaded('s1'), isTrue);
      expect(mgr.state.isTrackDownloaded('s2'), isTrue);
      expect(mgr.state.isTrackDownloaded('s3'), isTrue);

      // Subsequent sync with all already downloaded enqueues 0.
      expect(await mgr.syncStarredDownloads([s1, s2, s3]), 0);
    });
  });
}
