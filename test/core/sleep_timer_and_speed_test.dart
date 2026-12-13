import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/features/search/command_palette.dart';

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
  group('SleepTimerState & formatting', () {
    test('formats off, endOfTrack, mm:ss, and h:mm:ss cleanly', () {
      const off = SleepTimerState.off();
      expect(off.isActive, isFalse);
      expect(off.endOfTrack, isFalse);
      expect(off.formattedRemaining, '');

      const eot = SleepTimerState.endOfTrack();
      expect(eot.isActive, isTrue);
      expect(eot.endOfTrack, isTrue);
      expect(eot.formattedRemaining, 'End of track');

      const timed = SleepTimerState(
        mode: SleepTimerMode.timed,
        remaining: Duration(minutes: 24, seconds: 12),
      );
      expect(timed.isActive, isTrue);
      expect(timed.endOfTrack, isFalse);
      expect(timed.formattedRemaining, '24:12');

      const overHour = SleepTimerState(
        mode: SleepTimerMode.timed,
        remaining: Duration(hours: 1, minutes: 5, seconds: 3),
      );
      expect(overHour.formattedRemaining, '1:05:03');
    });

    test('computes smooth 5-second equal-power fade-out curve', () {
      // Outside 5s fade window -> 1.0
      expect(
        SleepTimer.computeFadeMultiplier(
          remaining: const Duration(seconds: 30),
        ),
        1.0,
      );
      expect(
        SleepTimer.computeFadeMultiplier(
          remaining: const Duration(seconds: 5),
        ),
        closeTo(1.0, 1e-6),
      );

      // Midpoint (2.5s) -> sin(pi/4) = sqrt(2)/2
      expect(
        SleepTimer.computeFadeMultiplier(
          remaining: const Duration(milliseconds: 2500),
        ),
        closeTo(math.sqrt1_2, 1e-6),
      );

      // Monotonically decreasing near 0
      final at1s = SleepTimer.computeFadeMultiplier(
        remaining: const Duration(seconds: 1),
      );
      final at3s = SleepTimer.computeFadeMultiplier(
        remaining: const Duration(seconds: 3),
      );
      expect(at1s, greaterThan(0.0));
      expect(at1s, lessThan(at3s));
      expect(at3s, lessThan(1.0));

      // Expired -> 0.0
      expect(
        SleepTimer.computeFadeMultiplier(remaining: Duration.zero),
        0.0,
      );
      expect(
        SleepTimer.computeFadeMultiplier(
          remaining: const Duration(milliseconds: -50),
        ),
        0.0,
      );
    });

    test('caps fade window to totalDuration when timer is shorter than 5s', () {
      const total = Duration(seconds: 2);
      expect(
        SleepTimer.computeFadeMultiplier(
          remaining: const Duration(seconds: 2),
          totalDuration: total,
        ),
        closeTo(1.0, 1e-6),
      );
      expect(
        SleepTimer.computeFadeMultiplier(
          remaining: const Duration(seconds: 1),
          totalDuration: total,
        ),
        closeTo(math.sqrt1_2, 1e-6),
      );
    });
  });

  group('SleepTimer countdown & cancellation', () {
    test('counts down, emits fade curve, and triggers onExpired', () async {
      var now = DateTime(2026, 1, 1, 22, 0, 0);
      final states = <SleepTimerState>[];
      final fades = <double>[];
      var expiredCount = 0;

      final timer = SleepTimer(
        fadeDuration: const Duration(seconds: 5),
        tickInterval: const Duration(milliseconds: 10),
        clock: () => now,
        onStateChanged: states.add,
        onFadeMultiplierChanged: fades.add,
        onExpired: () => expiredCount++,
      );
      addTearDown(timer.dispose);

      timer.startDuration(const Duration(seconds: 8));
      expect(timer.state.isActive, isTrue);
      expect(timer.state.formattedRemaining, '0:08');
      expect(fades.last, 1.0);

      // Advance 2s (6s remaining -> still outside 5s fade window)
      now = now.add(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(timer.state.formattedRemaining, '0:06');
      expect(fades.last, 1.0);

      // Advance 3.5s (2.5s remaining -> midpoint of 5s fade window)
      now = now.add(const Duration(milliseconds: 3500));
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(timer.state.isFading, isTrue);
      expect(fades.last, closeTo(math.sqrt1_2, 0.02));

      // Advance past expiry
      now = now.add(const Duration(seconds: 3));
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(expiredCount, 1);
      expect(timer.state.isActive, isFalse);
      expect(timer.state.mode, SleepTimerMode.off);
      expect(fades.last, 0.0);
    });

    test('cancel restores fade multiplier to 1.0 and prevents expiry', () async {
      var now = DateTime(2026, 1, 1, 22, 0, 0);
      final fades = <double>[];
      var expiredCount = 0;

      final timer = SleepTimer(
        fadeDuration: const Duration(seconds: 5),
        tickInterval: const Duration(milliseconds: 10),
        clock: () => now,
        onFadeMultiplierChanged: fades.add,
        onExpired: () => expiredCount++,
      );
      addTearDown(timer.dispose);

      timer.startDuration(const Duration(seconds: 4));
      now = now.add(const Duration(seconds: 2));
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(fades.last, closeTo(math.sqrt1_2, 0.02));

      timer.cancel();
      expect(timer.state.isActive, isFalse);
      expect(fades.last, 1.0);

      // Advancing past original deadline must not trigger expiry.
      now = now.add(const Duration(seconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(expiredCount, 0);
    });
  });

  group('PlaybackController sleep timer & playback speed', () {
    test('timed sleep timer fades volume down, pauses, and resets multiplier to 1.0', () async {
      final fake = FakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('t1'), _track('t2')]);
      expect(ctrl.state.playing, isTrue);

      ctrl.setSleepTimer(const Duration(milliseconds: 350));
      expect(ctrl.state.sleepTimer.isActive, isTrue);

      // Wait for countdown + fade + expiry
      await Future<void>.delayed(const Duration(milliseconds: 550));

      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.sleepTimer.isActive, isFalse);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.off);
      // Must have faded down below 1.0 during the fade window...
      expect(fake.crossfadeHistory.any((m) => m < 0.9), isTrue);
      // ...and restored cleanly to 1.0 after pausing.
      expect(fake.crossfadeMultiplier, 1.0);
    });

    test('cancelSleepTimer mid-fade restores multiplier to 1.0 and keeps playing', () async {
      final fake = FakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('t1')]);
      ctrl.setSleepTimer(const Duration(milliseconds: 450));
      await Future<void>.delayed(const Duration(milliseconds: 220));
      expect(fake.crossfadeMultiplier, lessThan(1.0));

      ctrl.cancelSleepTimer();
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.sleepTimer.isActive, isFalse);
      expect(fake.crossfadeMultiplier, 1.0);

      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(ctrl.state.playing, isTrue);
    });

    test('end-of-track sleep pauses cleanly on completion without advancing', () async {
      final fake = FakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('t1'), _track('t2')]);
      expect(ctrl.state.playing, isTrue);

      ctrl.setSleepEndOfTrack();
      expect(ctrl.state.sleepTimer.isActive, isTrue);
      expect(ctrl.state.sleepTimer.endOfTrack, isTrue);
      expect(ctrl.state.sleepTimer.formattedRemaining, 'End of track');

      fake.simulateCompleted(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.sleepTimer.isActive, isFalse);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.off);
      expect(fake.crossfadeMultiplier, 1.0);
    });

    test('end-of-track sleep pauses on engine auto-advance to next track', () async {
      final fake = FakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('t1'), _track('t2')]);
      ctrl.setSleepEndOfTrack();

      fake.simulateAutoAdvance(1);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.off);
    });

    test('playback speed clamps to 0.5..2.0, notifies state, and persists across tracks', () async {
      final fake = FakePlayerService();
      final ctrl = _makeController(fake);
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      final emittedSpeeds = <double>[];
      final sub = ctrl.stream.listen((s) => emittedSpeeds.add(s.playbackSpeed));
      addTearDown(sub.cancel);

      expect(ctrl.playbackSpeed, 1.0);
      expect(ctrl.state.playbackSpeed, 1.0);

      await ctrl.setPlaybackSpeed(1.5);
      expect(ctrl.playbackSpeed, 1.5);
      expect(ctrl.state.playbackSpeed, 1.5);
      expect(fake.playbackSpeed, 1.5);

      // Clamping below minimum
      await ctrl.setPlaybackSpeed(0.1);
      expect(ctrl.playbackSpeed, 0.5);
      expect(fake.playbackSpeed, 0.5);

      // Clamping above maximum
      await ctrl.setPlaybackSpeed(3.5);
      expect(ctrl.playbackSpeed, 2.0);
      expect(fake.playbackSpeed, 2.0);

      // Non-finite falls back to 1.0
      await ctrl.setPlaybackSpeed(double.nan);
      expect(ctrl.playbackSpeed, 1.0);
      expect(fake.playbackSpeed, 1.0);

      await ctrl.setPlaybackSpeed(1.25);
      expect(emittedSpeeds, containsAllInOrder([1.5, 0.5, 2.0, 1.0, 1.25]));

      // Starting a new track preserves the active playback speed.
      fake.playbackSpeedHistory.clear();
      await ctrl.playTracks([_track('t1'), _track('t2')]);
      expect(ctrl.playbackSpeed, 1.25);
      expect(fake.playbackSpeed, 1.25);
      expect(fake.playbackSpeedHistory, contains(1.25));
    });
  });

  group('Command Palette fuzzy matching', () {
    test('ranks exact/prefix/substring/subsequence matches properly', () {
      expect(fuzzyMatchScore('play', 'Play / Pause'), greaterThan(0));
      expect(fuzzyMatchScore('slp', 'Sleep Timer (30m)'), greaterThan(0));
      expect(fuzzyMatchScore('xyz', 'Sleep Timer (30m)'), 0);
      expect(
        fuzzyMatchScore('home', 'Go to Home'),
        greaterThan(fuzzyMatchScore('ghm', 'Go to Home')),
      );
    });
  });
}
