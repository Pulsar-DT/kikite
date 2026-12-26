import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

import '../helpers/fake_player_service.dart';

ServerConfig _onzokuServer() => const ServerConfig(
      id: 'srv-r3',
      name: 'Onzoku',
      baseUrl: 'https://music.example.com',
      authMode: AuthMode.apiKey,
      username: 'alice',
      credential: 'api-key-123',
      isActive: true,
      serverType: 'onzoku',
      extensions: [
        OpenSubsonicExtension(name: 'sharedSessions', versions: [1]),
        OpenSubsonicExtension(name: 'transcodeOffset', versions: [1]),
        OpenSubsonicExtension(
          name: 'onzoku',
          versions: [1],
          capabilities: ['sharedSessions'],
        ),
      ],
    );

Track _track(
  String id, {
  int duration = 240,
  String suffix = 'flac',
  int bitRate = 1411,
}) => Track(
      id: id,
      title: 'Track $id',
      artist: 'Artist',
      album: 'Album',
      albumId: 'alb-1',
      duration: duration,
      suffix: suffix,
      bitRate: bitRate,
    );

Map<String, dynamic> _foreignSessionJson({
  required String id,
  required int revision,
  required List<String> queue,
  int currentIndex = 0,
  bool playing = true,
  int positionMs = 60000,
  int positionUpdatedAtMs = 1000000,
}) => {
  'id': id,
  'name': 'Foreign Session',
  'ownerUsername': 'bob',
  'joinCode': 'R3FORN',
  'allowOthers': true,
  'guestAccess': 'full_queue',
  'revision': revision,
  'queue': queue,
  'currentIndex': currentIndex,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': positionUpdatedAtMs,
  'repeatMode': 'off',
  'shuffle': false,
  'startAtMs': 0,
  'devices': [
    {
      'deviceId': 'dev-local',
      'username': 'alice',
      'name': 'Local Device',
      'platform': 'linux',
      'audioOutputs': [
        {'id': 'auto', 'name': 'System Default', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': true,
      'volume': 1.0,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
  ],
};

/// Mimics real player backends (media_kit / just_audio) where `replaceSourceAt`
/// is a silent no-op when `index == currentIndex`.
class _StrictActiveReplacePlayer extends FakePlayerService {
  bool failNextReplace = false;

  @override
  Future<void> replaceSourceAt(int index, PlaybackTrackSource source) async {
    if (failNextReplace) {
      failNextReplace = false;
      opsLog.add('replace-throw($index, ${source.track.id})');
      throw Exception('Simulated transient replaceSourceAt failure');
    }
    if (index == currentIndex) {
      opsLog.add('replace-noop-active($index, ${source.track.id})');
      return;
    }
    await super.replaceSourceAt(index, source);
  }
}

void main() {
  group('Round-3 playback bugfix regressions (R3-K1, R3-K2)', () {
    test(
      'R3-K1: removeQueueItem resets _activeStartOffset on trackChanged and cancels in-flight handoff on empty/trackChanged',
      () async {
        final server = _onzokuServer();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final player = FakePlayerService();
        var quality = AudioQualityPreset.opus192;
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => quality,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getTranscodeOffsetEnabled: () => true,
          getLocalAudioPath: (id) => id == 't2' ? '/tmp/t2.flac' : null,
        );

        // t1 is transcoded (FLAC under opus192); t2 is a local downloaded file.
        await controller.playTracks([_track('t1'), _track('t2')]);
        // Seek t1 to 60s -> _activeStartOffset becomes 60s.
        await controller.seek(const Duration(seconds: 60));
        expect(player.sources[0].startOffset, const Duration(seconds: 60));

        // Remove active track t1 -> switches to direct-stream t2 (startOffset == 0s).
        await controller.removeQueueItem(0);
        expect(controller.state.currentTrack?.id, 't2');

        // Seeking t2 to 10s (< 60s) must use a direct seek rather than falsely
        // triggering _handleSeekBeforeOffset due to stale _activeStartOffset=60s.
        final opensBeforeSeek = player.openPlaylistCount;
        final seeksBefore = player.seekCount;
        await controller.seek(const Duration(seconds: 10));
        expect(player.seekCount, seeksBefore + 1);
        expect(player.openPlaylistCount, opensBeforeSeek);

        // Now verify emptying the queue via removeQueueItem cancels an in-flight
        // quality handoff (via ++_qualityHandoffGen).
        await controller.playTracks([_track('t3')]);
        final gate = Completer<void>();
        player.pendingHandoffGate = gate;
        quality = AudioQualityPreset.max;
        await controller.applyPlaybackPreferences(qualityChanged: true);
        await Future<void>.delayed(const Duration(milliseconds: 10));

        await controller.removeQueueItem(0);
        expect(controller.state.queue.isEmpty, isTrue);

        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(player.handoffCount, 0);

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );

    test(
      'R3-K1: _onSharedSessionLeft resets per-track state and invalidates in-flight handoff when leaving foreign session',
      () async {
        final server = _onzokuServer();
        final sseCtrl = StreamController<SessionSseEvent>.broadcast();
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final sessionMap = _foreignSessionJson(
          id: 'sess-r3-foreign',
          revision: 1,
          queue: ['t1'],
          positionMs: 60000,
          positionUpdatedAtMs: nowMs,
        );

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/rest/getSong.view')) {
            final id = req.url.queryParameters['id'] ?? 't1';
            return http.Response(
              jsonEncode({
                'subsonic-response': {
                  'status': 'ok',
                  'version': '1.16.1',
                  'song': {
                    'id': id,
                    'title': 'Track $id',
                    'artist': 'Artist',
                    'album': 'Album',
                    'albumId': 'alb-1',
                    'duration': 240,
                    'suffix': 'flac',
                    'bitRate': 1411,
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path.contains('/join')) {
            return http.Response(
              jsonEncode({'session': sessionMap}),
              200,
            );
          }
          if (req.url.path.contains('/leave')) {
            return http.Response('{}', 200);
          }
          return http.Response('{}', 200);
        });

        final client = SubsonicClient(server, httpClient: mockHttp);
        final player = FakePlayerService();
        var quality = AudioQualityPreset.opus192;
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => quality,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getTranscodeOffsetEnabled: () => true,
        );
        final sessionCtrl = SharedSessionController(
          getClient: () => client,
          getServer: () => server,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Local Device',
          platform: 'linux',
          openEvents: (_, _, _) => sseCtrl.stream,
        );
        controller.attachSharedSession(sessionCtrl);

        await sessionCtrl.joinSession(joinCode: 'R3FORN');
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(controller.state.currentTrack?.id, 't1');
        expect(player.sources.first.startOffset.inSeconds, greaterThan(0));

        // Start a quality handoff and hold it mid-flight.
        final gate = Completer<void>();
        player.pendingHandoffGate = gate;
        quality = AudioQualityPreset.max;
        await controller.applyPlaybackPreferences(qualityChanged: true);
        await Future<void>.delayed(const Duration(milliseconds: 10));

        // Leave the foreign shared session -> triggers _onSharedSessionLeft().
        await sessionCtrl.leaveSession();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(controller.state.queue.isEmpty, isTrue);

        // Release the gate: the stale handoff must be cancelled by ++_qualityHandoffGen.
        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(player.handoffCount, 0);

        await controller.dispose();
        sessionCtrl.dispose();
        await sseCtrl.close();
        await player.dispose();
        client.close();
      },
    );

    test(
      'R3-K2: removeQueueItem replaces nextItem offset source at pre-removal index before removeSourceAt (both index directions)',
      () async {
        final server = _onzokuServer();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final player = _StrictActiveReplacePlayer();
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => AudioQualityPreset.opus192,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getTranscodeOffsetEnabled: () => true,
        );

        // Case 1: removing index 0 (nextItem is at pre-removal index 1 -> res.currentIndex == 0 >= 0).
        await controller.playTracks([_track('t1'), _track('t2')]);
        await controller.next();
        expect(controller.state.currentTrack?.id, 't2');
        await controller.seek(const Duration(seconds: 60));
        expect(player.sources[1].startOffset, const Duration(seconds: 60));

        // Leave t2's offset source uncleaned when switching back to t1 so
        // removeQueueItem(0) must clean t2.
        player.failNextReplace = true;
        try {
          await controller.jumpToQueueIndex(0);
        } catch (_) {}
        expect(controller.state.currentTrack?.id, 't1');
        expect(player.sources[1].startOffset, const Duration(seconds: 60));

        player.opsLog.clear();
        await controller.removeQueueItem(0);

        expect(controller.state.currentTrack?.id, 't2');
        expect(player.sources.length, 1);
        expect(player.sources[0].startOffset, Duration.zero);
        expect(player.sources[0].uri, isNot(contains('timeOffset=')));
        final replaceIdx1 = player.opsLog.indexOf('replace(1, t2)');
        final removeIdx1 = player.opsLog.indexOf('remove(0)');
        expect(replaceIdx1, isNonNegative);
        expect(removeIdx1, isNonNegative);
        expect(replaceIdx1, lessThan(removeIdx1));
        expect(
          player.opsLog.any((op) => op.startsWith('replace-noop-active')),
          isFalse,
        );

        // Case 2: removing last item index 1 (nextItem is at pre-removal index 0 -> res.currentIndex == 0 < 1).
        await controller.playTracks([_track('t3'), _track('t4')]);
        await controller.seek(const Duration(seconds: 45));
        expect(player.sources[0].startOffset, const Duration(seconds: 45));

        player.failNextReplace = true;
        try {
          await controller.next();
        } catch (_) {}
        expect(controller.state.currentTrack?.id, 't4');
        expect(player.sources[0].startOffset, const Duration(seconds: 45));

        player.opsLog.clear();
        await controller.removeQueueItem(1);

        expect(controller.state.currentTrack?.id, 't3');
        expect(player.sources.length, 1);
        expect(player.sources[0].startOffset, Duration.zero);
        expect(player.sources[0].uri, isNot(contains('timeOffset=')));
        final replaceIdx2 = player.opsLog.indexOf('replace(0, t3)');
        final removeIdx2 = player.opsLog.indexOf('remove(1)');
        expect(replaceIdx2, isNonNegative);
        expect(removeIdx2, isNonNegative);
        expect(replaceIdx2, lessThan(removeIdx2));
        expect(
          player.opsLog.any((op) => op.startsWith('replace-noop-active')),
          isFalse,
        );

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );

    test(
      'stopAndClearQueue cancels in-flight startRadio mix and resets buildingMix',
      () async {
        final server = _onzokuServer();
        final similarCompleter = Completer<http.Response>();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('/rest/getSimilarSongs2.view')) {
              return similarCompleter.future;
            }
            return http.Response(
              jsonEncode({
                'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
              }),
              200,
            );
          }),
        );
        final player = FakePlayerService();
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );

        final radioFuture = controller.startRadio(_track('seed-1'));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(controller.state.buildingMix, isTrue);

        await controller.stopAndClearQueue();
        expect(controller.state.buildingMix, isFalse);
        expect(controller.state.queue.isEmpty, isTrue);

        // Complete the stale similar-songs response; it must not repopulate the queue.
        similarCompleter.complete(
          http.Response(
            jsonEncode({
              'subsonic-response': {
                'status': 'ok',
                'version': '1.16.1',
                'similarSongs2': {
                  'song': [
                    {
                      'id': 'sim-1',
                      'title': 'Similar 1',
                      'artist': 'Artist',
                      'album': 'Album',
                      'duration': 200,
                    },
                  ],
                },
              },
            }),
            200,
          ),
        );
        await radioFuture;

        expect(controller.state.buildingMix, isFalse);
        expect(controller.state.queue.isEmpty, isTrue);

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );
  });
}
