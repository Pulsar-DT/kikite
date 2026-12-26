import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/downloads/download_manager.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:kikite/features/settings/sections/downloads_settings_section.dart';
import 'package:kikite/features/settings/sections/playback_settings_section.dart';
import 'package:kikite/features/upload/upload_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../helpers/fake_player_service.dart';

const _testServer = ServerConfig(
  id: 'srv-fast',
  name: 'Test Server',
  baseUrl: 'http://127.0.0.1:4533',
  authMode: AuthMode.apiKey,
  credential: 'test-key',
  isActive: true,
);

Map<String, dynamic> _subsonicOk(Map<String, dynamic> body) => {
  'subsonic-response': {'status': 'ok', 'version': '1.16.1', ...body},
};

void main() {
  group('Fast startup & imperative ReplayGain before playback', () {
    test(
      'fast-starts larger queues with target track immediately and hydrates surrounding tracks in order',
      () async {
        final player = FakePlayerService();
        final tracks = [
          for (var i = 0; i < 10; i++)
            Track(
              id: 'tr-$i',
              title: 'Track $i',
              artist: 'Artist',
              albumId: 'alb-1',
              duration: 200,
              replayGain: ReplayGainInfo(trackGain: -6.0 - i * 0.2),
            ),
        ];

        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => null,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.track,
          getGaplessEnabled: () => true,
        );
        addTearDown(() async {
          await pb.dispose();
          await player.dispose();
        });

        await pb.playTracks(tracks, startIndex: 4);

        // Fast startup must open only the target track first, with ReplayGain
        // applied BEFORE openPlaylist.
        final openIdx = player.opsLog.indexWhere(
          (op) => op.startsWith('openPlaylist('),
        );
        final rgIdx = player.opsLog.indexWhere(
          (op) => op.startsWith('setReplayGain('),
        );
        expect(openIdx, greaterThan(0));
        expect(rgIdx, greaterThanOrEqualTo(0));
        expect(rgIdx, lessThan(openIdx));
        expect(player.opsLog[openIdx], 'openPlaylist(1, idx=0)');

        // Wait for background hydration to settle.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(
          player.sources.map((s) => s.track.id).toList(),
          [for (var i = 0; i < 10; i++) 'tr-$i'],
        );
        expect(player.currentIndex, 4);

        // Skipping forward and backward works cleanly on hydrated playlist.
        await pb.next();
        expect(pb.state.currentTrack?.id, 'tr-5');
        expect(player.currentIndex, 5);

        await pb.jumpToQueueIndex(1);
        expect(pb.state.currentTrack?.id, 'tr-1');
        expect(player.currentIndex, 1);
      },
    );

    test(
      'applyPlaybackPreferences(qualityChanged: true) cancels in-flight fast-start hydration without duplicating tracks',
      () async {
        final player = FakePlayerService();
        final tracks = [
          for (var i = 0; i < 60; i++)
            Track(
              id: 'tr-$i',
              title: 'Track $i',
              artist: 'Artist',
              albumId: 'alb-1',
              duration: 200,
              replayGain: const ReplayGainInfo(trackGain: -6.0),
            ),
        ];

        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => null,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.track,
          getGaplessEnabled: () => true,
        );
        addTearDown(() async {
          await pb.dispose();
          await player.dispose();
        });

        await pb.playTracks(tracks, startIndex: 30);
        // Flush microtasks so chunk 1 finishes and background hydration pauses
        // at its inter-chunk yield (Future.delayed(Duration.zero)).
        for (var i = 0; i < 30; i++) {
          await Future<void>.value();
        }
        // Trigger _refreshInactiveQueueSources while hydration still has
        // remaining suffix and prefix chunks pending.
        await pb.applyPlaybackPreferences(qualityChanged: true);
        final reconcileOpIdx = player.opsLog.lastIndexOf('reconcile(60, idx=30)');
        expect(reconcileOpIdx, greaterThan(0));

        await Future<void>.delayed(const Duration(milliseconds: 30));

        // No stale hydration append/insert operations may run after reconcile.
        final postReconcileOps = player.opsLog.sublist(reconcileOpIdx + 1);
        expect(
          postReconcileOps.where(
            (op) => op.startsWith('append(') || op.startsWith('insert('),
          ),
          isEmpty,
        );
        expect(
          player.sources.map((s) => s.track.id).toList(),
          [for (var i = 0; i < 60; i++) 'tr-$i'],
        );
        expect(player.currentIndex, 30);
      },
    );

    test(
      'fetches missing ReplayGain via getSong and applies it BEFORE openPlaylist and jumpToIndex',
      () async {
        final player = FakePlayerService();
        final getSongCalls = <String>[];
        final client = SubsonicClient(
          _testServer,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('getSong.view')) {
              final id = req.url.queryParameters['id'] ?? '';
              getSongCalls.add(id);
              return http.Response(
                jsonEncode(
                  _subsonicOk({
                    'song': {
                      'id': id,
                      'title': 'Song $id',
                      'artist': 'Artist',
                      'duration': 180,
                      'replayGain': {
                        'trackGain': -9.5,
                        'trackPeak': 0.98,
                        'albumGain': -8.2,
                        'albumPeak': 0.99,
                      },
                    },
                  }),
                ),
                200,
              );
            }
            return http.Response(jsonEncode(_subsonicOk({})), 200);
          }),
        );
        addTearDown(client.close);

        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.track,
          getGaplessEnabled: () => true,
        );
        addTearDown(() async {
          await pb.dispose();
          await player.dispose();
        });

        const t1 = Track(id: 'loud-1', title: 'Loud 1', duration: 180);
        const t2 = Track(id: 'loud-2', title: 'Loud 2', duration: 180);

        await pb.playTracks(const [t1, t2], startIndex: 0);

        expect(getSongCalls, contains('loud-1'));
        expect(player.sources.first.track.replayGain.trackGain, -9.5);
        final openIdx = player.opsLog.indexWhere(
          (op) => op.startsWith('openPlaylist('),
        );
        final rgIdx = player.opsLog.indexWhere(
          (op) => op.startsWith('setReplayGain('),
        );
        expect(rgIdx, greaterThanOrEqualTo(0));
        expect(rgIdx, lessThan(openIdx));

        // Now jump to track 2 (which starts without ReplayGain in a fresh list
        // or was prefetched) — verify setReplayGain is called BEFORE jump(1).
        player.opsLog.clear();
        await pb.jumpToQueueIndex(1);
        expect(pb.state.currentTrack?.replayGain.trackGain, -9.5);
        expect(player.sources[1].track.replayGain.trackGain, -9.5);
        final jumpIdx = player.opsLog.indexOf('jump(1)');
        final rgBeforeJump = player.opsLog.lastIndexWhere(
          (op) => op.startsWith('setReplayGain('),
        );
        expect(jumpIdx, greaterThan(0));
        expect(rgBeforeJump, greaterThanOrEqualTo(0));
        expect(rgBeforeJump, lessThan(jumpIdx));
      },
    );

    test(
      'local downloaded tracks always play locally with 0 getSong calls when metadata has ReplayGain',
      () async {
        final player = FakePlayerService();
        var getSongCalls = 0;
        final client = SubsonicClient(
          _testServer,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('getSong.view')) {
              getSongCalls++;
            }
            return http.Response(jsonEncode(_subsonicOk({})), 200);
          }),
        );
        addTearDown(client.close);

        const localMeta = Track(
          id: 'dl-1',
          title: 'Offline Song',
          duration: 210,
          replayGain: ReplayGainInfo(trackGain: -7.25, trackPeak: 0.95),
        );
        // Caller passes a bare track without ReplayGain (e.g. from a search/list
        // cache), while local download metadata holds the saved ReplayGain.
        const bareTrack = Track(
          id: 'dl-1',
          title: 'Offline Song',
          duration: 210,
        );

        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.mp3_192,
          getReplayGainMode: () => ReplayGainMode.track,
          getGaplessEnabled: () => true,
          getLocalAudioPath: (id) =>
              id == 'dl-1' ? '/tmp/kikite_offline/dl-1.opus' : null,
          getLocalTrackMetadata: (id) => id == 'dl-1' ? localMeta : null,
        );
        addTearDown(() async {
          await pb.dispose();
          await player.dispose();
        });

        await pb.playTracks(const [bareTrack]);

        expect(getSongCalls, 0);
        expect(player.sources, hasLength(1));
        expect(player.sources.first.isLocalFile, isTrue);
        expect(player.sources.first.localPath, '/tmp/kikite_offline/dl-1.opus');
        expect(player.sources.first.quality.source, PlaybackSource.download);
        expect(player.sources.first.track.replayGain.trackGain, -7.25);
      },
    );

    test(
      'startRadio begins playing seed track immediately before similar tracks arrive',
      () async {
        final player = FakePlayerService();
        final similarCompleter = Completer<void>();
        final client = SubsonicClient(
          _testServer,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('getSimilarSongs2.view')) {
              await similarCompleter.future;
              return http.Response(
                jsonEncode(
                  _subsonicOk({
                    'similarSongs2': {
                      'song': [
                        {'id': 'sim-1', 'title': 'Similar 1', 'duration': 180},
                        {'id': 'sim-2', 'title': 'Similar 2', 'duration': 180},
                      ],
                    },
                  }),
                ),
                200,
              );
            }
            return http.Response(jsonEncode(_subsonicOk({})), 200);
          }),
        );
        addTearDown(client.close);

        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
        );
        addTearDown(() async {
          if (!similarCompleter.isCompleted) similarCompleter.complete();
          await pb.dispose();
          await player.dispose();
        });

        const seed = Track(id: 'seed-1', title: 'Seed Song', duration: 200);
        final radioFuture = pb.startRadio(seed, shuffleMix: true);

        // Give playTracks a moment to open the seed track while similar songs
        // request is still blocked.
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(player.playing, isTrue);
        expect(pb.state.currentTrack?.id, 'seed-1');
        expect(pb.state.buildingMix, isTrue);

        // Now release similar songs and verify they append in the background.
        similarCompleter.complete();
        await radioFuture;
        expect(pb.state.buildingMix, isFalse);
        expect(pb.state.queue.items.length, 3);
        expect(pb.state.queue.items.first.track.id, 'seed-1');
      },
    );

    test(
      'player service source invariants apply ReplayGain BEFORE open/jump/play',
      () {
        final mediaKitSrc = File(
          'lib/core/audio/media_kit_player_service.dart',
        ).readAsStringSync();
        final openStart = mediaKitSrc.indexOf(
          'Future<void> _openPlaylistUnlocked(',
        );
        final openSlice = mediaKitSrc.substring(openStart, openStart + 5000);
        final rgBeforeOpen = openSlice.indexOf(
          'await _applyReplayGainAndVolume(index: safeIdx);',
        );
        final mpvOpen = openSlice.indexOf('await _player.open(');
        expect(rgBeforeOpen, greaterThan(0));
        expect(mpvOpen, greaterThan(0));
        expect(rgBeforeOpen, lessThan(mpvOpen));

        final jumpStart = mediaKitSrc.indexOf('Future<void> jumpToIndex(');
        final jumpSlice = mediaKitSrc.substring(jumpStart, jumpStart + 2200);
        final rgBeforeJump = jumpSlice.indexOf(
          'await _applyReplayGainAndVolume(index: index);',
        );
        final mpvJump = jumpSlice.indexOf('await _player.jump(index);');
        expect(rgBeforeJump, greaterThan(0));
        expect(mpvJump, greaterThan(0));
        expect(rgBeforeJump, lessThan(mpvJump));

        final mobileSrc = File(
          'lib/core/audio/mobile_audio_player_service.dart',
        ).readAsStringSync();
        final mobilePlayStart = mobileSrc.lastIndexOf(
          'Future<void> play() async',
        );
        final mobilePlayEnd = mobileSrc.indexOf(
          '\n  @override',
          mobilePlayStart,
        );
        final mobilePlaySlice = mobileSrc.substring(
          mobilePlayStart,
          mobilePlayEnd > mobilePlayStart
              ? mobilePlayEnd
              : mobilePlayStart + 2200,
        );
        final rgBeforeMobilePlay = mobilePlaySlice.indexOf(
          'await _applyEffectiveVolume(',
        );
        final jaPlay = mobilePlaySlice.indexOf('_player.play().catchError');
        expect(rgBeforeMobilePlay, greaterThan(0));
        expect(jaPlay, greaterThan(0));
        expect(rgBeforeMobilePlay, lessThan(jaPlay));
      },
    );

    test(
      'preserves ReplayGain cache across playTracks calls and clears it onServerSwitched',
      () async {
        final player = FakePlayerService();
        var getSongCalls = 0;
        final client = SubsonicClient(
          _testServer,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('getSong.view')) {
              getSongCalls++;
              final id = req.url.queryParameters['id'] ?? '';
              return http.Response(
                jsonEncode(
                  _subsonicOk({
                    'song': {
                      'id': id,
                      'title': 'Track $id',
                      'duration': 200,
                      'replayGain': {'trackGain': -6.25, 'trackPeak': 0.95},
                    },
                  }),
                ),
                200,
              );
            }
            return http.Response(jsonEncode(_subsonicOk({})), 200);
          }),
        );
        addTearDown(client.close);

        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.track,
          getGaplessEnabled: () => true,
        );
        addTearDown(() async {
          await pb.dispose();
          await player.dispose();
        });

        const bareTrack = Track(
          id: 'cached-rg-1',
          title: 'Track cached-rg-1',
          duration: 200,
        );
        const otherTrack = Track(
          id: 'other-rg-2',
          title: 'Other Track',
          duration: 180,
          replayGain: ReplayGainInfo(trackGain: -4.0),
        );

        // First queue start fetches ReplayGain once via getSong.
        await pb.playTracks(const [bareTrack]);
        expect(getSongCalls, 1);
        expect(player.sources.first.track.replayGain.trackGain, -6.25);

        // Switch to another queue and back to the same bare track: ReplayGain
        // cache must persist across queues so zero extra getSong calls occur.
        await pb.playTracks(const [otherTrack]);
        await pb.playTracks(const [bareTrack]);
        expect(getSongCalls, 1);
        expect(player.sources.first.track.replayGain.trackGain, -6.25);

        // Switching servers must clear the ReplayGain cache.
        await pb.onServerSwitched();
        await pb.playTracks(const [bareTrack]);
        expect(getSongCalls, 2);
        expect(player.sources.first.track.replayGain.trackGain, -6.25);
      },
    );

    test(
      'defers audio and lyrics prefetch while track is buffering and runs immediately when buffering settles',
      () async {
        final player = FakePlayerService();
        final prefetchedLyricsIds = <String>[];
        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => null,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          prefetchLyrics: (track) async {
            prefetchedLyricsIds.add(track.id);
          },
        );
        addTearDown(() async {
          await pb.dispose();
          await player.dispose();
        });

        final tracks = [
          const Track(id: 'buf-1', title: 'Track 1', duration: 200),
          const Track(id: 'buf-2', title: 'Track 2', duration: 200),
        ];
        await pb.playTracks(tracks);
        player.simulateBuffering(true);
        await Future<void>.delayed(Duration.zero);

        // Past the normal 300ms debounce, prefetch should still be deferred
        // because track 1 is actively buffering.
        await Future<void>.delayed(const Duration(milliseconds: 380));
        expect(prefetchedLyricsIds, isEmpty);

        // Once buffering clears, deferred prefetch fires immediately.
        player.simulateBuffering(false);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(prefetchedLyricsIds, contains('buf-2'));
      },
    );
  });

  group('Prioritize server queue & stale background overwrite protection', () {
    test(
      'syncQueueToServer(force: false) never overwrites server with unmodified paused local queue',
      () async {
        final player = FakePlayerService();
        var saveCalls = 0;
        final client = SubsonicClient(
          _testServer,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('savePlayQueue.view') ||
                req.url.path.endsWith('savePlayQueueByIndex.view')) {
              saveCalls++;
            }
            return http.Response(jsonEncode(_subsonicOk({})), 200);
          }),
        );
        addTearDown(client.close);

        final savedLocalJson = jsonEncode({
          'serverId': _testServer.id,
          'currentIndex': 0,
          'positionMs': 15000,
          'repeatMode': 'off',
          'tracks': [
            const Track(id: 'old-phone-1', title: 'Old Phone Song').toJson(),
          ],
        });

        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          loadLocalQueueJson: () async => savedLocalJson,
        );
        addTearDown(() async {
          await pb.dispose();
          await player.dispose();
        });

        final restored = await pb.restoreLocalQueueOnLaunch();
        expect(restored, isTrue);
        expect(pb.state.currentTrack?.id, 'old-phone-1');
        expect(pb.state.playing, isFalse);

        // Backgrounding/pausing without mutating the queue must NOT push stale
        // local state over another device's newer server queue.
        final pushedAuto = await pb.syncQueueToServer(force: false);
        expect(pushedAuto, isFalse);
        expect(saveCalls, 0);

        // Explicit force sync still works when the user asks for it.
        final pushedForced = await pb.syncQueueToServer(force: true);
        expect(pushedForced, isTrue);
        expect(saveCalls, 1);
      },
    );

    test(
      'syncFromServerQueueOnResume pulls newer server queue when paused and never interrupts playback',
      () async {
        final player = FakePlayerService();
        var serverTracks = [
          {'id': 'laptop-1', 'title': 'Laptop Track 1', 'duration': 200},
          {'id': 'laptop-2', 'title': 'Laptop Track 2', 'duration': 220},
        ];
        var serverCurrentIndex = 1;
        var serverPositionMs = 42000;

        final client = SubsonicClient(
          _testServer,
          httpClient: MockClient((req) async {
            if (req.url.path.endsWith('getPlayQueue.view') ||
                req.url.path.endsWith('getPlayQueueByIndex.view')) {
              return http.Response(
                jsonEncode(
                  _subsonicOk({
                    'playQueue': {
                      'current': serverTracks[serverCurrentIndex]['id'],
                      'currentIndex': serverCurrentIndex,
                      'position': serverPositionMs,
                      'entry': serverTracks,
                    },
                  }),
                ),
                200,
              );
            }
            return http.Response(jsonEncode(_subsonicOk({})), 200);
          }),
        );
        addTearDown(client.close);

        final savedLocalJson = jsonEncode({
          'serverId': _testServer.id,
          'currentIndex': 0,
          'positionMs': 5000,
          'repeatMode': 'off',
          'tracks': [
            const Track(id: 'phone-old', title: 'Old Phone Track').toJson(),
          ],
        });

        final pb = PlaybackController(
          player: player,
          getServer: () => _testServer,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getReplayGainMode: () => ReplayGainMode.off,
          getGaplessEnabled: () => true,
          loadLocalQueueJson: () async => savedLocalJson,
        );
        addTearDown(() async {
          await pb.dispose();
          await player.dispose();
        });

        await pb.restoreLocalQueueOnLaunch();
        expect(pb.state.currentTrack?.id, 'phone-old');

        // Returning to app while paused fetches the laptop's newer server queue.
        final updated = await pb.syncFromServerQueueOnResume();
        expect(updated, isTrue);
        expect(pb.state.queue.items.map((i) => i.track.id).toList(), [
          'laptop-1',
          'laptop-2',
        ]);
        expect(pb.state.queue.currentIndex, 1);
        expect(pb.state.position, const Duration(seconds: 42));
        expect(pb.state.playing, isFalse);

        // Calling again with identical server queue is a clean no-op.
        final updatedAgain = await pb.syncFromServerQueueOnResume();
        expect(updatedAgain, isFalse);

        // If the user starts playing locally, resume sync must NOT clobber it.
        await pb.togglePlayPause();
        expect(pb.state.playing, isTrue);
        serverTracks = [
          {'id': 'laptop-3', 'title': 'Laptop Track 3', 'duration': 180},
        ];
        serverCurrentIndex = 0;
        serverPositionMs = 0;
        final whilePlaying = await pb.syncFromServerQueueOnResume();
        expect(whilePlaying, isFalse);
        expect(pb.state.currentTrack?.id, 'laptop-2');
      },
    );
  });

  group('Download transcode format, local container lookup & ReplayGain persistence', () {
    test(
      'DownloadFormatPreset encodes exact transcode formats and persists with SettingsNotifier',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        // Wait for initial SettingsNotifier._load() to finish before mutating.
        container.read(settingsProvider);
        for (var i = 0; i < 40; i++) {
          if (container.read(settingsProvider).loaded) break;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }

        await container
            .read(settingsProvider.notifier)
            .setDownloadFormat(DownloadFormatPreset.opus128);
        expect(
          container.read(settingsProvider).downloadFormat,
          DownloadFormatPreset.opus128,
        );
        expect(
          container.read(settingsProvider).downloadServerTranscodeProfile,
          isNull,
        );
        expect(
          DownloadFormatPreset.opus128.toTranscodeProfile(),
          const TranscodeProfileSelection(
            id: 'download_opus_128',
            format: 'opus',
            bitRate: 128,
          ),
        );
        expect(
          DownloadFormatPreset.aac256.toTranscodeProfile(),
          const TranscodeProfileSelection(
            id: 'download_aac_256',
            format: 'aac',
            bitRate: 256,
          ),
        );
        expect(
          DownloadFormatPreset.flac.toTranscodeProfile(),
          const TranscodeProfileSelection(
            id: 'download_flac',
            format: 'flac',
            bitRate: 0,
          ),
        );
        expect(DownloadFormatPreset.original.toTranscodeProfile(), isNull);
        expect(DownloadFormatPreset.sameAsStreaming.toTranscodeProfile(), isNull);

        await container
            .read(settingsProvider.notifier)
            .setPrioritizeServerQueue(true);
        expect(container.read(settingsProvider).prioritizeServerQueue, isTrue);
        expect(
          await db.getSetting('playback.prioritizeServerQueue'),
          'true',
        );
        expect(await db.getSetting('downloads.format'), 'opus_128');
      },
    );

    test(
      'DownloadManager downloads in chosen transcode format and persists fetched ReplayGain',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        final tmpDir = await Directory.systemTemp.createTemp('kikite_dl_rg_');
        addTearDown(() async {
          await db.close();
          if (tmpDir.existsSync()) {
            await tmpDir.delete(recursive: true);
          }
        });

        Uri? capturedStreamUri;
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('stream.view')) {
            capturedStreamUri = req.url;
            return http.Response.bytes(List<int>.filled(256, 7), 200);
          }
          if (req.url.path.endsWith('getSong.view')) {
            return http.Response(
              jsonEncode(
                _subsonicOk({
                  'song': {
                    'id': 'dl-transcode-1',
                    'title': 'Transcoded Offline Song',
                    'artist': 'Artist',
                    'suffix': 'flac',
                    'duration': 180,
                    'replayGain': {'trackGain': -10.4, 'trackPeak': 0.97},
                  },
                }),
              ),
              200,
            );
          }
          return http.Response(jsonEncode(_subsonicOk({})), 200);
        });
        final client = SubsonicClient(_testServer, httpClient: mockHttp);
        addTearDown(client.close);

        final dm = DownloadManager(
          db: db,
          getServer: () => _testServer,
          getClient: () => client,
          getQualityPreset: () => AudioQualityPreset.max,
          getServerTranscodeProfile: () =>
              DownloadFormatPreset.aac256.toTranscodeProfile(),
          getCapMb: () => 1024,
          resolveRootDir: () async => tmpDir.path,
          createHttpClient: () => mockHttp,
        );
        addTearDown(dm.dispose);

        await dm.bindServer(_testServer);
        const track = Track(
          id: 'dl-transcode-1',
          title: 'Transcoded Offline Song',
          artist: 'Artist',
          albumId: 'alb-dl',
          suffix: 'flac',
          duration: 180,
        );
        await dm.enqueueAlbum(
          const Album(id: 'alb-dl', name: 'Offline Album', artist: 'Artist'),
          const [track],
        );

        // Wait for download completion.
        for (var i = 0; i < 40; i++) {
          if (dm.state.isTrackDownloaded('dl-transcode-1')) break;
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }

        expect(dm.state.isTrackDownloaded('dl-transcode-1'), isTrue);
        expect(capturedStreamUri?.queryParameters['format'], 'aac');
        expect(capturedStreamUri?.queryParameters['maxBitRate'], '256');
        final localPath = dm.state.localAudioPath('dl-transcode-1');
        expect(localPath, isNotNull);
        expect(p.extension(localPath!), '.m4a');

        // Persisted metadata must now include the fetched ReplayGain!
        final localMeta = dm.state.localTrackMetadata('dl-transcode-1');
        expect(localMeta?.replayGain.trackGain, -10.4);
        expect(localMeta?.replayGain.trackPeak, 0.97);

        // completedTracksForContainer returns the local album immediately.
        final containerTracks = dm.state.completedTracksForContainer(
          'album',
          'alb-dl',
        );
        expect(containerTracks, isNotNull);
        expect(containerTracks, hasLength(1));
        expect(containerTracks!.first.replayGain.trackGain, -10.4);
      },
    );
  });

  group('Settings UI widgets', () {
    testWidgets(
      'DownloadsSettingsSection lets user pick download transcode format',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        late WidgetRef capturedRef;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              activeServerProvider.overrideWithValue(_testServer),
              subsonicClientProvider.overrideWithValue(null),
              onzokuTranscodeProfilesProvider.overrideWith(
                (ref) async => const <OnzokuTranscodeProfileItem>[],
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Consumer(
                    builder: (context, ref, _) {
                      capturedRef = ref;
                      return const DownloadsSettingsSection();
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Download format'), findsOneWidget);
        expect(find.text('Same as streaming quality'), findsOneWidget);

        await tester.tap(find.text('Same as streaming quality'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OPUS · 128 kbps').last);
        await tester.pumpAndSettle();

        expect(
          capturedRef.read(settingsProvider).downloadFormat,
          DownloadFormatPreset.opus128,
        );
      },
    );

    testWidgets(
      'PlaybackSettingsSection toggles Prioritize server queue setting',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);

        late WidgetRef capturedRef;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              activeServerProvider.overrideWithValue(_testServer),
              subsonicClientProvider.overrideWithValue(null),
              onzokuTranscodeProfilesProvider.overrideWith(
                (ref) async => const <OnzokuTranscodeProfileItem>[],
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: Consumer(
                    builder: (context, ref, _) {
                      capturedRef = ref;
                      return const PlaybackSettingsSection();
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final label = find.text('Prioritize server queue');
        await tester.scrollUntilVisible(
          label,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(label, findsOneWidget);
        expect(
          capturedRef.read(settingsProvider).prioritizeServerQueue,
          isFalse,
        );

        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(
          capturedRef.read(settingsProvider).prioritizeServerQueue,
          isTrue,
        );
      },
    );

    testWidgets(
      'Upload dialog on Onzoku removes "Your upload library" option and hides destination selector for single library',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService();
        addTearDown(fakePlayer.dispose);
        const onzokuServer = ServerConfig(
          id: 'srv-onzoku',
          name: 'Onzoku',
          baseUrl: 'http://127.0.0.1:4533',
          authMode: AuthMode.apiKey,
          credential: 'test-key',
          isActive: true,
          extensions: [OpenSubsonicExtension(name: 'onzoku', versions: [1])],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              playerServiceProvider.overrideWithValue(fakePlayer),
              activeServerProvider.overrideWithValue(onzokuServer),
              subsonicClientProvider.overrideWithValue(null),
              musicFoldersProvider.overrideWith(
                (ref) async => const [MusicFolder(id: '1', name: 'Music')],
              ),
            ],
            child: MaterialApp(
              theme: buildAppTheme(AppThemeMode.dark, AppAccent.teal),
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => ElevatedButton(
                    onPressed: () => unawaited(showUploadDialog(context, ref)),
                    child: const Text('Open Upload'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open Upload'));
        await tester.pumpAndSettle();

        expect(find.text('Your upload library'), findsNothing);
        expect(find.text('Upload destination'), findsNothing);
      },
    );
  });
}
