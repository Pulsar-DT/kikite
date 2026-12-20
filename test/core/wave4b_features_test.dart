import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/server_url_resolver.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/cast/cast_bridge.dart';
import 'package:kikite/core/cast/cast_controller.dart';
import 'package:kikite/core/cast/local_cast_server.dart';
import 'package:kikite/core/desktop/shortcut_bindings.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:path/path.dart' as p;

import '../helpers/fake_player_service.dart';

class _MinimalCastBridge implements CastBridge {
  final _devices = StreamController<List<CastDeviceInfo>>.broadcast();
  final _session = StreamController<CastSessionSnapshot>.broadcast();
  final _media = StreamController<CastMediaStatusSnapshot?>.broadcast();
  final _pos = StreamController<Duration>.broadcast();

  @override
  bool get isSupported => true;

  @override
  Stream<List<CastDeviceInfo>> get devicesStream => _devices.stream;

  @override
  Stream<CastSessionSnapshot> get sessionStream => _session.stream;

  @override
  Stream<CastMediaStatusSnapshot?> get mediaStatusStream => _media.stream;

  @override
  Stream<Duration> get positionStream => _pos.stream;

  @override
  Future<void> initialize() async {}
  @override
  Future<void> startDiscovery({bool activeScan = false}) async {}
  @override
  Future<void> stopDiscovery() async {}
  @override
  Future<bool> connect(CastDeviceInfo device) async => true;
  @override
  Future<void> disconnect({bool stopCasting = true}) async {}
  @override
  Future<void> loadQueue(
    List<CastQueueEntry> items, {
    int startIndex = 0,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> next() async {}
  @override
  Future<void> previous() async {}
  @override
  Future<void> jumpToItemAt(int index) async {}
  @override
  Future<void> setVolume(double volume01) async {}
  @override
  Future<void> dispose() async {
    await _devices.close();
    await _session.close();
    await _media.close();
    await _pos.close();
  }
}

void main() {
  group('1. TaggerCandidate.confidencePercent & re-identify API', () {
    test('normalizes Onzoku 0..100 confidence values without multiplying by 100 again', () {
      const low = TaggerCandidate(id: 'c1', confidence: 21.21, distance: 0.7879);
      const mid = TaggerCandidate(id: 'c2', confidence: 72.4, distance: 0.276);
      const high = TaggerCandidate(id: 'c3', confidence: 99.99, distance: 0.0001);
      const exact100 = TaggerCandidate(id: 'c4', confidence: 100.0, distance: 0.0);
      const clampedHigh = TaggerCandidate(id: 'c5', confidence: 128.0, distance: 0.0);
      const nearZeroOnzoku = TaggerCandidate(id: 'c6', confidence: 0.5, distance: 0.995);
      const tinyOnzoku = TaggerCandidate(id: 'c7', confidence: 0.4, distance: 0.996);
      const zero = TaggerCandidate(id: 'c8', confidence: 0.0, distance: 1.0);
      const negative = TaggerCandidate(id: 'c9', confidence: -12.0, distance: 1.0);

      expect(low.confidencePercent, 21);
      expect(mid.confidencePercent, 72);
      expect(high.confidencePercent, 100);
      expect(exact100.confidencePercent, 100);
      expect(clampedHigh.confidencePercent, 100);
      expect(nearZeroOnzoku.confidencePercent, 1);
      expect(tinyOnzoku.confidencePercent, 0);
      expect(zero.confidencePercent, 0);
      expect(negative.confidencePercent, 0);
    });

    test('still normalizes legacy 0..1 fraction confidence values accurately', () {
      const legacyHigh = TaggerCandidate(id: 'l1', confidence: 0.95, distance: 0.0);
      const legacyHighWithDist = TaggerCandidate(
        id: 'l2',
        confidence: 0.95,
        distance: 0.05,
      );
      const legacyMid = TaggerCandidate(id: 'l3', confidence: 0.62, distance: 0.38);
      const legacyOne = TaggerCandidate(id: 'l4', confidence: 1.0, distance: 0.0);

      expect(legacyHigh.confidencePercent, 95);
      expect(legacyHighWithDist.confidencePercent, 95);
      expect(legacyMid.confidencePercent, 62);
      expect(legacyOne.confidencePercent, 100);
    });

    test('reidentifyTaggerQueueItem sends POST /api/tagger/queue/reidentify with JSON payload', () async {
      Uri? capturedUri;
      String? capturedMethod;
      Map<String, dynamic>? capturedBody;

      final mockClient = MockClient((req) async {
        capturedUri = req.url;
        capturedMethod = req.method;
        capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'ok': true,
            'items': [
              {
                'id': 'q-1a',
                'status': 'needs_review',
                'files': ['/music/track1.flac'],
                'candidates': [
                  {
                    'id': 'cand-1',
                    'artist': 'Artist',
                    'album': 'Single 1',
                    'confidence': 88.4,
                    'distance': 0.116,
                  },
                ],
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      const server = ServerConfig(
        id: 'srv-tag',
        name: 'Onzoku',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.apiKey,
        credential: 'api-key-123',
        serverType: 'onzoku',
        onzokuVersion: '1.4.0',
      );
      final client = SubsonicClient(server, httpClient: mockClient);

      final items = await client.reidentifyTaggerQueueItem(
        'q-1',
        splitSingles: true,
      );

      expect(capturedMethod, 'POST');
      expect(capturedUri?.path, '/api/tagger/queue/reidentify');
      expect(capturedBody, {'queueId': 'q-1', 'splitSingles': true});
      expect(items, hasLength(1));
      expect(items.first.id, 'q-1a');
      expect(items.first.candidates.first.confidencePercent, 88);
    });
  });

  group('2. ServerProfile serialization, DB persistence & custom headers', () {
    test('JSON round-trip preserves localUrl, customHeaders, and allowSelfSignedCert', () {
      const profile = ServerProfile(
        id: 'srv-net-1',
        name: 'Home Onzoku',
        baseUrl: 'https://music.example.com',
        authMode: AuthMode.apiKey,
        username: 'rain',
        credential: 'secret-token',
        isActive: true,
        isAdmin: true,
        serverType: 'onzoku',
        serverVersion: '1.16.1',
        onzokuVersion: '1.4.2',
        localUrl: 'http://192.168.1.50:4100',
        customHeaders: {
          'CF-Access-Client-Id': 'cf-id-abc',
          'CF-Access-Client-Secret': 'cf-secret-xyz',
        },
        allowSelfSignedCert: true,
      );

      final encoded = jsonEncode(profile.toJson());
      final decoded = ServerConfig.fromJson(
        jsonDecode(encoded) as Map<String, dynamic>,
      );

      expect(decoded, equals(profile));
      expect(decoded.localUrl, 'http://192.168.1.50:4100');
      expect(decoded.customHeaders['CF-Access-Client-Id'], 'cf-id-abc');
      expect(decoded.customHeaders['CF-Access-Client-Secret'], 'cf-secret-xyz');
      expect(decoded.allowSelfSignedCert, isTrue);
    });

    test('fromJson remains backwards-compatible when networking fields are absent', () {
      final decoded = ServerConfig.fromJson({
        'id': 'legacy-1',
        'name': 'Legacy',
        'baseUrl': 'https://legacy.example.com',
        'authMode': 'token',
        'username': 'alice',
        'credential': 'pw',
      });

      expect(decoded.id, 'legacy-1');
      expect(decoded.localUrl, isNull);
      expect(decoded.customHeaders, isEmpty);
      expect(decoded.allowSelfSignedCert, isFalse);
    });

    test('AppDatabase upsertServer / loadServers round-trips networking QoL fields', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      const profile = ServerProfile(
        id: 'srv-db-1',
        name: 'Self-Hosted',
        baseUrl: 'https://wan.example.com',
        authMode: AuthMode.apiKey,
        username: 'rain',
        credential: 'key-1',
        isActive: true,
        localUrl: 'http://10.0.0.25:4100/',
        customHeaders: {'X-Proxy-Auth': 'top-secret'},
        allowSelfSignedCert: true,
      );

      await db.upsertServer(profile);
      final loaded = await db.loadServers();
      expect(loaded, hasLength(1));
      expect(loaded.first.localUrl, 'http://10.0.0.25:4100');
      expect(loaded.first.customHeaders, {'X-Proxy-Auth': 'top-secret'});
      expect(loaded.first.allowSelfSignedCert, isTrue);

      await db.deleteServer(profile.id);
      expect(await db.getSetting('server_net::${profile.id}'), isNull);
    });

    test('SubsonicClient injects server customHeaders into outgoing requests', () async {
      Map<String, String> receivedHeaders = const {};
      final mockClient = MockClient((req) async {
        receivedHeaders = req.headers;
        return http.Response(
          jsonEncode({
            'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      const server = ServerProfile(
        id: 'srv-hdr',
        name: 'Proxied',
        baseUrl: 'https://proxied.example.com',
        authMode: AuthMode.apiKey,
        credential: 'abc',
        customHeaders: {
          'CF-Access-Client-Id': 'id-99',
          'CF-Access-Client-Secret': 'sec-99',
        },
      );
      final client = SubsonicClient(server, httpClient: mockClient);
      await client.ping();

      expect(receivedHeaders['CF-Access-Client-Id'], 'id-99');
      expect(receivedHeaders['CF-Access-Client-Secret'], 'sec-99');
    });
  });

  group('3. ServerUrlResolver LAN primary, WAN failover & cache TTL', () {
    const dualServer = ServerProfile(
      id: 'srv-dual',
      name: 'Dual Home',
      baseUrl: 'https://music.example.com',
      localUrl: 'http://192.168.1.50:4100',
      authMode: AuthMode.apiKey,
      credential: 'key',
    );

    test('uses LAN localUrl when reachable and caches within TTL', () async {
      var now = DateTime(2026, 12, 20, 10, 0, 0);
      var probeCalls = 0;

      final resolver = ServerUrlResolver(
        cacheTtl: const Duration(seconds: 60),
        now: () => now,
        probe: (uri, timeout, {server}) async {
          probeCalls++;
          expect(uri.toString(), 'http://192.168.1.50:4100');
          return true;
        },
      );

      final first = await resolver.resolveBaseUrl(dualServer);
      final second = await resolver.resolveBaseUrl(dualServer);

      expect(first, 'http://192.168.1.50:4100');
      expect(second, 'http://192.168.1.50:4100');
      expect(probeCalls, 1);
      expect(resolver.isUsingLocalUrl(dualServer.id), isTrue);

      final resolvedServer = await resolver.resolveServer(dualServer);
      expect(resolvedServer.effectiveBaseUrl, 'http://192.168.1.50:4100');
      expect(resolvedServer.isUsingLocalUrl, isTrue);
    });

    test('automatically fails over to WAN when LAN probe fails or throws, and re-probes after TTL expiry', () async {
      var now = DateTime(2026, 12, 20, 10, 0, 0);
      var lanReachable = false;
      var probeCalls = 0;

      final resolver = ServerUrlResolver(
        cacheTtl: const Duration(seconds: 30),
        now: () => now,
        probe: (uri, timeout, {server}) async {
          probeCalls++;
          if (!lanReachable) {
            throw const SocketException('Network unreachable');
          }
          return true;
        },
      );

      final wan = await resolver.resolveBaseUrl(dualServer);
      expect(wan, 'https://music.example.com');
      expect(resolver.isUsingLocalUrl(dualServer.id), isFalse);
      expect(probeCalls, 1);

      // Still cached 20s later.
      now = now.add(const Duration(seconds: 20));
      lanReachable = true;
      expect(await resolver.resolveBaseUrl(dualServer), 'https://music.example.com');
      expect(probeCalls, 1);

      // Cache expires after 31s -> probes again and upgrades back to LAN.
      now = now.add(const Duration(seconds: 15));
      expect(await resolver.resolveBaseUrl(dualServer), 'http://192.168.1.50:4100');
      expect(resolver.isUsingLocalUrl(dualServer.id), isTrue);
      expect(probeCalls, 2);

      // Manual invalidation forces immediate re-probe.
      lanReachable = false;
      resolver.invalidate(dualServer.id);
      expect(await resolver.resolveBaseUrl(dualServer), 'https://music.example.com');
      expect(probeCalls, 3);
    });

    test('skips probing when localUrl is absent', () async {
      var probeCalls = 0;
      const wanOnly = ServerProfile(
        id: 'srv-wan',
        name: 'WAN Only',
        baseUrl: 'https://wan.example.com',
        authMode: AuthMode.apiKey,
        credential: 'key',
      );
      final resolver = ServerUrlResolver(
        probe: (uri, timeout, {server}) async {
          probeCalls++;
          return true;
        },
      );
      expect(await resolver.resolveBaseUrl(wanOnly), 'https://wan.example.com');
      expect(probeCalls, 0);
    });
  });

  group('4. DownloadManager pauseAll/resumeAll & offline search filtering', () {
    test('pauseAll suspends queue pumping and resumeAll restores active downloads', () async {
      final tempRoot = await Directory.systemTemp.createTemp('kikite_w4b_dl_');
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await db.close();
        if (tempRoot.existsSync()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final audioPayload = List<int>.filled(64, 42);
      var streamRequests = 0;
      http.Client createHttp() => MockClient.streaming((req, _) async {
        if (req.url.path.contains('/rest/stream')) {
          streamRequests++;
          return http.StreamedResponse(
            Stream.value(audioPayload),
            200,
            headers: {'content-length': '${audioPayload.length}'},
          );
        }
        return http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({'subsonic-response': {'status': 'ok', 'version': '1.16.1'}}),
            ),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      const srv = ServerConfig(
        id: 'srv-dl-1',
        name: 'DL Server',
        baseUrl: 'http://127.0.0.1:4100',
        authMode: AuthMode.apiKey,
        credential: 'k',
      );
      final client = SubsonicClient(srv, httpClient: createHttp());

      final manager = DownloadManager(
        db: db,
        getServer: () => srv,
        getClient: () => client,
        getQualityPreset: () => AudioQualityPreset.max,
        getCapMb: () => 512,
        resolveRootDir: () async => tempRoot.path,
        createHttpClient: createHttp,
      );
      addTearDown(manager.dispose);

      await manager.bindServer(srv);
      await manager.pauseAll();
      expect(manager.state.isPaused, isTrue);

      const track = Track(
        id: 'dl-tr-1',
        title: 'Midnight Express',
        artist: 'Synthwave Collective',
        album: 'Neon Roads',
        albumId: 'al-neon',
        duration: 210,
        suffix: 'flac',
        bitRate: 950,
      );
      await manager.enqueueTracks([track]);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // While paused, track stays queued and no stream request is started.
      expect(streamRequests, 0);
      expect(manager.state.tracks['dl-tr-1']?.status, DownloadTaskStatus.queued);

      await manager.resumeAll();
      expect(manager.state.isPaused, isFalse);

      // Give queue a moment to process the resumed download.
      for (var i = 0; i < 30; i++) {
        if (manager.state.tracks['dl-tr-1']?.status == DownloadTaskStatus.completed) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }

      expect(streamRequests, greaterThanOrEqualTo(1));
      expect(manager.state.tracks['dl-tr-1']?.status, DownloadTaskStatus.completed);
    });

    test('filterOfflineTracks & filterOfflineContainers match title, artist, album, format, and bitrate', () {
      final t1 = OfflineTrackEntry(
        track: const Track(
          id: 't1',
          title: 'Starlight Overdrive',
          artist: 'Neon Pulse',
          album: 'Midnight City',
          suffix: 'flac',
          bitRate: 1024,
        ),
        status: DownloadTaskStatus.completed,
        localPath: '/offline/t1.flac',
        coverPath: null,
        lyricsJson: null,
        qualityPreset: 'max',
        format: 'flac',
        bitRate: 1024,
        fileBytes: 25000000,
        bytesReceived: 25000000,
        totalBytes: 25000000,
        addedAt: DateTime(2026),
        lastPlayedAt: DateTime(2026),
      );
      final t2 = OfflineTrackEntry(
        track: const Track(
          id: 't2',
          title: 'Acoustic Rain',
          artist: 'Forest Folk',
          album: 'Quiet Morning',
          suffix: 'opus',
          bitRate: 160,
        ),
        status: DownloadTaskStatus.completed,
        localPath: '/offline/t2.opus',
        coverPath: null,
        lyricsJson: null,
        qualityPreset: 'normal',
        format: 'opus',
        bitRate: 160,
        fileBytes: 4000000,
        bytesReceived: 4000000,
        totalBytes: 4000000,
        addedAt: DateTime(2026),
        lastPlayedAt: DateTime(2026),
      );

      expect(filterOfflineTracks([t1, t2], query: ''), hasLength(2));
      expect(
        filterOfflineTracks([t1, t2], query: 'starlight').map((e) => e.track.id),
        ['t1'],
      );
      expect(
        filterOfflineTracks([t1, t2], query: 'forest').map((e) => e.track.id),
        ['t2'],
      );
      expect(
        filterOfflineTracks([t1, t2], query: 'midnight').map((e) => e.track.id),
        ['t1'],
      );
      expect(
        filterOfflineTracks([t1, t2], query: 'opus 160').map((e) => e.track.id),
        ['t2'],
      );
      expect(
        filterOfflineTracks([t1, t2], query: 'flac').map((e) => e.track.id),
        ['t1'],
      );

      final c1 = OfflineContainerEntry(
        type: 'album',
        id: 'al-1',
        title: 'Midnight City',
        subtitle: 'Neon Pulse',
        coverId: '',
        trackIds: const ['t1'],
        addedAt: DateTime(2026),
      );
      final c2 = OfflineContainerEntry(
        type: 'playlist',
        id: 'pl-1',
        title: 'Chill Study',
        subtitle: '1 track',
        coverId: '',
        trackIds: const ['t2'],
        addedAt: DateTime(2026),
      );

      final trackMap = {'t1': t1, 't2': t2};
      // Matches container by embedded track's format ("opus") or title.
      expect(
        filterOfflineContainers([c1, c2], trackMap, query: 'opus').map((c) => c.id),
        ['pl-1'],
      );
      expect(
        filterOfflineContainers([c1, c2], trackMap, query: 'midnight').map((c) => c.id),
        ['al-1'],
      );
    });
  });

  group('5. ShortcutBindings defaults, remapping, JSON round-trip & reset', () {
    test('provides Wave 4B defaults (H, Y, I, Ctrl/Cmd+F) and matches keys accurately', () {
      const defaults = ShortcutBindings.defaults;

      expect(
        defaults.comboFor(ShortcutAction.toggleStar),
        const ShortcutKeyCombo(keyId: 'keyH'),
      );
      expect(
        defaults.comboFor(ShortcutAction.toggleLyrics),
        const ShortcutKeyCombo(keyId: 'keyY'),
      );
      expect(
        defaults.comboFor(ShortcutAction.openTrackInfo),
        const ShortcutKeyCombo(keyId: 'keyI'),
      );
      expect(
        defaults.comboFor(ShortcutAction.focusSearch),
        const ShortcutKeyCombo(keyId: 'keyF', ctrlOrMeta: true),
      );

      expect(
        defaults.matchKey(
          key: LogicalKeyboardKey.keyH,
          ctrlOrMeta: false,
          shift: false,
          alt: false,
        ),
        ShortcutAction.toggleStar,
      );
      expect(
        defaults.matchKey(
          key: LogicalKeyboardKey.keyY,
          ctrlOrMeta: false,
          shift: false,
          alt: false,
        ),
        ShortcutAction.toggleLyrics,
      );
      expect(
        defaults.matchKey(
          key: LogicalKeyboardKey.keyI,
          ctrlOrMeta: false,
          shift: false,
          alt: false,
        ),
        ShortcutAction.openTrackInfo,
      );
      expect(
        defaults.matchKey(
          key: LogicalKeyboardKey.keyF,
          ctrlOrMeta: true,
          shift: false,
          alt: false,
        ),
        ShortcutAction.focusSearch,
      );
    });

    test('remaps shortcuts, round-trips through JSON, and resets cleanly', () {
      final remapped = ShortcutBindings.defaults
          .withBinding(
            ShortcutAction.toggleStar,
            const ShortcutKeyCombo(keyId: 'keyB', shift: true),
          )
          .withBinding(
            ShortcutAction.toggleLyrics,
            const ShortcutKeyCombo(keyId: 'keyT', ctrlOrMeta: true),
          );

      expect(remapped.hasCustomizations, isTrue);
      expect(remapped.isCustomized(ShortcutAction.toggleStar), isTrue);
      expect(remapped.isCustomized(ShortcutAction.openTrackInfo), isFalse);
      expect(
        remapped.matchKey(
          key: LogicalKeyboardKey.keyB,
          ctrlOrMeta: false,
          shift: true,
          alt: false,
        ),
        ShortcutAction.toggleStar,
      );

      final encoded = remapped.encodeJson();
      final decoded = ShortcutBindings.decodeJson(encoded);
      expect(decoded, equals(remapped));
      expect(
        decoded.comboFor(ShortcutAction.toggleLyrics),
        const ShortcutKeyCombo(keyId: 'keyT', ctrlOrMeta: true),
      );

      // Resetting a single action leaves the other override intact.
      final partialReset = decoded.resetAction(ShortcutAction.toggleStar);
      expect(partialReset.isCustomized(ShortcutAction.toggleStar), isFalse);
      expect(partialReset.isCustomized(ShortcutAction.toggleLyrics), isTrue);

      // Resetting all returns clean defaults.
      final fullReset = partialReset.resetToDefaults();
      expect(fullReset.hasCustomizations, isFalse);
      expect(fullReset, equals(ShortcutBindings.defaults));

      // Corrupted JSON falls back cleanly to defaults.
      expect(ShortcutBindings.decodeJson('not-json'), ShortcutBindings.defaults);
    });
  });

  group('6. Standalone local audio file playback (playLocalFiles)', () {
    test('plays local audio files without an active server, applies ReplayGain first, and skips scrobble/sync', () async {
      final player = FakePlayerService();
      var scrobbleEnqueued = 0;

      final pb = PlaybackController(
        player: player,
        getServer: () => null,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.track,
        getGaplessEnabled: () => true,
        enqueuePendingScrobble: ({
          required String serverId,
          required String trackId,
          required int timestampMs,
          bool submission = true,
        }) async {
          scrobbleEnqueued++;
        },
      );
      addTearDown(() async {
        await pb.dispose();
        await player.dispose();
      });

      await pb.playLocalFiles([
        '/tmp/My Album/01 - Synth Sunrise.flac',
        'file:///tmp/My%20Album/02%20-%20Night%20Drive.opus',
      ]);

      expect(pb.state.hasTrack, isTrue);
      expect(pb.state.queue.items, hasLength(2));
      expect(
        pb.state.currentTrack!.id,
        'local:/tmp/My Album/01 - Synth Sunrise.flac',
      );
      expect(pb.state.currentTrack!.title, '01 - Synth Sunrise');
      expect(pb.state.currentTrack!.artist, 'Local File');
      expect(pb.state.currentTrack!.album, 'My Album');
      expect(pb.state.currentTrack!.suffix, 'flac');
      expect(pb.state.queue.items[1].track.title, '02 - Night Drive');
      expect(pb.state.queue.items[1].track.suffix, 'opus');

      // Opened directly from disk via file URI with ReplayGain applied before open.
      final openIdx = player.opsLog.indexWhere(
        (op) => op.startsWith('openPlaylist('),
      );
      final rgIdx = player.opsLog.indexWhere(
        (op) => op.startsWith('setReplayGain('),
      );
      expect(openIdx, greaterThanOrEqualTo(0));
      expect(rgIdx, greaterThanOrEqualTo(0));
      expect(rgIdx, lessThan(openIdx));
      expect(
        player.sources.first.localPath,
        '/tmp/My Album/01 - Synth Sunrise.flac',
      );
      expect(player.sources.first.uri, startsWith('file://'));

      // Never attempts server queue sync or offline scrobbling for local files.
      expect(await pb.syncQueueToServer(force: true), isFalse);
      expect(scrobbleEnqueued, 0);
    });
  });

  group('7. CastController Android SAF content:// local relay staging', () {
    test('stages content:// local downloads to temp file for HTTP relay and cleans up on dispose', () async {
      final tempDir = await Directory.systemTemp.createTemp('kikite_saf_cast_');
      final stagedFile = File(p.join(tempDir.path, 'staged_track.flac'));
      await stagedFile.writeAsBytes([1, 2, 3, 4]);
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final deletedPaths = <String>[];
      final bridge = _MinimalCastBridge();
      final controller = CastController(
        bridge: bridge,
        relayServer: LocalCastServer(),
        stageContentUri: (uri, {fileExtension}) async {
          expect(uri, 'content://com.android.externalstorage.documents/doc/1');
          expect(fileExtension, 'flac');
          return stagedFile.path;
        },
        deleteStagedTempFile: (path) async {
          deletedPaths.add(path);
          final f = File(path);
          if (await f.exists()) await f.delete();
        },
      );

      const safTrack = Track(
        id: 'tr-saf-1',
        title: 'SAF Track',
        artist: 'Artist',
        suffix: 'flac',
      );
      final entries = await controller.buildQueueEntries(
        sources: [
          PlaybackTrackSource(
            uid: 'u1',
            track: safTrack,
            uri: 'content://com.android.externalstorage.documents/doc/1',
            localPath: 'content://com.android.externalstorage.documents/doc/1',
            quality: resolveEffectiveQuality(
              AudioQualityPreset.max,
              safTrack,
              isDownloaded: true,
            ),
          ),
        ],
        server: null,
        localRelayBindHost: '127.0.0.1',
      );

      expect(entries, hasLength(1));
      expect(entries.first.streamUrl, startsWith('http://127.0.0.1:'));

      await controller.dispose();
      expect(deletedPaths, contains(stagedFile.path));
    });
  });
}
