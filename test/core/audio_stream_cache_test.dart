import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_auth.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/cache/audio_stream_cache.dart';
import 'package:kikite/core/cache/cover_disk_cache.dart';
import 'package:kikite/core/desktop/desktop_coordinator.dart';
import 'package:kikite/core/desktop/desktop_media_controls.dart';
import 'package:kikite/core/desktop/discord_cover_resolver.dart';
import 'package:kikite/core/desktop/discord_rpc_service.dart';
import 'package:kikite/core/desktop/mpris_service.dart';
import 'package:kikite/core/desktop/wake_lock_service.dart';
import 'package:path/path.dart' as p;

import '../helpers/fake_player_service.dart';

class _RecordingMediaControls implements DesktopMediaControls {
  final List<MprisPlayerSnapshot> snapshots = [];

  @override
  Future<void> start() async {}

  @override
  Future<void> updateSnapshot(
    MprisPlayerSnapshot snapshot, {
    bool seeked = false,
  }) async {
    snapshots.add(snapshot);
  }

  @override
  Future<void> dispose() async {}
}

class _NoopWakeLock extends DesktopWakeLockService {
  @override
  Future<void> setActive(bool active) async {}

  @override
  Future<void> dispose() async {}
}

class _NoopDiscordRpc extends DiscordRpcService {
  @override
  Future<void> update({
    required DiscordRpcConfig config,
    required Track? track,
    required bool playing,
    required Duration position,
    required Duration duration,
    String? artUrl,
    DiscordSessionInfo? session,
  }) async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  group('AudioStreamCache', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'kikite_audio_stream_cache_test_',
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('computeCacheKey is deterministic and separates stream variants', () {
      final k1 = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-42',
        format: 'opus',
        maxBitRate: 192,
      );
      final k2 = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-42',
        format: 'opus',
        maxBitRate: 192,
      );
      final kOtherBitRate = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-42',
        format: 'opus',
        maxBitRate: 320,
      );
      final kOtherFormat = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-42',
        format: 'raw',
        maxBitRate: 0,
      );
      final kOtherServer = AudioStreamCache.computeCacheKey(
        serverId: 'srv-2',
        trackId: 'tr-42',
        format: 'opus',
        maxBitRate: 192,
      );

      expect(k1, equals(k2));
      expect(k1.length, 64);
      expect(k1, isNot(equals(kOtherBitRate)));
      expect(k1, isNot(equals(kOtherFormat)));
      expect(k1, isNot(equals(kOtherServer)));
    });

    test('warmUp indexes existing files, cleans stale .part files, and serves O(1) sync hits', () async {
      final existingKey = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-1',
        format: 'flac',
        maxBitRate: 0,
      );
      final missingKey = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-missing',
        format: 'flac',
        maxBitRate: 0,
      );
      final cachedFile = File(p.join(tempDir.path, '$existingKey.flac'));
      await cachedFile.writeAsBytes(Uint8List.fromList(List<int>.filled(256, 7)));
      final stalePart = File(p.join(tempDir.path, 'stalekey.opus.part'));
      await stalePart.writeAsBytes(Uint8List.fromList([1, 2, 3]));

      final cache = AudioStreamCache(
        maxBytes: 1024 * 1024,
        overrideDir: tempDir,
        client: MockClient((_) async => http.Response('unexpected', 500)),
      );
      addTearDown(cache.dispose);

      await cache.warmUp();

      expect(cache.getCachedPathSync(existingKey), equals(cachedFile.path));
      expect(cache.getCachedPathSync(missingKey), isNull);
      expect(await stalePart.exists(), isFalse);
      expect(await cache.currentSizeBytes(), 256);
      expect(await cache.entryCount(), 1);
    });

    test('prefetch downloads atomically, forwards headers, and serves subsequent hits without HTTP', () async {
      var requestCount = 0;
      Map<String, String>? seenHeaders;
      final payload = Uint8List.fromList(List<int>.generate(512, (i) => i % 251));
      final client = MockClient.streaming((request, _) async {
        requestCount++;
        seenHeaders = request.headers;
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable([
            payload.sublist(0, 200),
            payload.sublist(200),
          ]),
          200,
          contentLength: payload.length,
          headers: {'content-type': 'audio/ogg'},
        );
      });

      final cache = AudioStreamCache(
        maxBytes: 1024 * 1024,
        overrideDir: tempDir,
        client: client,
      );
      addTearDown(cache.dispose);

      final key = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-10',
        format: 'opus',
        maxBitRate: 192,
      );
      final uri = Uri.parse('https://music.example.com/rest/stream.view?id=tr-10');

      final path1 = await cache.prefetch(
        key,
        uri,
        fileExtension: '.opus',
        headers: const {'X-Test': 'yes'},
      );
      expect(path1, isNotNull);
      expect(path1!.endsWith('$key.opus'), isTrue);
      expect(File(path1).existsSync(), isTrue);
      expect(File('$path1.part').existsSync(), isFalse);
      expect(File(path1).readAsBytesSync(), equals(payload));
      expect(seenHeaders?['X-Test'], equals('yes'));
      expect(requestCount, 1);

      // Sync lookup and second prefetch must not hit HTTP.
      expect(cache.getCachedPathSync(key), equals(path1));
      final path2 = await cache.prefetch(key, uri, fileExtension: 'opus');
      expect(path2, equals(path1));
      expect(requestCount, 1);
      expect(await cache.currentSizeBytes(), 512);
      expect(await cache.entryCount(), 1);
    });

    test('deduplicates concurrent prefetch calls for the same cacheKey', () async {
      var requestCount = 0;
      final gate = Completer<void>();
      final payload = Uint8List.fromList(List<int>.filled(300, 0x42));
      final client = MockClient.streaming((request, _) async {
        requestCount++;
        await gate.future;
        return http.StreamedResponse(
          Stream<List<int>>.value(payload),
          200,
          contentLength: payload.length,
          headers: {'content-type': 'audio/mpeg'},
        );
      });

      final cache = AudioStreamCache(
        maxBytes: 1024 * 1024,
        overrideDir: tempDir,
        client: client,
      );
      addTearDown(cache.dispose);

      final key = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-dedup',
        format: 'mp3',
        maxBitRate: 320,
      );
      final uri = Uri.parse('https://music.example.com/rest/stream.view?id=tr-dedup');

      final f1 = cache.prefetch(key, uri, fileExtension: 'mp3');
      final f2 = cache.prefetch(key, uri, fileExtension: 'mp3');
      final f3 = cache.prefetch(key, uri, fileExtension: 'mp3');

      gate.complete();
      final results = await Future.wait([f1, f2, f3]);

      expect(requestCount, 1);
      expect(results[0], isNotNull);
      expect(results[1], equals(results[0]));
      expect(results[2], equals(results[0]));
    });

    test('rejects text/xml, application/json, 404, empty, and oversized responses without leaving .part files', () async {
      final client = MockClient.streaming((request, _) async {
        switch (request.url.queryParameters['case']) {
          case 'xml':
            return http.StreamedResponse(
              Stream<List<int>>.value('<subsonic-response status="failed"/>'.codeUnits),
              200,
              headers: {'content-type': 'text/xml; charset=utf-8'},
            );
          case 'json':
            return http.StreamedResponse(
              Stream<List<int>>.value('{"subsonic-response":{"status":"failed"}}'.codeUnits),
              200,
              headers: {'content-type': 'application/json'},
            );
          case 'app_xml':
            return http.StreamedResponse(
              Stream<List<int>>.value('<error/>'.codeUnits),
              200,
              headers: {'content-type': 'application/xml'},
            );
          case '404':
            return http.StreamedResponse(
              Stream<List<int>>.value(Uint8List(64)),
              404,
              headers: {'content-type': 'audio/mpeg'},
            );
          case 'empty':
            return http.StreamedResponse(
              const Stream<List<int>>.empty(),
              200,
              headers: {'content-type': 'audio/mpeg'},
            );
          case 'oversized':
            return http.StreamedResponse(
              Stream<List<int>>.fromIterable([Uint8List(300), Uint8List(300)]),
              200,
              headers: {'content-type': 'audio/flac'},
            );
          default:
            return http.StreamedResponse(const Stream<List<int>>.empty(), 500);
        }
      });

      final cache = AudioStreamCache(
        maxBytes: 500,
        overrideDir: tempDir,
        client: client,
      );
      addTearDown(cache.dispose);

      for (final c in ['xml', 'json', 'app_xml', '404', 'empty', 'oversized']) {
        final key = AudioStreamCache.computeCacheKey(
          serverId: 'srv-1',
          trackId: 'tr-$c',
          format: 'raw',
          maxBitRate: 0,
        );
        final res = await cache.prefetch(
          key,
          Uri.parse('https://music.example.com/rest/stream.view?case=$c'),
          fileExtension: 'flac',
        );
        expect(res, isNull, reason: 'case $c must be rejected');
        expect(cache.getCachedPathSync(key), isNull);
      }

      expect(await cache.currentSizeBytes(), 0);
      expect(await cache.entryCount(), 0);
      expect(tempDir.listSync(), isEmpty);
    });

    test('evicts least-recently-used entries on maxBytes overflow and setMaxBytes', () async {
      var clock = DateTime.utc(2026, 1, 1, 12, 0, 0);
      DateTime nextTick() {
        clock = clock.add(const Duration(seconds: 10));
        return clock;
      }

      final client = MockClient.streaming((request, _) async {
        final bytes = Uint8List(100);
        return http.StreamedResponse(
          Stream<List<int>>.value(bytes),
          200,
          contentLength: bytes.length,
          headers: {'content-type': 'audio/ogg'},
        );
      });

      final cache = AudioStreamCache(
        maxBytes: 250, // Fits at most 2 x 100-byte entries
        overrideDir: tempDir,
        client: client,
        now: nextTick,
        touchThrottle: Duration.zero,
      );
      addTearDown(cache.dispose);

      final keyA = AudioStreamCache.computeCacheKey(
        serverId: 'srv',
        trackId: 'A',
        format: 'opus',
        maxBitRate: 192,
      );
      final keyB = AudioStreamCache.computeCacheKey(
        serverId: 'srv',
        trackId: 'B',
        format: 'opus',
        maxBitRate: 192,
      );
      final keyC = AudioStreamCache.computeCacheKey(
        serverId: 'srv',
        trackId: 'C',
        format: 'opus',
        maxBitRate: 192,
      );

      final pathA = await cache.prefetch(
        keyA,
        Uri.parse('https://music.example.com/rest/stream.view?id=A'),
        fileExtension: 'opus',
      );
      final pathB = await cache.prefetch(
        keyB,
        Uri.parse('https://music.example.com/rest/stream.view?id=B'),
        fileExtension: 'opus',
      );
      expect(pathA, isNotNull);
      expect(pathB, isNotNull);
      expect(await cache.currentSizeBytes(), 200);
      expect(await cache.entryCount(), 2);

      // Touch A via getCachedPathSync so B becomes LRU.
      expect(cache.getCachedPathSync(keyA), equals(pathA));
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Insert C -> total 300 > 250, so B must be evicted.
      final pathC = await cache.prefetch(
        keyC,
        Uri.parse('https://music.example.com/rest/stream.view?id=C'),
        fileExtension: 'opus',
      );
      expect(pathC, isNotNull);
      expect(await cache.currentSizeBytes(), 200);
      expect(await cache.entryCount(), 2);
      expect(File(pathB!).existsSync(), isFalse);
      expect(cache.getCachedPathSync(keyB), isNull);
      expect(File(pathA!).existsSync(), isTrue);
      expect(File(pathC!).existsSync(), isTrue);

      // Shrink budget via setMaxBytes -> oldest remaining (A or C) evicted down to <= 100.
      // Note: cache.getCachedPathSync(keyB) was a miss; A was touched at t=30s, C inserted at t=40s, so A is LRU.
      cache.setMaxBytes(100);
      expect(await cache.currentSizeBytes(), 100);
      expect(await cache.entryCount(), 1);
      expect(cache.getCachedPathSync(keyA), isNull);
      expect(File(pathA).existsSync(), isFalse);
      expect(cache.getCachedPathSync(keyC), equals(pathC));

      // Clear wipes everything.
      await cache.clear();
      expect(await cache.currentSizeBytes(), 0);
      expect(await cache.entryCount(), 0);
      expect(cache.getCachedPathSync(keyC), isNull);
      expect(File(pathC).existsSync(), isFalse);
    });

    test('AudioStreamCache.disabled() is a clean no-op', () async {
      final cache = AudioStreamCache.disabled();
      addTearDown(cache.dispose);

      expect(cache.isSupported, isFalse);
      await cache.warmUp();
      expect(cache.getCachedPathSync('any-key'), isNull);
      expect(
        await cache.prefetch(
          'any-key',
          Uri.parse('https://music.example.com/rest/stream.view?id=1'),
        ),
        isNull,
      );
      expect(await cache.currentSizeBytes(), 0);
      expect(await cache.entryCount(), 0);
      await cache.clear();
    });

    test('contentLength mismatch deletes .part file and fails cleanly without caching truncated stream', () async {
      final cacheKey = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-trunc',
        format: 'flac',
        maxBitRate: 0,
      );
      final client = MockClient.streaming((request, _) async {
        // Declare 1024 bytes but only deliver 64 bytes -> truncated stream.
        return http.StreamedResponse(
          Stream<List<int>>.value(List<int>.filled(64, 0x2A)),
          200,
          contentLength: 1024,
        );
      });

      final cache = AudioStreamCache(
        maxBytes: 1024 * 1024,
        overrideDir: tempDir,
        client: client,
      );
      addTearDown(cache.dispose);
      await cache.warmUp();

      final result = await cache.prefetch(
        cacheKey,
        Uri.parse('https://music.example.com/rest/stream.view?id=tr-trunc'),
        fileExtension: 'flac',
      );
      expect(result, isNull);
      expect(cache.getCachedPathSync(cacheKey), isNull);
      expect(await File(p.join(tempDir.path, '$cacheKey.flac')).exists(), isFalse);
      expect(await File(p.join(tempDir.path, '$cacheKey.flac.part')).exists(), isFalse);
      expect(await cache.entryCount(), 0);
    });

    test('per-chunk stream timeout cleans .part file and clears in-flight entry so subsequent prefetch retries', () async {
      var attempt = 0;
      final cacheKey = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-stall',
        format: 'opus',
        maxBitRate: 192,
      );
      final client = MockClient.streaming((request, _) async {
        attempt++;
        if (attempt == 1) {
          final ctrl = StreamController<List<int>>();
          addTearDown(ctrl.close);
          ctrl.add(const [1, 2, 3, 4]);
          // Intentionally never close or emit more chunks -> triggers chunkTimeout.
          return http.StreamedResponse(ctrl.stream, 200);
        }
        const okBytes = [9, 8, 7, 6, 5];
        return http.StreamedResponse(
          Stream<List<int>>.value(okBytes),
          200,
          contentLength: okBytes.length,
        );
      });

      final cache = AudioStreamCache(
        maxBytes: 1024 * 1024,
        overrideDir: tempDir,
        client: client,
        chunkTimeout: const Duration(milliseconds: 60),
      );
      addTearDown(cache.dispose);
      await cache.warmUp();

      final first = await cache.prefetch(
        cacheKey,
        Uri.parse('https://music.example.com/rest/stream.view?id=tr-stall'),
        fileExtension: 'opus',
      );
      expect(first, isNull);
      expect(await File(p.join(tempDir.path, '$cacheKey.opus.part')).exists(), isFalse);

      // Not stuck in _inFlight -> retry succeeds.
      final second = await cache.prefetch(
        cacheKey,
        Uri.parse('https://music.example.com/rest/stream.view?id=tr-stall'),
        fileExtension: 'opus',
      );
      expect(attempt, 2);
      expect(second, isNotNull);
      expect(await File(second!).readAsBytes(), [9, 8, 7, 6, 5]);
    });

    test('getCachedPathSync evicts stale entry when backing file was deleted externally', () async {
      final cacheKey = AudioStreamCache.computeCacheKey(
        serverId: 'srv-1',
        trackId: 'tr-evict',
        format: 'mp3',
        maxBitRate: 320,
      );
      final cachedFile = File(p.join(tempDir.path, '$cacheKey.mp3'));
      await cachedFile.writeAsBytes(Uint8List.fromList(List<int>.filled(128, 3)));

      final cache = AudioStreamCache(
        maxBytes: 1024 * 1024,
        overrideDir: tempDir,
        client: MockClient((_) async => http.Response('unexpected', 500)),
      );
      addTearDown(cache.dispose);
      await cache.warmUp();

      expect(cache.getCachedPathSync(cacheKey), cachedFile.path);
      expect(await cache.entryCount(), 1);

      await cachedFile.delete();
      expect(cache.getCachedPathSync(cacheKey), isNull);
      expect(await cache.entryCount(), 0);
      expect(await cache.currentSizeBytes(), 0);
    });
  });

  group('CoverDiskCache cross-bucket concurrent dedup', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'kikite_cover_cross_bucket_test_',
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('smaller bucket awaits in-flight larger bucket instead of issuing duplicate HTTP', () async {
      var requestCount = 0;
      final gate = Completer<void>();
      final payload = Uint8List.fromList(List<int>.filled(128, 0xAA));
      final client = MockClient((req) async {
        requestCount++;
        await gate.future;
        return http.Response.bytes(payload, 200);
      });

      final cache = CoverDiskCache(
        maxBytes: 1024 * 1024,
        resolveCacheDir: () async => tempDir.path,
        httpClient: client,
      );
      addTearDown(cache.dispose);

      final uri640 = Uri.parse(
        'https://music.example.com/rest/getCoverArt.view?id=al-race&size=640&s=a&t=1',
      );
      final uri256 = Uri.parse(
        'https://music.example.com/rest/getCoverArt.view?id=al-race&size=256&s=b&t=2',
      );
      final uri128 = Uri.parse(
        'https://music.example.com/rest/getCoverArt.view?id=al-race&size=128&s=c&t=3',
      );

      final f640 = cache.getOrFetch(uri640, 640);
      final f256 = cache.getOrFetch(uri256, 256);
      final f128 = cache.getOrFetch(uri128, 128);

      gate.complete();
      final results = await Future.wait([f640, f256, f128]);

      expect(requestCount, 1);
      expect(results[0], isNotNull);
      expect(results[1], equals(results[0]));
      expect(results[2], equals(results[0]));
    });
  });

  group('DesktopIntegrationCoordinator MPRIS cover cache', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'kikite_mpris_cover_test_',
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    const srv = ServerConfig(
      id: 'srv-1',
      name: 'Test Server',
      baseUrl: 'https://music.example.com',
      username: 'alice',
      authMode: AuthMode.token,
      credential: 'secret',
    );

    const track = Track(
      id: 'tr-1',
      title: 'Track 1',
      artist: 'Artist 1',
      album: 'Album 1',
      albumId: 'al-1',
      coverArt: 'cov-1',
      duration: 180,
    );

    test('uses local file:// URI from CoverDiskCache (640 bucket) with 0 HTTP requests on cache hit', () async {
      var requestCount = 0;
      final client = MockClient((req) async {
        requestCount++;
        return http.Response.bytes(Uint8List.fromList([1, 2, 3, 4]), 200);
      });
      final coverCache = CoverDiskCache(
        maxBytes: 1024 * 1024,
        resolveCacheDir: () async => tempDir.path,
        httpClient: client,
      );
      addTearDown(coverCache.dispose);

      // Pre-populate the 640px cache bucket (as player UI / prefetch does).
      final coverUri640 = buildCoverArtUri(srv, track.coverArt, size: 640)!;
      final cachedPath = await coverCache.getOrFetch(coverUri640, 640);
      expect(cachedPath, isNotNull);
      expect(requestCount, 1);

      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);
      final ctrl = PlaybackController(
        player: fakePlayer,
        getServer: () => srv,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getNetworkCondition: () => NetworkCondition.wifi,
      );
      addTearDown(ctrl.dispose);

      final controls = _RecordingMediaControls();
      final coordinator = DesktopIntegrationCoordinator(
        controller: ctrl,
        getActiveServer: () => srv,
        coverDiskCache: coverCache,
        mediaControls: controls,
        wakeLock: _NoopWakeLock(),
        discordRpc: _NoopDiscordRpc(),
        coverResolver: DiscordCoverResolver(),
        enabled: true,
      );
      addTearDown(coordinator.dispose);

      await coordinator.start();
      await ctrl.playTrack(track);
      await Future<void>.delayed(Duration.zero);

      expect(requestCount, 1); // Zero extra HTTP requests from MPRIS!
      final withTrack = controls.snapshots.where((s) => s.track?.id == track.id).toList();
      expect(withTrack, isNotEmpty);
      expect(withTrack.last.artUrl, equals(Uri.file(cachedPath!).toString()));
    });
  });

  group('PlaybackController upcoming lyrics prefetch', () {
    const srv = ServerConfig(
      id: 'srv-lyrics',
      name: 'Lyrics Server',
      baseUrl: 'https://music.example.com',
      username: 'alice',
      authMode: AuthMode.token,
      credential: 'secret',
    );

    Track makeTrack(String id) => Track(
      id: id,
      title: 'Track $id',
      artist: 'Artist',
      album: 'Album',
      albumId: 'al-1',
      duration: 180,
    );

    test(
      'prefetches next 2 upcoming tracks, deduplicates across ticks, and skips federated/public tracks',
      () async {
        final prefetched = <String>[];
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        final ctrl = PlaybackController(
          player: fakePlayer,
          getServer: () => srv,
          getClient: () => null,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getNetworkCondition: () => NetworkCondition.wifi,
          getPublicStreamUrl: (track) =>
              track.id == 'pub-1' ? 'https://public.example/stream/pub-1' : null,
          prefetchLyrics: (track) async {
            prefetched.add(track.id);
          },
        );
        addTearDown(ctrl.dispose);

        final queue = [
          makeTrack('t1'),
          makeTrack('t2'),
          makeTrack('t3'),
          makeTrack('t4'),
          makeTrack('fed:remote:t5'),
          makeTrack('pub-1'),
          makeTrack('t7'),
        ];

        await ctrl.playTracks(queue, startIndex: 0);
        // Debounce is 300ms — wait slightly longer.
        await Future<void>.delayed(const Duration(milliseconds: 380));
        expect(prefetched, equals(['t2', 't3']));

        // Advance to index 1 -> t3 is already prefetched, only t4 should be added.
        await ctrl.next();
        await Future<void>.delayed(const Duration(milliseconds: 380));
        expect(prefetched, equals(['t2', 't3', 't4']));

        // Advance to index 3 (t4) -> next two are federated & public-share, both skipped.
        await ctrl.jumpToQueueIndex(3);
        await Future<void>.delayed(const Duration(milliseconds: 380));
        expect(prefetched, equals(['t2', 't3', 't4']));

        // Advance to index 5 (pub-1) with RepeatMode.all -> next two wrap to t7 and t1.
        while (ctrl.state.queue.repeatMode != RepeatMode.all) {
          await ctrl.cycleRepeatMode();
        }
        await ctrl.jumpToQueueIndex(5);
        await Future<void>.delayed(const Duration(milliseconds: 380));
        expect(prefetched, equals(['t2', 't3', 't4', 't7', 't1']));

        // Switching servers clears dedup cache so t2/t3 can be prefetched again.
        await ctrl.onServerSwitched();
        await ctrl.playTracks(queue, startIndex: 0);
        await Future<void>.delayed(const Duration(milliseconds: 380));
        expect(prefetched, equals(['t2', 't3', 't4', 't7', 't1', 't2', 't3']));
      },
    );
  });
}
