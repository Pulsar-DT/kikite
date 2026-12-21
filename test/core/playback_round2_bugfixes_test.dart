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
      id: 'srv-r2',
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

Track _track(String id, {int duration = 240}) => Track(
      id: id,
      title: 'Track $id',
      artist: 'Artist',
      album: 'Album',
      albumId: 'alb-1',
      duration: duration,
      suffix: 'flac',
      bitRate: 1411,
    );

Map<String, dynamic> _sessionJson({
  required String id,
  required int revision,
  required List<String> queue,
  int currentIndex = 0,
  bool playing = false,
  int positionMs = 0,
  int positionUpdatedAtMs = 1000000,
  int startAtMs = 0,
}) => {
  'id': id,
  'name': 'Round 2 Session',
  'ownerUsername': 'alice',
  'joinCode': 'R2TEST',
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
  'startAtMs': startAtMs,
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

class _ThrowingRetryFakePlayer extends FakePlayerService {
  bool throwOnOpen = false;

  @override
  Future<void> openPlaylist(
    List<PlaybackTrackSource> newSources, {
    int initialIndex = 0,
    Duration initialPosition = Duration.zero,
    bool play = true,
  }) async {
    if (throwOnOpen) {
      openPlaylistCount += 1;
      opsLog.add('openPlaylist-throw(${newSources.length}, idx=$initialIndex)');
      throw Exception('openPlaylist network failure');
    }
    await super.openPlaylist(
      newSources,
      initialIndex: initialIndex,
      initialPosition: initialPosition,
      play: play,
    );
  }
}

void main() {
  group('Round-2 playback bugfix regressions (K1-K4)', () {
    test(
      'K1: transcode-offset scheduled start re-anchors via _handleSeekBeforeOffset and never calls raw player.seek()',
      () async {
        final server = _onzokuServer();
        final sseCtrl = StreamController<SessionSseEvent>.broadcast();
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
                    'duration': 240,
                    'suffix': 'flac',
                    'bitRate': 1411,
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/rest/onzoku/sessions/create')) {
            return http.Response(
              jsonEncode({
                'session': _sessionJson(
                  id: 'sess-k1',
                  revision: 1,
                  queue: ['t1', 't2'],
                ),
                'serverNowMs': 1000000,
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        });
        final client = SubsonicClient(server, httpClient: mockHttp);
        final player = FakePlayerService();
        final sessionCtrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => '',
          deviceId: 'dev-local',
          deviceName: 'Local',
          platform: 'linux',
          nowMs: () => 1000000,
          openEvents: (_, _, _) => sseCtrl.stream,
        );
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => AudioQualityPreset.opus192,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getTranscodeOffsetEnabled: () => true,
        );
        controller.attachSharedSession(sessionCtrl);

        await controller.playTracks(
          [_track('t1'), _track('t2')],
          autoPlay: false,
        );
        await sessionCtrl.ensureAutoSessionStarted(
          queue: [_track('t1'), _track('t2')],
          currentIndex: 0,
          playing: false,
          position: Duration.zero,
          shuffle: false,
          repeatMode: 'off',
          volume: 1.0,
        );

        final opensBefore = player.openPlaylistCount;
        final seeksBefore = player.seekCount;

        // Scheduled start at 45s (> 3000ms drift from 0s) on a transcoded track.
        final snap = SharedSession.fromJson(
          _sessionJson(
            id: 'sess-k1',
            revision: 2,
            queue: ['t1', 't2'],
            currentIndex: 0,
            playing: true,
            positionMs: 45000,
            positionUpdatedAtMs: 1000000,
            startAtMs: 1000350,
          ),
        );
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            sessionId: 'sess-k1',
            session: snap,
            serverNowMs: 1000000,
          ),
        );

        // Must NOT call raw player.seek(); must re-anchor via openPlaylist with 45s offset.
        expect(player.seekCount, seeksBefore);
        expect(player.openPlaylistCount, greaterThan(opensBefore));
        expect(player.sources[0].startOffset, const Duration(seconds: 45));

        // Now test small drift (< 3000ms) while paused at 45s: neither seek nor re-anchor.
        await player.pause();
        final opensBeforeSmallDrift = player.openPlaylistCount;
        final snapSmallDrift = SharedSession.fromJson(
          _sessionJson(
            id: 'sess-k1',
            revision: 3,
            queue: ['t1', 't2'],
            currentIndex: 0,
            playing: true,
            positionMs: 46000,
            positionUpdatedAtMs: 1000000,
            startAtMs: 1000350,
          ),
        );
        await sessionCtrl.handleSseEvent(
          SessionSseEvent(
            type: SessionSseEventType.snapshot,
            sessionId: 'sess-k1',
            session: snapSmallDrift,
            serverNowMs: 1000000,
          ),
        );

        expect(player.seekCount, seeksBefore);
        expect(player.openPlaylistCount, opensBeforeSmallDrift);

        await controller.dispose();
        sessionCtrl.dispose();
        await sseCtrl.close();
        await player.dispose();
        client.close();
      },
    );

    test(
      'K2: stale timeOffset source is cleaned on track switch (manual jump and engine auto-advance)',
      () async {
        final server = _onzokuServer();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final player = FakePlayerService();
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => AudioQualityPreset.opus192,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getTranscodeOffsetEnabled: () => true,
        );

        await controller.playTracks([_track('t1'), _track('t2')]);
        expect(player.sources[0].startOffset, Duration.zero);

        // Seek t1 to 60s -> t1 source in player now has startOffset=60s and timeOffset=60.
        await controller.seek(const Duration(seconds: 60));
        expect(player.sources[0].startOffset, const Duration(seconds: 60));
        expect(player.sources[0].uri, contains('timeOffset=60'));

        // Manual switch to t2 via next(): t1's stale offset source must be cleaned.
        await controller.next();
        expect(controller.state.currentTrack?.id, 't2');
        expect(player.sources[0].startOffset, Duration.zero);
        expect(player.sources[0].uri, isNot(contains('timeOffset=')));

        // Switching back to t1 starts cleanly at 0s.
        await controller.previous();
        expect(controller.state.currentTrack?.id, 't1');
        expect(player.sources[0].startOffset, Duration.zero);
        expect(player.position, Duration.zero);

        // Seek t1 to 45s again, then simulate natural engine auto-advance to t2.
        await controller.seek(const Duration(seconds: 45));
        expect(player.sources[0].startOffset, const Duration(seconds: 45));
        player.simulateAutoAdvance(1);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(controller.state.currentTrack?.id, 't2');
        expect(player.sources[0].startOffset, Duration.zero);
        expect(player.sources[0].uri, isNot(contains('timeOffset=')));

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );

    test(
      'K3: openPlaylist throwing during error retry continues backoff retries and advances on exhaustion',
      () async {
        final server = _onzokuServer();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final player = _ThrowingRetryFakePlayer();
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          retryBackoffs: const [
            Duration(milliseconds: 5),
            Duration(milliseconds: 5),
            Duration(milliseconds: 5),
          ],
        );

        await controller.playTracks([_track('t1'), _track('t2')]);
        expect(controller.state.currentTrack?.id, 't1');
        expect(player.openPlaylistCount, 1);

        // Make retry openPlaylist throw every time.
        player.throwOnOpen = true;
        player.simulateError('stream decode failed');

        // Wait for all 3 retries + auto-advance to complete.
        await Future<void>.delayed(const Duration(milliseconds: 120));

        // 1 initial open + 3 retry attempts = 4.
        expect(player.openPlaylistCount, 4);
        expect(controller.state.currentTrack?.id, 't2');
        expect(controller.state.lastError, contains('after 3 retries'));
        expect(controller.state.retryAttempt, 0);

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );

    test(
      'K4: removeQueueItem passes explicit play: true when playing and play: false when paused',
      () async {
        final server = _onzokuServer();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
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

        // While playing: removing active track must pass play: true (not null).
        await controller.playTracks([_track('t1'), _track('t2')], autoPlay: true);
        expect(controller.state.playing, isTrue);
        player.lastJumpPlay = null;

        await controller.removeQueueItem(0);
        expect(controller.state.currentTrack?.id, 't2');
        expect(player.lastJumpPlay, isTrue);

        // While paused: removing active track must pass play: false.
        await controller.playTracks(
          [_track('t3'), _track('t4')],
          autoPlay: false,
        );
        expect(controller.state.playing, isFalse);
        player.lastJumpPlay = null;

        await controller.removeQueueItem(0);
        expect(controller.state.currentTrack?.id, 't4');
        expect(player.lastJumpPlay, isFalse);

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );

    test(
      'K5: playing=true during retry openPlaylist does not reset retryCount before audio advances',
      () async {
        final server = _onzokuServer();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final player = FakePlayerService();
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          retryBackoffs: const [
            Duration(milliseconds: 5),
            Duration(milliseconds: 5),
            Duration(milliseconds: 5),
          ],
        );

        await controller.playTracks([_track('bad'), _track('next')]);
        expect(controller.state.currentTrack?.id, 'bad');
        expect(player.openPlaylistCount, 1);

        // Simulate mpv emitting playing=true synchronously on each openPlaylist
        // followed by a fatal stream error at pos=0:00 (e.g. Subsonic error JSON).
        for (var i = 0; i < 4; i++) {
          player.simulateError('Failed to recognize file format.');
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }

        // Must exhaust retries (1 initial + 3 retries = 4 opens on 'bad', then skip to 'next').
        expect(controller.state.currentTrack?.id, 'next');
        expect(controller.state.lastError, contains('after 3 retries'));
        expect(controller.state.retryAttempt, 0);

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );
  });
}
