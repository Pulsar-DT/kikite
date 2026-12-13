import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/cast/cast_bridge.dart';
import 'package:kikite/core/cast/cast_controller.dart';
import 'package:kikite/core/cast/local_cast_server.dart';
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
  double volume = 1.0;
  CastDeviceInfo? activeDevice;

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
    mediaCtrl.add(
      CastMediaStatusSnapshot(
        playerState: CastMediaPlayerPhase.playing,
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
      expect(full.bodyBytes, bytes);

      final partial = await client.get(
        uri,
        headers: {'Range': 'bytes=10-29'},
      );
      expect(partial.statusCode, 206);
      expect(partial.headers['content-range'], 'bytes 10-29/128');
      expect(partial.bodyBytes, bytes.sublist(10, 30));

      final unknown = await client.get(uri.replace(path: '/media/missing'));
      expect(unknown.statusCode, 404);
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
  });
}
