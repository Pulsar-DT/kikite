import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/queue_engine.dart';
import 'package:kikite/core/desktop/desktop_coordinator.dart';
import 'package:kikite/core/desktop/desktop_media_controls.dart';
import 'package:kikite/core/desktop/discord_rpc_service.dart';
import 'package:kikite/core/desktop/kikite_ipc_server.dart';
import 'package:kikite/core/desktop/mpris_service.dart';

import '../helpers/fake_player_service.dart';

class _NoOpMediaControls implements DesktopMediaControls {
  @override
  Future<void> start() async {}

  @override
  Future<void> updateSnapshot(
    MprisPlayerSnapshot snapshot, {
    bool seeked = false,
  }) async {}

  @override
  Future<void> dispose() async {}
}

class _RecordingIpcController implements KikiteIpcController {
  final List<Map<String, dynamic>> commands = [];
  bool nextResult = true;

  @override
  bool apply(Map<String, dynamic> command) {
    commands.add(command);
    return nextResult;
  }
}

Future<({int status, String body, HttpHeaders headers, Uint8List bytes})>
_rawHttp(
  int port,
  String method,
  String path, {
  Map<String, String> headers = const {},
  String? body,
}) async {
  final client = HttpClient();
  try {
    final req = await client.open(method, '127.0.0.1', port, path);
    headers.forEach((k, v) => req.headers.set(k, v));
    if (body != null) {
      req.write(body);
    }
    final res = await req.close();
    final chunks = <int>[];
    await for (final c in res) {
      chunks.addAll(c);
    }
    final bytes = Uint8List.fromList(chunks);
    return (
      status: res.statusCode,
      body: utf8.decode(bytes, allowMalformed: true),
      headers: res.headers,
      bytes: bytes,
    );
  } finally {
    client.close(force: true);
  }
}

void main() {
  group('KikiteIpcServer unit tests', () {
    test('serves /health, /state, /cover, /lyrics, discovery ipc.json, and cleans up on dispose', () async {
      final tmpDir = await Directory.systemTemp.createTemp('kikite_ipc_test_');
      addTearDown(() async {
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      });

      final discoveryFile = File('${tmpDir.path}/ipc.json');
      final unixSockFile = File('${tmpDir.path}/ipc.sock');
      final controller = _RecordingIpcController();
      final pngBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3, 4]);

      final server = KikiteIpcServer(
        stateProvider: () => {
          'playing': true,
          'positionMs': 12345,
          'track': {'id': 'tr-42', 'title': 'Starlight'},
        },
        controller: controller,
        lyricsResolver: (trackId) async => [
          {
            'lang': 'en',
            'synced': true,
            'line': [
              {'start': 1000, 'value': 'Lyrics for $trackId'},
            ],
          },
        ],
        coverResolver: (trackId) async => trackId == 'missing'
            ? null
            : KikiteIpcCover(bytes: pngBytes, contentType: 'image/png'),
        preferredPort: 0,
        discoveryFile: discoveryFile,
        unixSocketFile: unixSockFile,
      );

      final port = await server.start();
      expect(port, isNotNull);
      expect(port, greaterThan(0));
      expect(server.boundPort, port);

      // Verify discovery file written with expected metadata.
      expect(await discoveryFile.exists(), isTrue);
      final discoveryJson =
          jsonDecode(await discoveryFile.readAsString()) as Map<String, dynamic>;
      expect(discoveryJson['protocolVersion'], KikiteIpcServer.protocolVersion);
      expect(discoveryJson['port'], port);
      expect(discoveryJson['url'], 'http://127.0.0.1:$port');
      expect(discoveryJson['pid'], pid);
      if (Platform.isLinux || Platform.isMacOS) {
        expect(discoveryJson['socketPath'], unixSockFile.path);
        expect(await unixSockFile.exists(), isTrue);
      }

      // GET /health
      final health = await _rawHttp(port!, 'GET', '/health');
      expect(health.status, HttpStatus.ok);
      expect(jsonDecode(health.body)['ok'], isTrue);
      expect(
        jsonDecode(health.body)['protocolVersion'],
        KikiteIpcServer.protocolVersion,
      );

      // GET /state includes normalized protocolVersion.
      final stateRes = await _rawHttp(port, 'GET', '/state');
      expect(stateRes.status, HttpStatus.ok);
      final stateJson = jsonDecode(stateRes.body) as Map<String, dynamic>;
      expect(stateJson['protocolVersion'], KikiteIpcServer.protocolVersion);
      expect(stateJson['playing'], isTrue);
      expect(stateJson['positionMs'], 12345);

      // GET /lyrics without trackId defaults to current track id ('tr-42').
      final lyricsDefault = await _rawHttp(port, 'GET', '/lyrics');
      expect(lyricsDefault.status, HttpStatus.ok);
      final lyricsList = jsonDecode(lyricsDefault.body) as List<dynamic>;
      expect(lyricsList.single['line'][0]['value'], 'Lyrics for tr-42');

      // GET /lyrics?trackId=tr-99 uses explicit query param.
      final lyricsExplicit = await _rawHttp(port, 'GET', '/lyrics?trackId=tr-99');
      expect(lyricsExplicit.status, HttpStatus.ok);
      expect(
        (jsonDecode(lyricsExplicit.body) as List<dynamic>).single['line'][0]['value'],
        'Lyrics for tr-99',
      );

      // GET /cover returns raw PNG bytes and Content-Type.
      final coverOk = await _rawHttp(port, 'GET', '/cover');
      expect(coverOk.status, HttpStatus.ok);
      expect(coverOk.headers.contentType?.mimeType, 'image/png');
      expect(coverOk.bytes, pngBytes);

      final coverMissing = await _rawHttp(port, 'GET', '/cover?trackId=missing');
      expect(coverMissing.status, HttpStatus.notFound);

      // Verify Unix domain socket serves the exact same HTTP/JSON protocol on Unix.
      if (Platform.isLinux || Platform.isMacOS) {
        final sock = await Socket.connect(
          InternetAddress(unixSockFile.path, type: InternetAddressType.unix),
          0,
        );
        sock.write('GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n');
        await sock.flush();
        final rawResp = await utf8.decoder.bind(sock).join();
        expect(rawResp, contains('200 OK'));
        expect(rawResp, contains('"protocolVersion":1'));
        await sock.close();
      }

      // Dispose cleans up discovery file and socket.
      await server.dispose();
      expect(await discoveryFile.exists(), isFalse);
      if (Platform.isLinux || Platform.isMacOS) {
        expect(await unixSockFile.exists(), isFalse);
      }
    });

    test('enforces Origin CSRF guard, Host DNS-rebinding guard, Content-Type, JSON syntax, and body limit', () async {
      final controller = _RecordingIpcController();
      final server = KikiteIpcServer(
        stateProvider: () => {'playing': false},
        controller: controller,
        preferredPort: 0,
        enableUnixSocket: false,
        writeDiscoveryFile: false,
      );
      addTearDown(server.dispose);
      final port = (await server.start())!;

      // Origin header rejected (blocks browser CSRF).
      final withOrigin = await _rawHttp(
        port,
        'POST',
        '/control',
        headers: {
          'Origin': 'https://evil.example',
          'Content-Type': 'application/json',
        },
        body: '{"action":"togglePlayPause"}',
      );
      expect(withOrigin.status, HttpStatus.forbidden);
      expect(controller.commands, isEmpty);

      // Non-loopback Host header rejected (blocks DNS rebinding).
      final sock = await Socket.connect(InternetAddress.loopbackIPv4, port);
      sock.write('GET /state HTTP/1.1\r\nHost: evil.example:47823\r\nConnection: close\r\n\r\n');
      await sock.flush();
      final rebindResp = await utf8.decoder.bind(sock).join();
      expect(rebindResp, contains('403 Forbidden'));
      await sock.close();

      // Missing Content-Type: application/json rejected with 415.
      final wrongType = await _rawHttp(
        port,
        'POST',
        '/control',
        headers: {'Content-Type': 'text/plain'},
        body: '{"action":"next"}',
      );
      expect(wrongType.status, HttpStatus.unsupportedMediaType);

      // Malformed JSON returns 400 (not 500).
      final badJson = await _rawHttp(
        port,
        'POST',
        '/control',
        headers: {'Content-Type': 'application/json'},
        body: '{not-json',
      );
      expect(badJson.status, HttpStatus.badRequest);

      // Oversized body returns 413.
      final huge = await _rawHttp(
        port,
        'POST',
        '/control',
        headers: {'Content-Type': 'application/json'},
        body: '{"action":"${'a' * (KikiteIpcServer.maxControlBodyBytes + 64)}"}',
      );
      expect(huge.status, HttpStatus.requestEntityTooLarge);

      // Valid POST /control succeeds.
      final ok = await _rawHttp(
        port,
        'POST',
        '/control',
        headers: {'Content-Type': 'application/json; charset=utf-8'},
        body: '{"action":"next"}',
      );
      expect(ok.status, HttpStatus.ok);
      expect(controller.commands, hasLength(1));
      expect(controller.commands.single['action'], 'next');
    });

    test('falls back to ephemeral port when preferred port is already occupied', () async {
      final blocker = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => blocker.close(force: true));

      final server = KikiteIpcServer(
        stateProvider: () => {'playing': false},
        controller: _RecordingIpcController(),
        preferredPort: blocker.port,
        fallbackToEphemeralPort: true,
        enableUnixSocket: false,
        writeDiscoveryFile: false,
      );
      addTearDown(server.dispose);

      final port = await server.start();
      expect(port, isNotNull);
      expect(port, isNot(blocker.port));
    });

    test('GET /events streams initial state and live broadcastState updates via SSE', () async {
      var playing = false;
      final server = KikiteIpcServer(
        stateProvider: () => {'playing': playing, 'positionMs': 0},
        controller: _RecordingIpcController(),
        preferredPort: 0,
        enableUnixSocket: false,
        writeDiscoveryFile: false,
      );
      addTearDown(server.dispose);
      final port = (await server.start())!;

      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      final req = await client.get('127.0.0.1', port, '/events');
      final res = await req.close();
      expect(res.statusCode, HttpStatus.ok);
      expect(res.headers.contentType?.mimeType, 'text/event-stream');

      final received = <Map<String, dynamic>>[];
      final firstReady = Completer<void>();
      final secondReady = Completer<void>();
      final sub = res
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) {
            if (line.startsWith('data: ')) {
              final map =
                  jsonDecode(line.substring(6)) as Map<String, dynamic>;
              received.add(map);
              if (received.length == 1 && !firstReady.isCompleted) {
                firstReady.complete();
              } else if (received.length == 2 && !secondReady.isCompleted) {
                secondReady.complete();
              }
            }
          });
      addTearDown(sub.cancel);

      await firstReady.future.timeout(const Duration(seconds: 2));
      expect(received[0]['playing'], isFalse);
      expect(server.sseClientCount, 1);

      playing = true;
      server.broadcastState();
      await secondReady.future.timeout(const Duration(seconds: 2));
      expect(received[1]['playing'], isTrue);
    });
  });

  group('DesktopIntegrationCoordinator IPC end-to-end', () {
    test('wires state, cover, lyrics, and playback/window control actions across desktop platforms', () async {
      final tmpDir = await Directory.systemTemp.createTemp('kikite_coord_ipc_');
      addTearDown(() async {
        if (await tmpDir.exists()) {
          await tmpDir.delete(recursive: true);
        }
      });
      final coverFile = File('${tmpDir.path}/cover.jpg');
      final jpegBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
      await coverFile.writeAsBytes(jpegBytes);

      const testServer = ServerConfig(
        id: 'srv-ipc',
        name: 'Test Server',
        baseUrl: 'http://localhost:4500',
        authMode: AuthMode.apiKey,
        credential: 'test-key',
      );
      final fakePlayer = FakePlayerService();
      final pb = PlaybackController(
        player: fakePlayer,
        getServer: () => testServer,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => false,
      );
      addTearDown(pb.dispose);

      double? savedVol;
      var starredToggled = 0;
      var raised = 0;
      var windowToggled = 0;

      final coordinator = DesktopIntegrationCoordinator(
        controller: pb,
        getActiveServer: () => null,
        getLocalCoverPath: (_) => coverFile.path,
        getTrackLyrics: (trackId) async => [
          StructuredLyrics(
            lang: 'en',
            synced: true,
            lines: [LyricLine(start: 1500, value: 'Synced line ($trackId)')],
          ),
        ],
        onVolumeSaved: (v) async => savedVol = v,
        onToggleFavoriteRequested: () async => starredToggled++,
        onRaiseRequested: () async => raised++,
        onToggleWindowRequested: () async => windowToggled++,
        mediaControls: _NoOpMediaControls(),
        enableIpcServer: true,
      );
      addTearDown(coordinator.dispose);

      await coordinator.start();
      final boundPort = coordinator.ipcBoundPort;
      expect(boundPort, isNotNull);

      const t1 = Track(
        id: 't1',
        title: 'Midnight Runner',
        artists: [ArtistRef(id: 'a1', name: 'Synth')],
        album: 'Drive',
        albumId: 'al-1',
        duration: 180,
        coverArt: 'al-1',
        starred: '2026-01-01T00:00:00Z',
      );
      const t2 = Track(
        id: 't2',
        title: 'Dawn',
        artists: [ArtistRef(id: 'a1', name: 'Synth')],
        album: 'Drive',
        duration: 200,
      );
      await pb.playTracks(const [t1, t2]);
      await coordinator.updateSession(
        const DiscordSessionInfo(sessionId: 'sess-9', listenerCount: 3),
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // GET /state
      final stateRes = await _rawHttp(boundPort!, 'GET', '/state');
      expect(stateRes.status, HttpStatus.ok);
      final state = jsonDecode(stateRes.body) as Map<String, dynamic>;
      expect(state['protocolVersion'], 1);
      expect(state['playing'], isTrue);
      expect(state['starred'], isTrue);
      expect(state['positionUpdatedAtMs'], isA<int>());
      expect(state['track']['id'], 't1');
      expect(state['track']['title'], 'Midnight Runner');
      expect(state['track']['artists'], ['Synth']);
      expect(state['track']['coverPath'], coverFile.path);
      expect(state['track']['hasCover'], isTrue);
      expect(state['session']['listeners'], 3);

      // GET /cover
      final coverRes = await _rawHttp(boundPort, 'GET', '/cover');
      expect(coverRes.status, HttpStatus.ok);
      expect(coverRes.headers.contentType?.mimeType, 'image/jpeg');
      expect(coverRes.bytes, jpegBytes);

      // GET /lyrics
      final lyricsRes = await _rawHttp(boundPort, 'GET', '/lyrics');
      expect(lyricsRes.status, HttpStatus.ok);
      final lyrics = jsonDecode(lyricsRes.body) as List<dynamic>;
      expect(lyrics.single['line'][0]['value'], 'Synced line (t1)');

      // POST /control commands
      Future<int> sendCtrl(Map<String, dynamic> cmd) async => (await _rawHttp(
        boundPort,
        'POST',
        '/control',
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(cmd),
      )).status;

      expect(await sendCtrl({'action': 'pause'}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pb.state.playing, isFalse);

      expect(await sendCtrl({'action': 'play'}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pb.state.playing, isTrue);

      expect(await sendCtrl({'action': 'seek', 'value': 15000}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(fakePlayer.position, const Duration(seconds: 15));

      expect(
        await sendCtrl({'action': 'seekRelative', 'value': -5000}),
        HttpStatus.ok,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(fakePlayer.position, const Duration(seconds: 10));

      expect(await sendCtrl({'action': 'volume', 'value': 0.45}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pb.state.volume, closeTo(0.45, 0.01));
      expect(savedVol, closeTo(0.45, 0.01));

      expect(await sendCtrl({'action': 'repeat', 'value': 'one'}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pb.state.queue.repeatMode, RepeatMode.one);

      expect(await sendCtrl({'action': 'shuffle', 'value': true}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pb.state.queue.shuffled, isTrue);

      expect(await sendCtrl({'action': 'speed', 'value': 1.5}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pb.state.playbackSpeed, closeTo(1.5, 0.01));

      expect(await sendCtrl({'action': 'toggleStar'}), HttpStatus.ok);
      expect(await sendCtrl({'action': 'raiseWindow'}), HttpStatus.ok);
      expect(await sendCtrl({'action': 'toggleWindow'}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(starredToggled, 1);
      expect(raised, 1);
      expect(windowToggled, 1);

      expect(await sendCtrl({'action': 'stop'}), HttpStatus.ok);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(pb.state.playing, isFalse);
      expect(fakePlayer.position, Duration.zero);

      expect(await sendCtrl({'action': 'unknownAction'}), HttpStatus.badRequest);
    });
  });
}
