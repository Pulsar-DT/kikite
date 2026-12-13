import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/cast/cast_bridge.dart';
import 'package:kikite/core/cast/cast_controller.dart';
import 'package:kikite/core/cast/local_cast_server.dart';
import 'package:kikite/core/cast/local_cast_server_io.dart';
import 'package:path/path.dart' as p;

import '../helpers/fake_player_service.dart';

class _FakeCastBridge implements CastBridge {
  final StreamController<List<CastDeviceInfo>> devicesCtrl =
      StreamController<List<CastDeviceInfo>>.broadcast();
  final StreamController<CastSessionSnapshot> sessionCtrl =
      StreamController<CastSessionSnapshot>.broadcast();
  final StreamController<CastMediaStatusSnapshot?> mediaCtrl =
      StreamController<CastMediaStatusSnapshot?>.broadcast();
  final StreamController<Duration> positionCtrl =
      StreamController<Duration>.broadcast();

  final List<String> ops = [];
  List<CastQueueEntry> loadedQueue = const [];
  int loadedStartIndex = 0;
  Duration loadedStartPosition = Duration.zero;
  RepeatMode loadedRepeatMode = RepeatMode.off;
  double volume = 1.0;
  CastDeviceInfo? activeDevice;
  Duration? asyncConnectDelay;
  bool failAfterConnecting = false;

  @override
  bool get isSupported => true;

  @override
  Stream<List<CastDeviceInfo>> get devicesStream => devicesCtrl.stream;

  @override
  Stream<CastSessionSnapshot> get sessionStream => sessionCtrl.stream;

  @override
  Stream<CastMediaStatusSnapshot?> get mediaStatusStream => mediaCtrl.stream;

  @override
  Stream<Duration> get positionStream => positionCtrl.stream;

  @override
  Future<void> initialize() async {
    ops.add('init');
  }

  @override
  Future<void> startDiscovery({bool activeScan = false}) async {
    ops.add('startDiscovery');
  }

  @override
  Future<void> stopDiscovery() async {
    ops.add('stopDiscovery');
  }

  @override
  Future<bool> connect(CastDeviceInfo device) async {
    ops.add('connect:${device.id}');
    activeDevice = device;
    if (asyncConnectDelay != null) {
      sessionCtrl.add(
        CastSessionSnapshot(
          phase: CastConnectionPhase.connecting,
          device: device,
          volume: volume,
        ),
      );
      unawaited(
        Future<void>.delayed(asyncConnectDelay!, () {
          if (sessionCtrl.isClosed) return;
          if (failAfterConnecting) {
            ops.add('session:disconnected');
            sessionCtrl.add(
              const CastSessionSnapshot(
                phase: CastConnectionPhase.disconnected,
              ),
            );
          } else {
            ops.add('session:connected');
            sessionCtrl.add(
              CastSessionSnapshot(
                phase: CastConnectionPhase.connected,
                device: device,
                volume: volume,
              ),
            );
          }
        }),
      );
      return true;
    }
    sessionCtrl.add(
      CastSessionSnapshot(
        phase: CastConnectionPhase.connected,
        device: device,
        volume: volume,
      ),
    );
    return true;
  }

  @override
  Future<void> disconnect({bool stopCasting = true}) async {
    ops.add('disconnect:$stopCasting');
    activeDevice = null;
    sessionCtrl.add(
      const CastSessionSnapshot(phase: CastConnectionPhase.disconnected),
    );
  }

  @override
  Future<void> loadQueue(
    List<CastQueueEntry> items, {
    required int startIndex,
    Duration startPosition = Duration.zero,
    RepeatMode repeatMode = RepeatMode.off,
  }) async {
    ops.add('loadQueue:${items.length}:$startIndex:${startPosition.inSeconds}');
    loadedQueue = items;
    loadedStartIndex = startIndex;
    loadedStartPosition = startPosition;
    loadedRepeatMode = repeatMode;
    final startAutoPlay =
        items.isEmpty ? false : items[startIndex.clamp(0, items.length - 1)].autoPlay;
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: startAutoPlay
            ? CastMediaPlayerPhase.playing
            : CastMediaPlayerPhase.paused,
        activeTrackIndex: startIndex,
        volume: volume,
      ),
    );
  }

  @override
  Future<void> play() async {
    ops.add('play');
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: CastMediaPlayerPhase.playing,
        activeTrackIndex: loadedStartIndex,
        volume: volume,
      ),
    );
  }

  @override
  Future<void> pause() async {
    ops.add('pause');
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: CastMediaPlayerPhase.paused,
        activeTrackIndex: loadedStartIndex,
        volume: volume,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    ops.add('seek:${position.inSeconds}');
    positionCtrl.add(position);
  }

  @override
  Future<void> next() async {
    ops.add('next');
    loadedStartIndex = (loadedStartIndex + 1).clamp(0, loadedQueue.length - 1);
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: CastMediaPlayerPhase.playing,
        activeTrackIndex: loadedStartIndex,
        volume: volume,
      ),
    );
  }

  @override
  Future<void> previous() async {
    ops.add('previous');
    loadedStartIndex = (loadedStartIndex - 1).clamp(0, loadedQueue.length - 1);
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: CastMediaPlayerPhase.playing,
        activeTrackIndex: loadedStartIndex,
        volume: volume,
      ),
    );
  }

  @override
  Future<void> jumpToItemAt(int index) async {
    ops.add('jump:$index');
    loadedStartIndex = index;
  }

  @override
  Future<void> setVolume(double volume01) async {
    volume = volume01;
    ops.add('volume:${volume01.toStringAsFixed(2)}');
  }

  @override
  Future<void> dispose() async {
    await devicesCtrl.close();
    await sessionCtrl.close();
    await mediaCtrl.close();
    await positionCtrl.close();
  }
}

void main() {
  group('LocalCastServer', () {
    test('serves registered files with MIME type and HTTP Range 206', () async {
      final dir = await Directory.systemTemp.createTemp('kikite_cast_srv_');
      addTearDown(() => dir.delete(recursive: true));

      final audioFile = File(p.join(dir.path, 'song.flac'));
      final bytes = List<int>.generate(128, (i) => i);
      await audioFile.writeAsBytes(bytes, flush: true);

      final server = LocalCastServer();
      addTearDown(server.stop);
      await server.start(bindHost: '127.0.0.1');

      final uri = server.registerFile(
        audioFile.path,
        contentType: mimeTypeForAudioFormat('flac'),
      )!;

      final client = http.Client();
      addTearDown(client.close);

      final full = await client.get(uri);
      expect(full.statusCode, 200);
      expect(full.headers['content-type'], 'audio/flac');
      expect(full.headers['accept-ranges'], 'bytes');
      expect(full.headers['access-control-allow-origin'], '*');
      expect(
        full.headers['access-control-expose-headers'],
        contains('Content-Range'),
      );
      expect(full.bodyBytes, bytes);

      final partial = await client.get(
        uri,
        headers: {'Range': 'bytes=10-29'},
      );
      expect(partial.statusCode, 206);
      expect(partial.headers['content-range'], 'bytes 10-29/128');
      expect(
        partial.headers['access-control-expose-headers'],
        contains('Accept-Ranges'),
      );
      expect(partial.bodyBytes, bytes.sublist(10, 30));

      final optionsReq = http.Request('OPTIONS', uri);
      final optionsRes = await client.send(optionsReq);
      expect(optionsRes.statusCode, 204);
      expect(optionsRes.headers['access-control-allow-origin'], '*');
      expect(
        optionsRes.headers['access-control-allow-methods'],
        'GET, HEAD, OPTIONS',
      );
      expect(
        optionsRes.headers['access-control-allow-headers'],
        'Range, Content-Type',
      );
      expect(
        optionsRes.headers['access-control-expose-headers'],
        'Accept-Ranges, Content-Range, Content-Length',
      );

      final unknown = await client.get(uri.replace(path: '/media/missing'));
      expect(unknown.statusCode, 404);
    });

    test('selectBestLanIpv4 filters VPN/container interfaces and prefers Wi-Fi/Ethernet', () {
      expect(
        IoLocalCastServer.selectBestLanIpv4([
          (name: 'lo', ipv4s: ['127.0.0.1']),
          (name: 'tailscale0', ipv4s: ['100.64.0.1', '10.99.0.1']),
          (name: 'docker0', ipv4s: ['172.17.0.1']),
          (name: 'tun0', ipv4s: ['10.8.0.2']),
          (name: 'wlan0', ipv4s: ['192.168.1.42']),
        ]),
        '192.168.1.42',
      );
      expect(
        IoLocalCastServer.selectBestLanIpv4([
          (name: 'lo0', ipv4s: ['127.0.0.1']),
          (name: 'utun3', ipv4s: ['10.0.0.5']),
          (name: 'rmnet_data0', ipv4s: ['10.20.30.40']),
        ]),
        isNull,
      );
    });
  });

  group('CastController reliability & codec safety', () {
    test('connectAndLoad awaits async connected phase before loadQueue', () async {
      final bridge = _FakeCastBridge()
        ..asyncConnectDelay = const Duration(milliseconds: 30);
      final castCtrl = CastController(
        bridge: bridge,
        connectTimeout: const Duration(seconds: 2),
      );
      addTearDown(castCtrl.dispose);

      const speaker = CastDeviceInfo(id: 'dev-async', name: 'Office Speaker');
      const entry = CastQueueEntry(
        trackUid: 'uid-1',
        title: 'Track 1',
        artist: 'Artist',
        album: 'Album',
        streamUrl: 'http://10.0.0.5:4500/rest/stream.view?id=t1',
        contentType: 'audio/flac',
      );

      final ok = await castCtrl.connectAndLoad(
        speaker,
        entries: const [entry],
        startIndex: 0,
      );
      expect(ok, isTrue);
      final connectedIdx = bridge.ops.indexOf('session:connected');
      final loadIdx = bridge.ops.indexWhere((op) => op.startsWith('loadQueue:'));
      expect(connectedIdx, greaterThanOrEqualTo(0));
      expect(loadIdx, greaterThan(connectedIdx));
    });

    test('connectAndLoad aborts without loadQueue when session disconnects', () async {
      final bridge = _FakeCastBridge()
        ..asyncConnectDelay = const Duration(milliseconds: 20)
        ..failAfterConnecting = true;
      final castCtrl = CastController(
        bridge: bridge,
        connectTimeout: const Duration(seconds: 2),
      );
      addTearDown(castCtrl.dispose);

      const speaker = CastDeviceInfo(id: 'dev-fail', name: 'Flaky Speaker');
      const entry = CastQueueEntry(
        trackUid: 'uid-1',
        title: 'Track 1',
        artist: 'Artist',
        album: 'Album',
        streamUrl: 'http://10.0.0.5:4500/rest/stream.view?id=t1',
        contentType: 'audio/flac',
      );

      final ok = await castCtrl.connectAndLoad(
        speaker,
        entries: const [entry],
        startIndex: 0,
      );
      expect(ok, isFalse);
      expect(bridge.ops.where((op) => op.startsWith('loadQueue:')), isEmpty);
      expect(castCtrl.state.isConnected, isFalse);
    });

    test('buildQueueEntries transcodes unsupported Cast codecs (ALAC/DSD/WMA)', () async {
      final bridge = _FakeCastBridge();
      final castCtrl = CastController(bridge: bridge);
      addTearDown(castCtrl.dispose);

      const srv = ServerConfig(
        id: 's1',
        name: 'Onzoku',
        baseUrl: 'http://10.0.0.5:4500',
        authMode: AuthMode.apiKey,
        credential: 'k1',
        isActive: true,
      );
      const alacTrack = Track(
        id: 't-alac',
        title: 'ALAC Song',
        artist: 'Artist',
        album: 'Album',
        duration: 180,
        suffix: 'alac',
      );
      const dsfTrack = Track(
        id: 't-dsf',
        title: 'DSD Song',
        artist: 'Artist',
        album: 'Album',
        duration: 210,
        suffix: 'dsf',
      );
      const wmaTrack = Track(
        id: 't-wma',
        title: 'WMA Song',
        artist: 'Artist',
        album: 'Album',
        duration: 190,
        suffix: 'wma',
      );

      final entries = await castCtrl.buildQueueEntries(
        server: srv,
        sources: const [
          PlaybackTrackSource(
            uid: 'u1',
            track: alacTrack,
            uri: 'http://10.0.0.5:4500/rest/stream.view?id=t-alac&format=raw&apiKey=k1',
            quality: ResolvedQuality(
              source: PlaybackSource.stream,
              effectiveFormat: 'alac',
              effectiveBitrate: 900,
              requestFormat: 'raw',
              requestMaxBitRate: null,
            ),
          ),
          PlaybackTrackSource(
            uid: 'u2',
            track: dsfTrack,
            uri: 'http://10.0.0.5:4500/rest/stream.view?id=t-dsf&apiKey=k1',
            quality: ResolvedQuality(
              source: PlaybackSource.stream,
              effectiveFormat: 'dsf',
              effectiveBitrate: 2822,
              requestFormat: null,
              requestMaxBitRate: null,
            ),
          ),
          PlaybackTrackSource(
            uid: 'u3',
            track: wmaTrack,
            uri: 'http://10.0.0.5:4500/rest/stream.view?id=t-wma&apiKey=k1',
            quality: ResolvedQuality(
              source: PlaybackSource.stream,
              effectiveFormat: 'wma',
              effectiveBitrate: 192,
              requestFormat: null,
              requestMaxBitRate: null,
            ),
          ),
        ],
      );

      expect(entries, hasLength(3));
      expect(Uri.parse(entries[0].streamUrl).queryParameters['format'], 'flac');
      expect(entries[0].contentType, 'audio/flac');
      expect(Uri.parse(entries[1].streamUrl).queryParameters['format'], 'flac');
      expect(entries[1].contentType, 'audio/flac');
      expect(Uri.parse(entries[2].streamUrl).queryParameters['format'], 'mp3');
      expect(entries[2].contentType, 'audio/mpeg');
    });

    test('setVolume optimistically updates remoteVolume in state', () async {
      final bridge = _FakeCastBridge();
      final castCtrl = CastController(bridge: bridge);
      addTearDown(castCtrl.dispose);

      await castCtrl.setVolume(0.42);
      expect(castCtrl.state.remoteVolume, closeTo(0.42, 0.001));
      expect(bridge.ops, contains('volume:0.42'));
    });
  });

  group('CastController + PlaybackController handoff', () {
    test('local -> Cast -> controls -> disconnect returns to local position', () async {
      final dir = await Directory.systemTemp.createTemp('kikite_cast_handoff_');
      addTearDown(() => dir.delete(recursive: true));
      final localAudio = File(p.join(dir.path, 't1.flac'));
      await localAudio.writeAsBytes([1, 2, 3, 4], flush: true);

      final bridge = _FakeCastBridge();
      final castCtrl = CastController(bridge: bridge);
      final player = FakePlayerService();

      const srv = ServerConfig(
        id: 's1',
        name: 'Onzoku',
        baseUrl: 'http://10.0.0.5:4500',
        authMode: AuthMode.apiKey,
        credential: 'k1',
        isActive: true,
      );
      const t1 = Track(
        id: 't1',
        title: 'Downloaded Song',
        artist: 'Artist A',
        album: 'Album A',
        duration: 240,
        suffix: 'flac',
      );
      const t2 = Track(
        id: 't2',
        title: 'Streamed Song',
        artist: 'Artist B',
        album: 'Album B',
        duration: 200,
        suffix: 'mp3',
      );

      final playback = PlaybackController(
        player: player,
        getServer: () => srv,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        getLocalAudioPath: (id) => id == 't1' ? localAudio.path : null,
        castController: castCtrl,
      );
      addTearDown(() async {
        await playback.dispose();
        await castCtrl.dispose();
      });

      await playback.playTracks([t1, t2]);
      await playback.seek(const Duration(seconds: 45));

      const speaker = CastDeviceInfo(
        id: 'dev-1',
        name: 'Living Room Speaker',
        modelName: 'Nest Audio',
      );
      final connected = await playback.connectCastDevice(
        speaker,
        localRelayBindHost: '127.0.0.1',
      );
      expect(connected, isTrue);
      expect(player.playing, isFalse);
      expect(bridge.loadedQueue, hasLength(2));
      expect(bridge.loadedQueue[0].streamUrl, startsWith('http://127.0.0.1:'));
      expect(bridge.loadedQueue[1].streamUrl, contains('10.0.0.5:4500'));
      expect(bridge.loadedStartPosition, const Duration(seconds: 45));

      await playback.next();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bridge.positionCtrl.add(const Duration(seconds: 77));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(playback.state.queue.currentIndex, 1);
      expect(playback.state.position, const Duration(seconds: 77));

      await playback.disconnectCast();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(castCtrl.state.isConnected, isFalse);
      expect(player.currentIndex, 1);
      expect(player.position, const Duration(seconds: 77));
      expect(player.playing, isTrue);
    });

    test('Cast -> Local handoff reloads queue when mutated while casting and preserves paused state', () async {
      final bridge = _FakeCastBridge();
      final castCtrl = CastController(bridge: bridge);
      final player = FakePlayerService();

      const srv = ServerConfig(
        id: 's1',
        name: 'Onzoku',
        baseUrl: 'http://10.0.0.5:4500',
        authMode: AuthMode.apiKey,
        credential: 'k1',
        isActive: true,
      );
      const t1 = Track(
        id: 't1',
        title: 'Song 1',
        artist: 'Artist',
        album: 'Album',
        duration: 200,
        suffix: 'flac',
      );
      const t2 = Track(
        id: 't2',
        title: 'Song 2',
        artist: 'Artist',
        album: 'Album',
        duration: 210,
        suffix: 'flac',
      );
      const t3 = Track(
        id: 't3',
        title: 'Song 3',
        artist: 'Artist',
        album: 'Album',
        duration: 220,
        suffix: 'flac',
      );

      final playback = PlaybackController(
        player: player,
        getServer: () => srv,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        castController: castCtrl,
      );
      addTearDown(() async {
        await playback.dispose();
        await castCtrl.dispose();
      });

      await playback.playTracks([t1]);
      await playback.pause();
      expect(playback.state.playing, isFalse);

      const speaker = CastDeviceInfo(id: 'dev-2', name: 'Studio Speaker');
      final connected = await playback.connectCastDevice(speaker);
      expect(connected, isTrue);
      expect(bridge.loadedQueue.first.autoPlay, isFalse);
      expect(playback.state.playing, isFalse);

      // Mutate queue while casting (add, reorder, cycleRepeatMode, remove)
      await playback.addToQueue([t2, t3]);
      expect(bridge.loadedQueue.map((e) => e.title).toList(), [
        'Song 1',
        'Song 2',
        'Song 3',
      ]);
      await playback.reorderQueue(2, 1);
      expect(bridge.loadedQueue.map((e) => e.title).toList(), [
        'Song 1',
        'Song 3',
        'Song 2',
      ]);
      await playback.cycleRepeatMode();
      expect(bridge.loadedRepeatMode, RepeatMode.all);

      // Simulate Cast advancing to index 1 ("Song 3") while playing
      await playback.togglePlayPause();
      await playback.next();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bridge.positionCtrl.add(const Duration(seconds: 33));
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // Disconnect Cast -> local player must reload the mutated 3-track queue!
      await playback.disconnectCast();
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(player.sources.map((s) => s.track.id).toList(), ['t1', 't3', 't2']);
      expect(player.currentIndex, 1);
      expect(player.position, const Duration(seconds: 33));
      expect(player.repeatMode, RepeatMode.all);
      expect(player.playing, isTrue);
    });
  });
}
