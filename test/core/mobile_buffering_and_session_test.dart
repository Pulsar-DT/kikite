import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/mobile/battery_optimization_service.dart';
import 'package:kikite/core/sessions/shared_session_controller.dart';
import 'package:kikite/core/sessions/shared_session_models.dart';

import '../helpers/fake_player_service.dart';

ServerConfig _onzokuServer() => const ServerConfig(
  id: 'srv-mobile-fix',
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

Map<String, dynamic> _sessionJson({
  String id = 'sess-meta-1',
  String name = 'Listening Room',
  bool allowOthers = false,
  bool showInDiscordRpc = false,
  int revision = 1,
  List<String> queue = const ['t1', 't2'],
  int currentIndex = 0,
  bool playing = true,
  int positionMs = 30000,
  int positionUpdatedAtMs = 1000000,
  int startAtMs = 0,
  bool shuffle = false,
  String repeatMode = 'off',
  String lastCommandDeviceId = 'dev-remote',
  double remoteVolume = 0.8,
}) => {
  'id': id,
  'name': name,
  'ownerUsername': 'alice',
  'joinCode': 'META12',
  'allowOthers': allowOthers,
  'showInDiscordRpc': showInDiscordRpc,
  'guestAccess': 'control',
  'revision': revision,
  'queue': queue,
  'currentIndex': currentIndex,
  'playing': playing,
  'positionMs': positionMs,
  'positionUpdatedAtMs': positionUpdatedAtMs,
  'startAtMs': startAtMs,
  'shuffle': shuffle,
  'repeatMode': repeatMode,
  'lastCommandDeviceId': lastCommandDeviceId,
  'devices': [
    {
      'deviceId': 'dev-local',
      'username': 'alice',
      'name': 'Android Phone',
      'platform': 'android',
      'audioOutputs': [
        {'id': 'auto', 'name': 'System Default', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': true,
      'volume': 1.0,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
    {
      'deviceId': 'dev-remote',
      'username': 'alice',
      'name': 'Desktop',
      'platform': 'linux',
      'audioOutputs': [
        {'id': 'auto', 'name': 'System Default', 'isDefault': true},
      ],
      'activeOutputId': 'auto',
      'isOutputActive': false,
      'volume': remoteVolume,
      'rttMs': 0,
      'lastSeenMs': positionUpdatedAtMs,
    },
  ],
  'createdAtMs': 999000,
  'updatedAtMs': positionUpdatedAtMs,
};

void main() {
  group('Mobile buffering position-jump fixes', () {
    test(
      'clears _pendingResumePos once position reaches within 250ms so later duration events do not re-seek',
      () async {
        final server = _onzokuServer();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        );
        final player = FakePlayerService()..simulateSeekable = false;
        final controller = PlaybackController(
          player: player,
          getClient: () => client,
          getServer: () => server,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          getTranscodeOffsetEnabled: () => false,
          retryBackoffs: const [Duration(milliseconds: 10)],
        );

        await controller.playTracks([_track('t1')]);
        player.simulatePosition(const Duration(seconds: 75));
        await Future<void>.delayed(Duration.zero);
        expect(controller.state.position, const Duration(seconds: 75));

        // Trigger error recovery on a direct stream (startOffset == 0).
        // Because simulateSeekable is false, durationStream won't immediately
        // consume _pendingResumePos; it stays armed at 75s.
        player.simulateError('Transient network drop');
        await Future<void>.delayed(const Duration(milliseconds: 40));

        // Now mark stream seekable and simulate position reaching 74.8s
        // (within 250ms of 75s) -> should clear _pendingResumePos.
        player.simulateSeekable = true;
        final seeksBefore = player.seekCount;
        player.simulatePosition(const Duration(milliseconds: 74800));
        await Future<void>.delayed(Duration.zero);
        expect(controller.state.position, const Duration(milliseconds: 74800));

        // Advance further to 90s and fire a late durationStream event (e.g.
        // after a buffering stall). Must NOT seek back to 75s!
        player.simulatePosition(const Duration(seconds: 90));
        await Future<void>.delayed(Duration.zero);
        player.simulateDuration(const Duration(seconds: 240));
        await Future<void>.delayed(const Duration(milliseconds: 10));

        expect(player.seekCount, seeksBefore);
        expect(controller.state.position, const Duration(seconds: 90));

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );

    test(
      'preserves resumePos captured before error backoff even if stale 0:00 position arrives during recovery',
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
          retryBackoffs: const [Duration(milliseconds: 50)],
        );

        await controller.playTracks([_track('t1')]);
        player.simulatePosition(const Duration(seconds: 95));
        await Future<void>.delayed(Duration.zero);
        expect(controller.state.position, const Duration(seconds: 95));

        final opensBefore = player.openPlaylistCount;
        // Fire playback error, then immediately emit stale 0:00 position during
        // the 50ms backoff window.
        player.simulateError('Connection reset by peer');
        await Future<void>.delayed(const Duration(milliseconds: 10));
        player.simulatePosition(Duration.zero);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        // Position must remain protected while _recoveringError is active.
        expect(controller.state.position, const Duration(seconds: 95));

        // Wait for backoff + retry openPlaylist to finish.
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(player.openPlaylistCount, opensBefore + 1);
        // Transcoded source must resume at 95s, NOT 0s!
        expect(player.sources[0].startOffset, const Duration(seconds: 95));

        await controller.dispose();
        await player.dispose();
        client.close();
      },
    );
  });

  group('Metadata-only SharedSession sync filter', () {
    test(
      'skips _onApplyRemoteSession when only metadata (Discord RPC, shareable, name, volume) changes',
      () async {
        final server = _onzokuServer();
        final sseCtrl = StreamController<SessionSseEvent>.broadcast();
        final client = SubsonicClient(
          server,
          httpClient: MockClient((request) async {
            final path = request.url.path;
            if (path.endsWith('/getSong.view')) {
              final id = request.url.queryParameters['id'] ?? 't1';
              return http.Response(
                jsonEncode({
                  'subsonic-response': {
                    'status': 'ok',
                    'song': {
                      'id': id,
                      'title': 'Track $id',
                      'artist': 'Artist',
                      'album': 'Album',
                      'albumId': 'alb-1',
                      'duration': 240,
                    },
                  },
                }),
                200,
              );
            }
            if (path.endsWith('/onzoku/sessions/join')) {
              return http.Response(
                jsonEncode({
                  'subsonic-response': {
                    'status': 'ok',
                    'session': _sessionJson(revision: 1),
                    'serverNowMs': 1000000,
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({
                'subsonic-response': {'status': 'ok'},
              }),
              200,
            );
          }),
        );

        final ctrl = SharedSessionController(
          getServer: () => server,
          getClient: () => client,
          isOnline: () => true,
          getAudioOutputs: () => const [],
          getActiveOutputId: () => 'auto',
          deviceId: 'dev-local',
          deviceName: 'Android Phone',
          platform: 'android',
          openEvents: (_, _, _) => sseCtrl.stream,
          nowMs: () => 1000000,
        );

        final appliedRevisions = <int>[];
        ctrl.bindPlaybackBridge(
          onApplyRemoteSession: (
            session,
            tracks, {
            required int estimatedServerNowMs,
            required bool isOutputActive,
            SessionDevice? myDevice,
            SessionDevice? primaryRemoteOutput,
            bool isExplicitSeek = false,
            bool isInitialJoin = false,
          }) async {
            appliedRevisions.add(session.revision);
          },
          onSessionLeft: () {},
        );

        await ctrl.joinByCode('META12');
        expect(appliedRevisions, [1]);

        // Revision 2: remote device toggles showInDiscordRpc, allowOthers,
        // name, and its own volume — playback fields are identical.
        sseCtrl.add(
          SessionSseEvent(
            type: SessionSseEventType.state,
            serverNowMs: 1000500,
            session: SharedSession.fromJson(
              _sessionJson(
                revision: 2,
                showInDiscordRpc: true,
                allowOthers: true,
                name: 'Renamed Room',
                remoteVolume: 0.4,
                lastCommandDeviceId: 'dev-remote',
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // State metadata updates immediately, but playback callback is NOT re-invoked!
        expect(ctrl.state.session?.revision, 2);
        expect(ctrl.state.session?.showInDiscordRpc, isTrue);
        expect(ctrl.state.session?.allowOthers, isTrue);
        expect(appliedRevisions, [1]);

        // Revision 3: actual playback change (paused + new positionMs) MUST apply.
        sseCtrl.add(
          SessionSseEvent(
            type: SessionSseEventType.state,
            serverNowMs: 1001000,
            session: SharedSession.fromJson(
              _sessionJson(
                revision: 3,
                showInDiscordRpc: true,
                allowOthers: true,
                playing: false,
                positionMs: 42000,
                positionUpdatedAtMs: 1001000,
                lastCommandDeviceId: 'dev-remote',
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(appliedRevisions, [1, 3]);

        await sseCtrl.close();
        ctrl.dispose();
        client.close();
      },
    );
  });

  group('BatteryOptimizationService', () {
    test('returns safe defaults on non-Android host / unit test environment', () async {
      expect(await BatteryOptimizationService.isExempt(), isTrue);
      expect(await BatteryOptimizationService.requestExemption(), isFalse);
    });
  });
}
