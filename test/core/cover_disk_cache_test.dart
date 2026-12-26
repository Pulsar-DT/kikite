import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/cache/cover_disk_cache.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('CoverDiskCache', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('kikite_cover_cache_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('computeCacheKey strips volatile Subsonic auth params and separates size buckets', () {
      const url1 =
          'https://music.example.com/rest/getCoverArt.view?v=1.16.1&c=Kikite&f=json&u=alice&s=salt1&t=tok1&id=al-42&size=256';
      const url2 =
          'https://music.example.com/rest/getCoverArt.view?id=al-42&size=256&u=alice&s=salt2&t=tok2&v=1.16.1&c=Kikite&f=json';
      const urlOtherAlbum =
          'https://music.example.com/rest/getCoverArt.view?id=al-99&size=256&s=salt1&t=tok1';

      expect(
        CoverDiskCache.computeCacheKey(url1, 256),
        equals(CoverDiskCache.computeCacheKey(url2, 256)),
      );
      expect(
        CoverDiskCache.computeCacheKey(url1, 256),
        isNot(equals(CoverDiskCache.computeCacheKey(url1, 384))),
      );
      expect(
        CoverDiskCache.computeCacheKey(url1, 256),
        isNot(equals(CoverDiskCache.computeCacheKey(urlOtherAlbum, 256))),
      );
    });

    test('fetches once, writes to disk, and serves subsequent hits without HTTP', () async {
      var requestCount = 0;
      final payload = Uint8List.fromList(List<int>.filled(64, 0xAB));
      final client = MockClient((req) async {
        requestCount++;
        return http.Response.bytes(payload, 200);
      });
      final cache = CoverDiskCache(
        maxBytes: 1024 * 1024,
        resolveCacheDir: () async => tempDir.path,
        httpClient: client,
      );
      addTearDown(cache.dispose);

      final uri = Uri.parse(
        'https://music.example.com/rest/getCoverArt.view?id=al-1&size=256&s=abc&t=123',
      );
      expect(cache.getCachedPathSync(uri.toString(), 256), isNull);

      final path1 = await cache.getOrFetch(uri, 256);
      expect(path1, isNotNull);
      expect(File(path1!).existsSync(), isTrue);
      expect(File(path1).readAsBytesSync(), equals(payload));
      expect(requestCount, 1);

      // Sync lookup hits immediately even with rotated Subsonic salt/token.
      final rotatedUri = Uri.parse(
        'https://music.example.com/rest/getCoverArt.view?id=al-1&size=256&s=xyz&t=999',
      );
      expect(cache.getCachedPathSync(rotatedUri.toString(), 256), equals(path1));

      final path2 = await cache.getOrFetch(rotatedUri, 256);
      expect(path2, equals(path1));
      expect(requestCount, 1);
      expect(await cache.currentSizeBytes(), 64);
    });

    test('deduplicates concurrent in-flight fetches for the same key', () async {
      var requestCount = 0;
      final gate = Completer<void>();
      final payload = Uint8List.fromList(List<int>.filled(128, 0xCD));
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

      final uri = Uri.parse('https://music.example.com/rest/getCoverArt.view?id=al-7&size=384');
      final f1 = cache.getOrFetch(uri, 384);
      final f2 = cache.getOrFetch(uri, 384);
      final f3 = cache.getOrFetch(uri, 384);

      gate.complete();
      final results = await Future.wait([f1, f2, f3]);

      expect(requestCount, 1);
      expect(results[0], isNotNull);
      expect(results[1], equals(results[0]));
      expect(results[2], equals(results[0]));
    });

    test('evicts least-recently-used entries by mtime when exceeding maxBytes', () async {
      var clock = DateTime.utc(2026, 1, 1, 12, 0, 0);
      DateTime nextTick() {
        clock = clock.add(const Duration(seconds: 10));
        return clock;
      }

      final client = MockClient((req) async {
        // Each cover is 100 bytes.
        return http.Response.bytes(Uint8List(100), 200);
      });

      final cache = CoverDiskCache(
        maxBytes: 250, // Fits at most 2 x 100-byte files
        resolveCacheDir: () async => tempDir.path,
        httpClient: client,
        now: nextTick,
        touchThrottle: Duration.zero,
      );
      addTearDown(cache.dispose);

      final uriA = Uri.parse('https://music.example.com/rest/getCoverArt.view?id=al-A&size=256');
      final uriB = Uri.parse('https://music.example.com/rest/getCoverArt.view?id=al-B&size=256');
      final uriC = Uri.parse('https://music.example.com/rest/getCoverArt.view?id=al-C&size=256');

      final pathA = await cache.getOrFetch(uriA, 256); // t=10s
      final pathB = await cache.getOrFetch(uriB, 256); // t=20s
      expect(pathA, isNotNull);
      expect(pathB, isNotNull);
      expect(await cache.currentSizeBytes(), 200);

      // Touch A so B becomes the least-recently-used entry (A -> t=30s, B -> t=20s).
      await cache.getOrFetch(uriA, 256);

      // Insert C (t=40s) -> total would be 300 > 250, so B must be evicted.
      final pathC = await cache.getOrFetch(uriC, 256);
      expect(pathC, isNotNull);

      expect(await cache.currentSizeBytes(), lessThanOrEqualTo(250));
      expect(File(pathB!).existsSync(), isFalse);
      expect(File(pathA!).existsSync(), isTrue);
      expect(File(pathC!).existsSync(), isTrue);
      expect(cache.getCachedPathSync(uriB.toString(), 256), isNull);
      expect(cache.getCachedPathSync(uriA.toString(), 256), equals(pathA));
      expect(cache.getCachedPathSync(uriC.toString(), 256), equals(pathC));
    });

    test('reuses larger cached size bucket for smaller bucket requests without HTTP', () async {
      var requestCount = 0;
      final payload = Uint8List.fromList(List<int>.filled(96, 0xEF));
      final client = MockClient((req) async {
        requestCount++;
        return http.Response.bytes(payload, 200);
      });
      final cache = CoverDiskCache(
        maxBytes: 1024 * 1024,
        resolveCacheDir: () async => tempDir.path,
        httpClient: client,
      );
      addTearDown(cache.dispose);

      final uri640 = Uri.parse(
        'https://music.example.com/rest/getCoverArt.view?id=al-hi&size=640&s=a&t=1',
      );
      final path640 = await cache.getOrFetch(uri640, 640);
      expect(path640, isNotNull);
      expect(requestCount, 1);

      for (final smallerBucket in [128, 256, 384]) {
        final smallerUri = Uri.parse(
          'https://music.example.com/rest/getCoverArt.view?id=al-hi&size=$smallerBucket&s=b&t=2',
        );
        expect(
          cache.getCachedPathSync(smallerUri.toString(), smallerBucket),
          equals(path640),
        );
        final resolved = await cache.getOrFetch(smallerUri, smallerBucket);
        expect(resolved, equals(path640));
      }
      expect(requestCount, 1);
    });

    test('rejects non-image error Content-Types (text/*, json, xml)', () async {
      final disallowed = [
        'text/html; charset=utf-8',
        'text/plain',
        'application/json',
        'application/xml',
        'application/problem+json',
      ];
      for (var i = 0; i < disallowed.length; i++) {
        final ct = disallowed[i];
        final client = MockClient((req) async {
          return http.Response(
            'error body',
            200,
            headers: {'content-type': ct},
          );
        });
        final cache = CoverDiskCache(
          maxBytes: 1024 * 1024,
          resolveCacheDir: () async => tempDir.path,
          httpClient: client,
        );
        addTearDown(cache.dispose);

        final uri = Uri.parse(
          'https://music.example.com/rest/getCoverArt.view?id=bad-$i&size=256',
        );
        expect(
          await cache.getOrFetch(uri, 256),
          isNull,
          reason: 'Content-Type "$ct" should be rejected',
        );
      }
      expect(tempDir.listSync(), isEmpty);
    });

    test('rejects responses exceeding 20 MiB byte cap without caching', () async {
      final overLimit = 20 * 1024 * 1024 + 1;
      final client = MockClient.streaming((req, _) async {
        return http.StreamedResponse(
          Stream<List<int>>.value(Uint8List(16)),
          200,
          contentLength: overLimit,
          headers: {'content-type': 'image/jpeg'},
        );
      });
      final cache = CoverDiskCache(
        maxBytes: 100 * 1024 * 1024,
        resolveCacheDir: () async => tempDir.path,
        httpClient: client,
      );
      addTearDown(cache.dispose);

      final uri = Uri.parse(
        'https://music.example.com/rest/getCoverArt.view?id=huge&size=640',
      );
      expect(await cache.getOrFetch(uri, 640), isNull);
      expect(tempDir.listSync(), isEmpty);
    });

    test('immediately cancels response stream on rejected/oversized responses without draining', () async {
      final overLimit = 20 * 1024 * 1024 + 1;
      final cases = <({String id, int status, String contentType, int? length})>[
        (id: 'err-status', status: 500, contentType: 'image/jpeg', length: null),
        (id: 'bad-ct', status: 200, contentType: 'text/html', length: null),
        (id: 'too-big', status: 200, contentType: 'image/jpeg', length: overLimit),
      ];

      for (final c in cases) {
        final cancelled = Completer<void>();
        // Never-ending stream: drain() would hang until timeout, whereas
        // immediate cancel() completes promptly and triggers onCancel.
        final controller = StreamController<List<int>>(
          onCancel: () {
            if (!cancelled.isCompleted) cancelled.complete();
          },
        );
        addTearDown(controller.close);

        final client = MockClient.streaming((req, _) async {
          return http.StreamedResponse(
            controller.stream,
            c.status,
            contentLength: c.length,
            headers: {'content-type': c.contentType},
          );
        });
        final cache = CoverDiskCache(
          maxBytes: 100 * 1024 * 1024,
          resolveCacheDir: () async => tempDir.path,
          httpClient: client,
        );
        addTearDown(cache.dispose);

        final uri = Uri.parse(
          'https://music.example.com/rest/getCoverArt.view?id=${c.id}&size=256',
        );
        final result = await cache
            .getOrFetch(uri, 256)
            .timeout(const Duration(seconds: 2));
        expect(result, isNull, reason: 'case ${c.id} should return null');
        await cancelled.future.timeout(const Duration(seconds: 2));
      }
      expect(tempDir.listSync(), isEmpty);
    });
  });

  group('classifyConnectivityResults offline detection', () {
    test('returns NetworkCondition.offline for none or empty results', () {
      expect(
        classifyConnectivityResults([ConnectivityResult.none]),
        NetworkCondition.offline,
      );
      expect(
        classifyConnectivityResults(const []),
        NetworkCondition.offline,
      );
      expect(
        classifyConnectivityResults([
          ConnectivityResult.none,
          ConnectivityResult.none,
        ]),
        NetworkCondition.offline,
      );
    });

    test('returns wifi/cellular when a real interface is present alongside none', () {
      expect(
        classifyConnectivityResults([
          ConnectivityResult.none,
          ConnectivityResult.wifi,
        ]),
        NetworkCondition.wifi,
      );
      expect(
        classifyConnectivityResults([
          ConnectivityResult.none,
          ConnectivityResult.mobile,
        ]),
        NetworkCondition.cellular,
      );
    });
  });

  group('PlaybackController queue-next cover prefetch', () {
    const srv = ServerConfig(
      id: 'srv-1',
      name: 'Test Server',
      baseUrl: 'https://music.example.com',
      username: 'alice',
      authMode: AuthMode.token,
      credential: 'secret',
    );

    List<Track> sampleTracks(int count) => [
      for (var i = 0; i < count; i++)
        Track(
          id: 'tr-$i',
          title: 'Track $i',
          artist: 'Artist $i',
          album: 'Album $i',
          albumId: 'al-$i',
          coverArt: 'cov-$i',
          duration: 180,
        ),
    ];

    test('prefetches current + next 3 tracks cover art and skips local covers', () async {
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      final prefetchedIds = <String>[];
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => srv,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getNetworkCondition: () => NetworkCondition.wifi,
        getLocalCoverPath: (t) => t.id == 'tr-1' ? '/local/cov-1.jpg' : null,
        prefetchCoverArt: (uri, sizeBucket) async {
          prefetchedIds.add('${uri.queryParameters['id']}@$sizeBucket');
        },
      );
      addTearDown(ctrl.dispose);

      await ctrl.playTracks(sampleTracks(6), startIndex: 0);
      await Future<void>.delayed(Duration.zero);

      // Should prefetch tr-0, skip tr-1 (local cover), prefetch tr-2, tr-3; not tr-4/tr-5.
      expect(prefetchedIds, equals(['cov-0@640', 'cov-2@640', 'cov-3@640']));
    });

    test('skips cover prefetch when device is offline', () async {
      final fake = FakePlayerService();
      addTearDown(fake.dispose);

      final prefetched = <Uri>[];
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => srv,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getNetworkCondition: () => NetworkCondition.offline,
        prefetchCoverArt: (uri, _) async {
          prefetched.add(uri);
        },
      );
      addTearDown(ctrl.dispose);

      await ctrl.playTracks(sampleTracks(5), startIndex: 0);
      await Future<void>.delayed(Duration.zero);

      expect(prefetched, isEmpty);
    });
  });
}
