import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/api/subsonic_client.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/crossfade_engine.dart';
import 'package:kikite/core/audio/equalizer.dart';
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';

import '../helpers/fake_player_service.dart';

Track _track(String id, {int durationSec = 180}) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: 'Album',
  duration: durationSec,
);

ServerConfig _server() => const ServerConfig(
  id: 'srv-1',
  name: 'Local',
  baseUrl: 'http://localhost:4533',
  username: 'alice',
  credential: 'secret',
  authMode: AuthMode.token,
);

PlaybackController _makeController(FakePlayerService fake) =>
    PlaybackController(
      player: fake,
      getServer: _server,
      getClient: () => null,
      getQualityPreset: () => AudioQualityPreset.max,
      getReplayGainMode: () => ReplayGainMode.off,
      getGaplessEnabled: () => true,
    );

void main() {
  group('EqualizerConfig & EqualizerPresets', () {
    test('defines standard 10-band ISO frequencies', () {
      expect(
        kEqualizerBandFrequenciesHz,
        const [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000],
      );
      expect(kEqualizerBandFrequenciesHz.length, kEqualizerBandCount);
      expect(kEqualizerBandLabels.length, kEqualizerBandCount);
    });

    test('built-in presets are all 10 bands within -12..12 dB', () {
      expect(
        EqualizerPresets.names,
        containsAll(const [
          'Flat',
          'Bass Boost',
          'Vocal',
          'Electronic',
          'Rock',
          'Acoustic',
          'Late Night',
        ]),
      );
      for (final entry in EqualizerPresets.presets.entries) {
        expect(
          entry.value.length,
          kEqualizerBandCount,
          reason: 'Preset ${entry.key} must have 10 bands',
        );
        for (final g in entry.value) {
          expect(g, inInclusiveRange(kEqualizerMinGainDb, kEqualizerMaxGainDb));
        }
      }
    });

    test('clamps out-of-range, non-finite, short, and long band lists', () {
      final clamped = EqualizerConfig(
        enabled: true,
        presetName: EqualizerPresets.custom,
        bandGainsDb: [
          25.0,
          -18.5,
          double.nan,
          double.infinity,
          double.negativeInfinity,
          3.5,
        ],
      );
      expect(clamped.bandGainsDb, const [
        12.0,
        -12.0,
        0.0,
        0.0,
        0.0,
        3.5,
        0.0,
        0.0,
        0.0,
        0.0,
      ]);

      final truncated = EqualizerConfig(
        enabled: true,
        bandGainsDb: List<double>.generate(15, (i) => i.toDouble()),
      );
      expect(truncated.bandGainsDb.length, 10);
      expect(truncated.bandGainsDb.last, 9.0);
    });

    test('withBandGain updates single band, clamps, and switches to Custom', () {
      final base = EqualizerConfig.fromPreset(EqualizerPresets.rock);
      final edited = base.withBandGain(0, 20.0).withBandGain(9, -15.0);

      expect(edited.presetName, EqualizerPresets.custom);
      expect(edited.bandGainsDb[0], 12.0);
      expect(edited.bandGainsDb[9], -12.0);
      expect(edited.bandGainsDb[1], base.bandGainsDb[1]);
    });

    test('JSON round-trip and equality/hashCode', () {
      final original = EqualizerConfig.fromPreset(
        EqualizerPresets.electronic,
        enabled: true,
      );
      final encoded = original.toJson();
      final decoded = EqualizerConfig.fromJson(encoded);

      expect(decoded, original);
      expect(decoded.hashCode, original.hashCode);
      expect(decoded.copyWith(enabled: false), isNot(original));
    });

    test('fromJson handles malformed or missing fields gracefully', () {
      final decoded = EqualizerConfig.fromJson(const <String, dynamic>{
        'enabled': 'yes',
        'presetName': '',
        'bandGainsDb': ['4.5', -99, null],
      });
      expect(decoded.enabled, isFalse);
      expect(decoded.presetName, EqualizerPresets.flat);
      expect(decoded.bandGainsDb[0], 4.5);
      expect(decoded.bandGainsDb[1], -12.0);
      expect(decoded.bandGainsDb[2], 0.0);
      expect(decoded.bandGainsDb.length, 10);
    });

    test('buildMpvEqualizerFilters returns empty when disabled or flat', () {
      final disabledBass = EqualizerConfig.fromPreset(
        EqualizerPresets.bassBoost,
        enabled: false,
      );
      expect(buildMpvEqualizerFilters(disabledBass), isEmpty);

      final flatEnabled = const EqualizerConfig.flat(enabled: true);
      expect(buildMpvEqualizerFilters(flatEnabled), isEmpty);

      final nearZero = EqualizerConfig(
        enabled: true,
        bandGainsDb: const [0.02, -0.04, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
      );
      expect(buildMpvEqualizerFilters(nearZero), isEmpty);
    });

    test('buildMpvEqualizerFilters skips 0 dB bands and formats lavfi entries', () {
      final config = EqualizerConfig(
        enabled: true,
        presetName: EqualizerPresets.custom,
        bandGainsDb: const [4.0, 0.0, -2.5, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, -6.0],
      );
      final filters = buildMpvEqualizerFilters(config);
      expect(filters, const [
        'lavfi=[equalizer=f=32:width_type=o:width=1:g=4.0]',
        'lavfi=[equalizer=f=125:width_type=o:width=1:g=-2.5]',
        'lavfi=[equalizer=f=1000:width_type=o:width=1:g=1.0]',
        'lavfi=[equalizer=f=16000:width_type=o:width=1:g=-6.0]',
      ]);
    });

    test('buildMpvAudioFilterChain preserves visualizer and EQ independently', () {
      const viz = '@astats:lavfi=[astats=metadata=1:reset=1:length=0.04]';
      final eqOn = EqualizerConfig(
        enabled: true,
        bandGainsDb: const [3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
      );
      const eqOff = EqualizerConfig.flat(enabled: false);

      expect(
        buildMpvAudioFilterChain(equalizer: eqOn, visualizerFilter: viz),
        'lavfi=[equalizer=f=32:width_type=o:width=1:g=3.0],$viz',
      );
      expect(
        buildMpvAudioFilterChain(equalizer: eqOn, visualizerFilter: null),
        'lavfi=[equalizer=f=32:width_type=o:width=1:g=3.0]',
      );
      expect(
        buildMpvAudioFilterChain(equalizer: eqOff, visualizerFilter: viz),
        viz,
      );
      expect(
        buildMpvAudioFilterChain(equalizer: eqOff, visualizerFilter: null),
        '',
      );
    });
  });

  group('CrossfadeEngine', () {
    test('returns 1.0 with zero overhead when disabled (0s)', () {
      final engine = CrossfadeEngine();
      expect(engine.crossfadeSeconds, 0);
      expect(engine.isEnabled, isFalse);

      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 179),
          duration: const Duration(seconds: 180),
        ),
        1.0,
      );
      expect(engine.onTrackAutoAdvanced(), 1.0);
    });

    test('clamps crossfadeSeconds to 0..12', () {
      final engine = CrossfadeEngine(crossfadeSeconds: 99);
      expect(engine.crossfadeSeconds, 12);

      engine.setCrossfadeSeconds(-5);
      expect(engine.crossfadeSeconds, 0);
      expect(engine.isEnabled, isFalse);
    });

    test('computes smooth equal-power cosine fade-out near track end', () {
      final engine = CrossfadeEngine(crossfadeSeconds: 6);
      const dur = Duration(seconds: 120);

      // Well before fade window
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 100),
          duration: dur,
        ),
        1.0,
      );
      expect(engine.isFadingOut, isFalse);

      // Start of fade window (114s)
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 114),
          duration: dur,
        ),
        closeTo(1.0, 1e-6),
      );
      expect(engine.isFadingOut, isTrue);

      // Midpoint of fade window (117s) -> cos(pi/4) = sqrt(2)/2
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 117),
          duration: dur,
        ),
        closeTo(math.sqrt1_2, 1e-6),
      );

      // End of track (120s) -> 0.0
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 120),
          duration: dur,
        ),
        closeTo(0.0, 1e-6),
      );
    });

    test('transitions smoothly into sine fade-in on auto-advance', () {
      final engine = CrossfadeEngine(crossfadeSeconds: 4);
      const dur = Duration(seconds: 100);

      // Enter fade-out near end of track 1
      final tail = engine.computeMultiplier(
        position: const Duration(seconds: 98),
        duration: dur,
      );
      expect(tail, closeTo(math.sqrt1_2, 1e-6));
      expect(engine.isFadingOut, isTrue);

      // Auto-advance to track 2
      expect(engine.onTrackAutoAdvanced(), 0.0);
      expect(engine.isFadingIn, isTrue);
      expect(engine.isFadingOut, isFalse);

      // Position 0s -> 0.0
      expect(
        engine.computeMultiplier(position: Duration.zero, duration: dur),
        closeTo(0.0, 1e-6),
      );

      // Midpoint 2s -> sin(pi/4) = sqrt(2)/2
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 2),
          duration: dur,
        ),
        closeTo(math.sqrt1_2, 1e-6),
      );

      // Past fade-in window (4s) -> 1.0 and fade-in completes
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 4),
          duration: dur,
        ),
        1.0,
      );
      expect(engine.isFadingIn, isFalse);
    });

    test('caps fade window to half duration on short tracks', () {
      final engine = CrossfadeEngine(crossfadeSeconds: 10);
      // 8s track -> effective fade is 4s (fade-out starts at 4s)
      const shortDur = Duration(seconds: 8);

      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 3),
          duration: shortDur,
        ),
        1.0,
      );
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 6),
          duration: shortDur,
        ),
        closeTo(math.sqrt1_2, 1e-6),
      );

      // Ultra-short (< 1s) track skips crossfade completely
      expect(
        engine.computeMultiplier(
          position: const Duration(milliseconds: 500),
          duration: const Duration(milliseconds: 800),
        ),
        1.0,
      );
    });

    test('respects allowFadeOut=false and resets cleanly', () {
      final engine = CrossfadeEngine(crossfadeSeconds: 5);
      const dur = Duration(seconds: 60);

      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 58),
          duration: dur,
          allowFadeOut: false,
        ),
        1.0,
      );
      expect(engine.isFadingOut, isFalse);

      // Trigger fade-out then manually reset
      engine.computeMultiplier(
        position: const Duration(seconds: 58),
        duration: dur,
        allowFadeOut: true,
      );
      expect(engine.isFadingOut, isTrue);
      expect(engine.reset(), 1.0);
      expect(engine.isFadingOut, isFalse);
      expect(engine.isFadingIn, isFalse);
      expect(engine.currentMultiplier, 1.0);
    });

    test('ignores stale near-end position ticks after onTrackAutoAdvanced', () {
      final engine = CrossfadeEngine(crossfadeSeconds: 6);
      const dur = Duration(seconds: 180);

      // Fade out near end of track 1, then auto-advance to track 2.
      engine.computeMultiplier(
        position: const Duration(seconds: 179),
        duration: dur,
      );
      expect(engine.onTrackAutoAdvanced(), 0.0);
      expect(engine.isFadingIn, isTrue);

      // Stale near-end position tick from track 1 must NOT cancel fade-in
      // and must NOT fall through to fade-out.
      expect(
        engine.computeMultiplier(
          position: const Duration(milliseconds: 179800),
          duration: dur,
        ),
        0.0,
      );
      expect(engine.isFadingIn, isTrue);
      expect(engine.isFadingOut, isFalse);

      // Once track 2 starts near 0, fade-in ramps smoothly.
      expect(
        engine.computeMultiplier(
          position: const Duration(milliseconds: 500),
          duration: dur,
        ),
        closeTo(CrossfadeEngine.fadeInCurve(500 / 6000), 1e-6),
      );
      expect(engine.isFadingIn, isTrue);

      // Midpoint 3s -> sin(pi/4) = sqrt(2)/2
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 3),
          duration: dur,
        ),
        closeTo(math.sqrt1_2, 1e-6),
      );

      // Past fade-in window -> 1.0
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 6),
          duration: dur,
        ),
        1.0,
      );
      expect(engine.isFadingIn, isFalse);
    });

    test('starts fade-in on auto-advance even if fade-out was never entered', () {
      final engine = CrossfadeEngine(crossfadeSeconds: 5);
      const dur = Duration(seconds: 120);

      // Duration metadata mismatch: track ended at 110s before the 115s fade-out window.
      expect(
        engine.computeMultiplier(
          position: const Duration(seconds: 110),
          duration: dur,
        ),
        1.0,
      );
      expect(engine.isFadingOut, isFalse);

      expect(engine.onTrackAutoAdvanced(), 0.0);
      expect(engine.isFadingIn, isTrue);
      expect(
        engine.computeMultiplier(
          position: const Duration(milliseconds: 2500),
          duration: dur,
        ),
        closeTo(math.sqrt1_2, 1e-6),
      );
    });

    test('onTrackAutoAdvanced(allowFadeIn: false) resets to 1.0', () {
      final engine = CrossfadeEngine(crossfadeSeconds: 5);
      const dur = Duration(seconds: 120);

      engine.computeMultiplier(
        position: const Duration(seconds: 118),
        duration: dur,
      );
      expect(engine.isFadingOut, isTrue);

      expect(engine.onTrackAutoAdvanced(allowFadeIn: false), 1.0);
      expect(engine.isFadingIn, isFalse);
      expect(engine.isFadingOut, isFalse);
      expect(engine.currentMultiplier, 1.0);
    });

    test('desktopVolumeForCrossfade cube-root compensation yields linear amplitude', () {
      expect(MediaKitPlayerService.desktopVolumeForCrossfade(1.0, 0.0), 0.0);
      expect(MediaKitPlayerService.desktopVolumeForCrossfade(1.0, 1.0), 100.0);
      expect(MediaKitPlayerService.desktopVolumeForCrossfade(0.8, 1.0), 80.0);

      for (final cf in [0.05, 0.25, 0.5, math.sqrt1_2, 0.9]) {
        final mpvVol = MediaKitPlayerService.desktopVolumeForCrossfade(1.0, cf);
        final effectiveAmp = math.pow(mpvVol / 100.0, 3).toDouble();
        expect(effectiveAmp, closeTo(cf, 1e-6));

        final mpvVolHalf =
            MediaKitPlayerService.desktopVolumeForCrossfade(0.5, cf);
        final effectiveAmpHalf = math.pow(mpvVolHalf / 100.0, 3).toDouble();
        expect(effectiveAmpHalf, closeTo(math.pow(0.5, 3) * cf, 1e-6));
      }
    });
  });

  group('PlaybackController audio device, EQ, and crossfade wiring', () {
    test('exposes audio devices, selection, and equalizer settings', () async {
      final fake = FakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      final emitted = <List<AudioOutputDevice>>[];
      final sub = ctrl.audioDevicesStream.listen(emitted.add);
      addTearDown(sub.cancel);

      const devices = [
        AudioOutputDevice.auto,
        AudioOutputDevice(id: 'alsa/usb-dac', description: 'USB DAC'),
      ];
      fake.simulateAudioDevices(devices);
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.audioDevices, devices);
      expect(emitted.last, devices);
      expect(ctrl.selectedAudioDeviceId, 'auto');

      await ctrl.setAudioDevice('alsa/usb-dac');
      expect(ctrl.selectedAudioDeviceId, 'alsa/usb-dac');

      final eq = EqualizerConfig.fromPreset(
        EqualizerPresets.vocal,
        enabled: true,
      );
      await ctrl.setEqualizer(eq);
      expect(ctrl.equalizerConfig, eq);
      expect(fake.equalizerConfig, eq);
    });

    test('ramps crossfade down on track end, fades in on auto-advance, and resets on manual seek/skip', () async {
      final fake = FakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.setCrossfadeSeconds(6);
      expect(ctrl.crossfadeSeconds, 6);

      await ctrl.playTracks([
        _track('t1', durationSec: 100),
        _track('t2', durationSec: 100),
      ]);
      await Future<void>.delayed(Duration.zero);

      // Mid-track: multiplier remains 1.0
      fake.simulatePosition(const Duration(seconds: 50));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, 1.0);

      // Halfway through 6s fade-out (97s of 100s)
      fake.simulatePosition(const Duration(seconds: 97));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, closeTo(math.sqrt1_2, 0.01));

      // Auto-advance to track 2 starts fade-in from 0.0
      fake.simulateAutoAdvance(1);
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, closeTo(0.0, 0.01));

      // Halfway through 6s fade-in (3s of 100s)
      fake.simulatePosition(const Duration(seconds: 3));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, closeTo(math.sqrt1_2, 0.01));

      // Manual seek during fade-in resets multiplier to 1.0 immediately
      await ctrl.seek(const Duration(seconds: 20));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, 1.0);

      // Last track with RepeatMode.off does not fade out at end
      fake.simulatePosition(const Duration(seconds: 98));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, 1.0);
    });

    test('disabling crossfade mid-ramp immediately restores multiplier to 1.0', () async {
      final fake = FakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.setCrossfadeSeconds(8);
      await ctrl.playTracks([
        _track('t1', durationSec: 100),
        _track('t2', durationSec: 100),
      ]);
      await Future<void>.delayed(Duration.zero);

      fake.simulatePosition(const Duration(seconds: 96));
      await Future<void>.delayed(Duration.zero);
      expect(fake.crossfadeMultiplier, closeTo(math.sqrt1_2, 0.01));

      await ctrl.setCrossfadeSeconds(0);
      expect(ctrl.crossfadeSeconds, 0);
      expect(fake.crossfadeMultiplier, 1.0);
    });

    test('effectiveFadeMsFor caps at half duration and computeDualDeckGains preserves equal-power energy', () {
      expect(CrossfadeEngine.effectiveFadeMsFor(0, const Duration(seconds: 60)), 0);
      expect(CrossfadeEngine.effectiveFadeMsFor(6, const Duration(milliseconds: 800)), 0);
      expect(CrossfadeEngine.effectiveFadeMsFor(8, const Duration(seconds: 10)), 5000);
      expect(CrossfadeEngine.effectiveFadeMsFor(6, const Duration(seconds: 120)), 6000);

      final start = CrossfadeEngine.computeDualDeckGains(0.0);
      expect(start.outgoing, closeTo(1.0, 1e-6));
      expect(start.incoming, closeTo(0.0, 1e-6));

      final mid = CrossfadeEngine.computeDualDeckGains(0.5);
      expect(mid.outgoing, closeTo(math.sqrt1_2, 1e-6));
      expect(mid.incoming, closeTo(math.sqrt1_2, 1e-6));
      expect(mid.outgoing * mid.outgoing + mid.incoming * mid.incoming, closeTo(1.0, 1e-6));

      final end = CrossfadeEngine.computeDualDeckGains(1.0);
      expect(end.outgoing, closeTo(0.0, 1e-6));
      expect(end.incoming, closeTo(1.0, 1e-6));
    });

    test('orchestrates dual-deck crossfade pre-open, overlapping equal-power ramp, swap, and cancel', () async {
      final fake = _DualDeckFakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.setCrossfadeSeconds(6);
      await ctrl.playTracks([
        _track('t1', durationSec: 100),
        _track('t2', durationSec: 100),
      ]);
      await Future<void>.delayed(Duration.zero);

      // Before pre-open lead window (94s - 5s = 89s): standby not opened yet.
      fake.simulatePosition(const Duration(seconds: 80));
      await Future<void>.delayed(Duration.zero);
      expect(fake.prepareCalls, 0);

      // Within 5s pre-open window (90s): prepares standby for index 1.
      fake.simulatePosition(const Duration(seconds: 90));
      await Future<void>.delayed(Duration.zero);
      expect(fake.prepareCalls, 1);
      expect(fake.preparedIndex, 1);

      // Enter fade window (97s = midpoint of 94..100s): starts overlapping decks with equal-power gains.
      fake.simulatePosition(const Duration(seconds: 97));
      await Future<void>.delayed(Duration.zero);
      expect(fake.startOverlapCalls, 1);
      expect(fake.lastOutgoingGain, closeTo(math.sqrt1_2, 0.02));
      expect(fake.lastIncomingGain, closeTo(math.sqrt1_2, 0.02));

      // Reach end of overlap (100s): commits swap, advances queue to track 2 cleanly at Deck B pos.
      fake.standbyPosition = const Duration(seconds: 6);
      fake.simulatePosition(const Duration(seconds: 100));
      await Future<void>.delayed(Duration.zero);
      expect(fake.commitSwapCalls, 1);
      expect(ctrl.state.queue.currentIndex, 1);
      expect(ctrl.state.currentTrack?.id, 't2');
      expect(ctrl.state.position, const Duration(seconds: 6));

      // Cancels prepared standby when seeking cleanly.
      await ctrl.playTracks([
        _track('t1', durationSec: 100),
        _track('t2', durationSec: 100),
      ]);
      await Future<void>.delayed(Duration.zero);
      fake.simulatePosition(const Duration(seconds: 90));
      await Future<void>.delayed(Duration.zero);
      expect(fake.prepareCalls, 2);

      await ctrl.seek(const Duration(seconds: 10));
      await Future<void>.delayed(Duration.zero);
      expect(fake.cancelCalls, greaterThanOrEqualTo(1));
    });
  });

  group('PlaybackController offline scrobble queue', () {
    test('queues failed or offline submissions and flushes FIFO on connectivity restore and API activity', () async {
      final fake = FakePlayerService();
      var offline = true;
      var serverFailing = false;
      final sentScrobbles = <({String id, bool submission, int? timeMs})>[];
      final dbRows = <PendingScrobbleEntry>[];
      var nextRowId = 1;

      final client = SubsonicClient(
        _server(),
        httpClient: MockClient((req) async {
          if (req.url.path.endsWith('/rest/scrobble.view')) {
            if (serverFailing) {
              return http.Response('upstream error', 500);
            }
            sentScrobbles.add((
              id: req.url.queryParameters['id'] ?? '',
              submission: req.url.queryParameters['submission'] == 'true',
              timeMs: int.tryParse(req.url.queryParameters['time'] ?? ''),
            ));
            return http.Response(
              jsonEncode({
                'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'subsonic-response': {'status': 'ok', 'version': '1.16.1'},
            }),
            200,
          );
        }),
      );
      addTearDown(client.close);

      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => client,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        isOffline: () => offline,
        enqueuePendingScrobble: ({
          required String serverId,
          required String trackId,
          required int timestampMs,
          required bool submission,
        }) async {
          dbRows.add(
            PendingScrobbleEntry(
              id: nextRowId++,
              serverId: serverId,
              trackId: trackId,
              timestampMs: timestampMs,
              submission: submission,
            ),
          );
        },
        loadPendingScrobbles: (serverId) async =>
            dbRows.where((e) => e.serverId == serverId).toList(growable: false),
        deletePendingScrobble: (id) async {
          dbRows.removeWhere((e) => e.id == id);
        },
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('tr-off-1', durationSec: 20)]);
      await Future<void>.delayed(Duration.zero);

      // Step through track while offline: nowPlaying skipped (not queued), submission queued at >=10s.
      for (var s = 1; s <= 12; s++) {
        fake.simulatePosition(Duration(seconds: s));
        await Future<void>.delayed(Duration.zero);
      }
      expect(sentScrobbles, isEmpty);
      expect(dbRows.length, 1);
      expect(dbRows.single.trackId, 'tr-off-1');
      expect(dbRows.single.submission, isTrue);

      // Also verify online server HTTP 500 failure queues submission instead of dropping it.
      offline = false;
      serverFailing = true;
      await ctrl.playTracks([_track('tr-fail-2', durationSec: 20)]);
      await Future<void>.delayed(Duration.zero);
      for (var s = 1; s <= 12; s++) {
        fake.simulatePosition(Duration(seconds: s));
        await Future<void>.delayed(Duration.zero);
      }
      expect(dbRows.length, 2);
      expect(dbRows.map((e) => e.trackId).toList(), ['tr-off-1', 'tr-fail-2']);

      // Server recovers -> notifyApiActivity flushes both entries FIFO and clears queue.
      serverFailing = false;
      final flushed = await ctrl.notifyApiActivity();
      expect(flushed, 2);
      expect(dbRows, isEmpty);
      expect(
        sentScrobbles.where((s) => s.submission).map((s) => s.id).toList(),
        ['tr-off-1', 'tr-fail-2'],
      );
      // Duplicate call once empty is an immediate 0.
      expect(await ctrl.flushPendingScrobbles(), 0);
    });
  });
}

class _DualDeckFakePlayerService extends FakePlayerService {
  int prepareCalls = 0;
  int startOverlapCalls = 0;
  int commitSwapCalls = 0;
  int cancelCalls = 0;
  int preparedIndex = -1;
  double lastOutgoingGain = 1.0;
  double lastIncomingGain = 0.0;
  Duration standbyPosition = Duration.zero;
  List<PlaybackTrackSource> _standbySources = const [];

  @override
  bool get supportsDualDeckCrossfade => true;

  @override
  Future<bool> prepareCrossfadeDeck(
    List<PlaybackTrackSource> sources, {
    required int nextIndex,
  }) async {
    prepareCalls++;
    preparedIndex = nextIndex;
    _standbySources = sources;
    return true;
  }

  @override
  Future<bool> startCrossfadeOverlap({
    double outgoingMultiplier = 1.0,
    double incomingMultiplier = 0.0,
  }) async {
    startOverlapCalls++;
    lastOutgoingGain = outgoingMultiplier;
    lastIncomingGain = incomingMultiplier;
    return true;
  }

  @override
  Future<void> setDualDeckCrossfadeMultipliers({
    required double outgoingMultiplier,
    required double incomingMultiplier,
  }) async {
    lastOutgoingGain = outgoingMultiplier;
    lastIncomingGain = incomingMultiplier;
  }

  @override
  Future<bool> commitCrossfadeSwap() async {
    commitSwapCalls++;
    if (_standbySources.isNotEmpty) {
      sources
        ..clear()
        ..addAll(_standbySources);
      await jumpToIndex(preparedIndex, play: true);
      await seek(standbyPosition);
    }
    return true;
  }

  @override
  Future<void> cancelCrossfadeDeck({double crossfadeMultiplier = 1.0}) async {
    cancelCalls++;
    await setCrossfadeMultiplier(crossfadeMultiplier);
  }
}
