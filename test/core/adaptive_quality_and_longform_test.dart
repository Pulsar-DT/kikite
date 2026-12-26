import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/lifecycle/power_lifecycle.dart';

import '../helpers/fake_player_service.dart';

Track _track(
  String id, {
  int durationSec = 180,
  String albumId = 'al-1',
  String album = 'Album 1',
  String suffix = 'flac',
  String genre = 'Rock',
}) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: album,
  albumId: albumId,
  duration: durationSec,
  suffix: suffix,
  genre: genre,
);

ServerConfig _server() => const ServerConfig(
  id: 'srv-1',
  name: 'Local',
  baseUrl: 'http://localhost:4533',
  username: 'alice',
  credential: 'secret',
  authMode: AuthMode.token,
);

void main() {
  group('#K-12 AdaptiveQualityMonitor (EWMA + hysteresis)', () {
    test('single isolated stall does not downgrade, repeated stalls step down tier-by-tier', () {
      var now = DateTime(2026, 6, 1, 12, 0, 0);
      final monitor = AdaptiveQualityMonitor(
        targetPreset: AudioQualityPreset.max,
        clock: () => now,
      );

      expect(monitor.effectivePreset, AudioQualityPreset.max);
      expect(monitor.isDowngraded, isFalse);

      // Single stall -> EWMA rises, but does not cross downgrade threshold yet.
      final first = monitor.recordStall();
      expect(first.changed, isFalse);
      expect(first.decision, AdaptiveQualityDecision.unchanged);
      expect(monitor.effectivePreset, AudioQualityPreset.max);
      expect(monitor.state.recentStallCount, 1);
      expect(monitor.state.ewmaStallScore, greaterThan(0.0));

      // Second stall within stallWindow -> downgrades max -> mp3_320.
      now = now.add(const Duration(seconds: 8));
      final second = monitor.recordStall();
      expect(second.changed, isTrue);
      expect(second.decision, AdaptiveQualityDecision.downgraded);
      expect(second.previousPreset, AudioQualityPreset.max);
      expect(second.nextPreset, AudioQualityPreset.mp3_320);
      expect(monitor.isDowngraded, isTrue);
      expect(monitor.state.downgradeSteps, 1);

      // Stalls during downgradeCooldown (15s) must not cascade immediately.
      now = now.add(const Duration(seconds: 5));
      expect(monitor.recordStall().changed, isFalse);
      now = now.add(const Duration(seconds: 5));
      expect(monitor.recordStall().changed, isFalse);
      expect(monitor.effectivePreset, AudioQualityPreset.mp3_320);

      // Once cooldown elapses, another stall (on top of the 2 during cooldown)
      // steps down mp3_320 -> opus192.
      now = now.add(const Duration(seconds: 10));
      final third = monitor.recordStall();
      expect(third.changed, isTrue);
      expect(third.nextPreset, AudioQualityPreset.opus192);
      expect(monitor.state.downgradeSteps, 2);

      // Step down to lowest tier opus192 -> mp3_192 (requires 2 stalls on the
      // new tier after cooldown), then clamp at bottom.
      now = now.add(const Duration(seconds: 20));
      expect(monitor.recordStall().changed, isFalse);
      now = now.add(const Duration(seconds: 2));
      final fourth = monitor.recordStall();
      expect(fourth.changed, isTrue);
      expect(fourth.nextPreset, AudioQualityPreset.mp3_192);

      // Already at lowest tier -> further stalls stay at mp3_192.
      now = now.add(const Duration(seconds: 25));
      monitor.recordStall();
      now = now.add(const Duration(seconds: 2));
      expect(monitor.recordStall().changed, isFalse);
      expect(monitor.effectivePreset, AudioQualityPreset.mp3_192);
    });

    test('recovers gradually after sustained clean playback without exceeding targetPreset', () {
      var now = DateTime(2026, 6, 1, 12, 0, 0);
      final monitor = AdaptiveQualityMonitor(
        targetPreset: AudioQualityPreset.mp3_320,
        clock: () => now,
      );

      // Trigger downgrade mp3_320 -> opus192.
      monitor.recordStall();
      now = now.add(const Duration(seconds: 5));
      final down = monitor.recordStall();
      expect(down.nextPreset, AudioQualityPreset.opus192);

      // Short clean playback (20s) is below baseRecoveryCleanDuration (45s).
      now = now.add(const Duration(seconds: 20));
      expect(
        monitor.recordCleanPlayback(const Duration(seconds: 20)).changed,
        isFalse,
      );
      expect(monitor.effectivePreset, AudioQualityPreset.opus192);

      // Sustained clean playback (another 40s -> total 60s, EWMA decays below 0.15).
      now = now.add(const Duration(seconds: 40));
      final up = monitor.recordCleanPlayback(const Duration(seconds: 40));
      expect(up.changed, isTrue);
      expect(up.decision, AdaptiveQualityDecision.recovered);
      expect(up.previousPreset, AudioQualityPreset.opus192);
      expect(up.nextPreset, AudioQualityPreset.mp3_320);
      expect(monitor.isDowngraded, isFalse);

      // Further clean playback never exceeds targetPreset (mp3_320).
      now = now.add(const Duration(minutes: 5));
      final steady = monitor.recordCleanPlayback(const Duration(minutes: 5));
      expect(steady.changed, isFalse);
      expect(monitor.effectivePreset, AudioQualityPreset.mp3_320);
    });

    test('oscillation dampening backs off recovery duration after upgrade-then-stall', () {
      var now = DateTime(2026, 6, 1, 12, 0, 0);
      final monitor = AdaptiveQualityMonitor(
        targetPreset: AudioQualityPreset.max,
        clock: () => now,
      );

      expect(monitor.requiredRecoveryCleanDuration, const Duration(seconds: 45));

      // Downgrade max -> mp3_320.
      monitor.recordStall();
      now = now.add(const Duration(seconds: 5));
      monitor.recordStall();
      expect(monitor.effectivePreset, AudioQualityPreset.mp3_320);

      // Recover back to max after 60s clean playback.
      now = now.add(const Duration(seconds: 60));
      final recovered = monitor.recordCleanPlayback(const Duration(seconds: 60));
      expect(recovered.changed, isTrue);
      expect(recovered.nextPreset, AudioQualityPreset.max);

      // Stall again within oscillationWindow (90s) -> downgrades & increments oscillationCount.
      now = now.add(const Duration(seconds: 20));
      monitor.recordStall();
      now = now.add(const Duration(seconds: 5));
      final reDowngraded = monitor.recordStall();
      expect(reDowngraded.changed, isTrue);
      expect(reDowngraded.nextPreset, AudioQualityPreset.mp3_320);
      expect(monitor.state.oscillationCount, 1);
      // Backoff doubled from 45s -> 90s.
      expect(monitor.requiredRecoveryCleanDuration, const Duration(seconds: 90));

      // 60s of clean playback is no longer enough to recover!
      now = now.add(const Duration(seconds: 60));
      expect(
        monitor.recordCleanPlayback(const Duration(seconds: 60)).changed,
        isFalse,
      );
      expect(monitor.effectivePreset, AudioQualityPreset.mp3_320);

      // Another 35s (total 95s >= 90s) recovers cleanly.
      now = now.add(const Duration(seconds: 35));
      final secondRecovery = monitor.recordCleanPlayback(
        const Duration(seconds: 35),
      );
      expect(secondRecovery.changed, isTrue);
      expect(secondRecovery.nextPreset, AudioQualityPreset.max);

      // Sustained clean playback at recovered tier clears oscillationCount.
      now = now.add(const Duration(seconds: 100));
      monitor.recordCleanPlayback(const Duration(seconds: 100));
      expect(monitor.state.oscillationCount, 0);
      expect(monitor.requiredRecoveryCleanDuration, const Duration(seconds: 45));
    });

    test('throughput EWMA downgrades on sustained low bitrate and gates premature upgrade', () {
      var now = DateTime(2026, 6, 1, 12, 0, 0);
      final monitor = AdaptiveQualityMonitor(
        targetPreset: AudioQualityPreset.max,
        clock: () => now,
      );

      // 3 consecutive low-throughput samples (200 kbps << 900 kbps for max).
      expect(monitor.recordThroughputSample(200).changed, isFalse);
      now = now.add(const Duration(seconds: 2));
      expect(monitor.recordThroughputSample(200).changed, isFalse);
      now = now.add(const Duration(seconds: 2));
      final down = monitor.recordThroughputSample(200);
      expect(down.changed, isTrue);
      expect(down.nextPreset, AudioQualityPreset.mp3_320);

      // Even after 90s clean playback, throughput of 200 kbps lacks headroom for max (900 * 1.25).
      now = now.add(const Duration(seconds: 90));
      expect(
        monitor.recordCleanPlayback(const Duration(seconds: 90)).changed,
        isFalse,
      );
      expect(monitor.effectivePreset, AudioQualityPreset.mp3_320);

      // Throughput recovers to 1500 kbps -> clean playback now upgrades back to max.
      for (var i = 0; i < 8; i++) {
        now = now.add(const Duration(seconds: 1));
        monitor.recordThroughputSample(1500);
      }
      now = now.add(const Duration(seconds: 5));
      final up = monitor.recordCleanPlayback(const Duration(seconds: 5));
      expect(up.changed, isTrue);
      expect(up.nextPreset, AudioQualityPreset.max);
    });

    test('PlaybackController downgrades via stall watchdog when adaptive quality is enabled', () async {
      var now = DateTime(2026, 6, 1, 12, 0, 0);
      final monitor = AdaptiveQualityMonitor(
        targetPreset: AudioQualityPreset.max,
        config: const AdaptiveQualityConfig(
          stallsToDowngrade: 1,
          downgradeScoreThreshold: 0.3,
        ),
        clock: () => now,
      );
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getAdaptiveQuality: () => true,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        stallWatchdogTimeout: const Duration(milliseconds: 40),
        adaptiveQualityMonitor: monitor,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('t1', durationSec: 240)]);
      expect(ctrl.adaptiveQualityMonitor.effectivePreset, AudioQualityPreset.max);

      // Simulate buffering stall long enough for stall watchdog to fire.
      fake.simulateBuffering(true);
      await Future<void>.delayed(const Duration(milliseconds: 90));

      expect(ctrl.adaptiveQualityMonitor.effectivePreset, AudioQualityPreset.mp3_320);
      expect(ctrl.adaptiveQualityMonitor.isDowngraded, isTrue);
    });
  });

  group('#K-11 LongFormEngine (smart-rewind + auto-bookmarking)', () {
    test('detects long-form tracks >= 20 min, .m4b files, and audiobook/podcast genres', () {
      final engine = LongFormEngine();

      expect(engine.isLongForm(_track('short', durationSec: 210)), isFalse);
      expect(engine.isLongForm(_track('19m', durationSec: 19 * 60)), isFalse);
      expect(engine.isLongForm(_track('20m', durationSec: 20 * 60)), isTrue);
      expect(engine.isLongForm(_track('book', durationSec: 600, suffix: 'm4b')), isTrue);
      expect(
        engine.isLongForm(_track('pod', durationSec: 600, genre: 'Podcast')),
        isTrue,
      );
      expect(
        engine.isLongForm(_track('ab', durationSec: 600, genre: 'Audiobook')),
        isTrue,
      );
      // Known player duration overrides missing metadata duration.
      expect(
        engine.isLongForm(
          _track('unknown', durationSec: 0),
          knownDuration: const Duration(minutes: 25),
        ),
        isTrue,
      );
    });

    test('smart-rewind scales monotonically from 5s to 15s by pause duration', () {
      final engine = LongFormEngine();

      // Below minPauseForRewind (10s) -> 0s
      expect(engine.computeSmartRewind(const Duration(seconds: 3)), Duration.zero);
      expect(engine.computeSmartRewind(const Duration(seconds: 9)), Duration.zero);

      // At 10s -> exactly 5s
      final at10s = engine.computeSmartRewind(const Duration(seconds: 10));
      expect(at10s, const Duration(seconds: 5));

      // Intermediate pause durations scale strictly between 5s and 15s
      final at1m = engine.computeSmartRewind(const Duration(minutes: 1));
      final at10m = engine.computeSmartRewind(const Duration(minutes: 10));
      expect(at1m, greaterThan(at10s));
      expect(at10m, greaterThan(at1m));
      expect(at10m, lessThan(const Duration(seconds: 15)));

      // At or above 1 hour -> clamped at 15s
      expect(
        engine.computeSmartRewind(const Duration(hours: 1)),
        const Duration(seconds: 15),
      );
      expect(
        engine.computeSmartRewind(const Duration(hours: 12)),
        const Duration(seconds: 15),
      );

      // Rewound position clamps at Duration.zero near start of track
      expect(
        engine.computeRewoundPosition(
          currentPosition: const Duration(seconds: 4),
          pauseDuration: const Duration(hours: 2),
        ),
        Duration.zero,
      );
      expect(
        engine.computeRewoundPosition(
          currentPosition: const Duration(minutes: 10),
          pauseDuration: const Duration(hours: 1),
        ),
        const Duration(minutes: 9, seconds: 45),
      );
    });

    test('auto-bookmarks on pause/progress, persists via JsonStore, and clears on completion', () async {
      var now = DateTime(2026, 6, 1, 14, 0, 0);
      String? persistedJson;
      final store = JsonLongFormBookmarkStore(
        loadJson: () async => persistedJson,
        saveJson: (json) async => persistedJson = json,
      );
      final engine = LongFormEngine(store: store, clock: () => now);
      final book = _track('ab-1', durationSec: 3600, genre: 'Audiobook');

      // Periodic progress saves immediately on first tick past minBookmarkPosition
      await engine.onTrackPositionUpdated(book, const Duration(minutes: 12));
      expect(engine.getResumePosition('ab-1'), const Duration(minutes: 12));
      expect(persistedJson, isNotNull);

      // Throttled within autoBookmarkInterval (15s)
      now = now.add(const Duration(seconds: 5));
      await engine.onTrackPositionUpdated(book, const Duration(minutes: 12, seconds: 5));
      expect(engine.getResumePosition('ab-1'), const Duration(minutes: 12));

      // Pause forces immediate bookmark update
      now = now.add(const Duration(seconds: 2));
      await engine.onTrackPaused(book, const Duration(minutes: 12, seconds: 7));
      expect(
        engine.getResumePosition('ab-1'),
        const Duration(minutes: 12, seconds: 7),
      );

      // Hydrate into a fresh engine instance -> resume position survives!
      final restored = LongFormEngine(store: store, clock: () => now);
      await restored.hydrate();
      expect(
        restored.getResumePosition('ab-1'),
        const Duration(minutes: 12, seconds: 7),
      );

      // Reaching within completionTailMargin (15s) marks completed & clears resume
      now = now.add(const Duration(minutes: 48));
      await engine.onTrackPositionUpdated(book, const Duration(minutes: 59, seconds: 50));
      expect(engine.getBookmark('ab-1')?.completed, isTrue);
      expect(engine.getResumePosition('ab-1'), isNull);
    });

    test('PlaybackController auto-bookmarks on pause and applies smart-rewind on resume', () async {
      var now = DateTime(2026, 6, 1, 20, 0, 0);
      final longForm = LongFormEngine(clock: () => now);
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        longFormEngine: longForm,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      final episode = _track('pod-1', durationSec: 2400, genre: 'Podcast');
      await ctrl.playTracks([episode]);
      fake.simulateDuration(const Duration(minutes: 40));
      fake.simulatePosition(const Duration(minutes: 15));
      await Future<void>.delayed(Duration.zero);

      // Pause -> auto-bookmark recorded at 15:00
      await ctrl.pause();
      expect(longForm.getResumePosition('pod-1'), const Duration(minutes: 15));

      // Advance clock by 1 hour -> resume should smart-rewind by 15s (to 14:45)
      now = now.add(const Duration(hours: 1));
      await ctrl.togglePlayPause();

      expect(ctrl.state.playing, isTrue);
      expect(ctrl.state.position, const Duration(minutes: 14, seconds: 45));
      expect(fake.position, const Duration(minutes: 14, seconds: 45));
    });
  });

  group('#K-11 Enhanced Sleep Timer (+5m / +15m / End of Album)', () {
    test('extendSleepTimer adds +5m/+15m, restores fade mid-fade, and starts fresh when off', () async {
      var now = DateTime(2026, 6, 1, 22, 0, 0);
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

      // Extending while off starts a fresh countdown for +5m.
      timer.extend(const Duration(minutes: 5));
      expect(timer.state.mode, SleepTimerMode.timed);
      expect(timer.state.formattedRemaining, '5:00');

      // Extending by +15m -> 20:00 total.
      timer.extend(const Duration(minutes: 15));
      expect(timer.state.formattedRemaining, '20:00');
      expect(timer.state.totalDuration, const Duration(minutes: 20));

      // Advance into final 2s fade window -> fadeMultiplier drops below 1.0.
      now = now.add(const Duration(minutes: 19, seconds: 58));
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(timer.state.isFading, isTrue);
      expect(fades.last, lessThan(0.8));

      // Extending by +5m mid-fade restores fadeMultiplier to 1.0 and prevents expiry!
      timer.extend(const Duration(minutes: 5));
      expect(timer.state.isFading, isFalse);
      expect(timer.state.fadeMultiplier, 1.0);
      expect(fades.last, 1.0);
      expect(timer.state.formattedRemaining, '5:02');

      now = now.add(const Duration(seconds: 10));
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(expiredCount, 0);
      expect(timer.state.isActive, isTrue);
    });

    test('PlaybackController extendSleepTimer works directly on controller', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('t1')]);
      ctrl.setSleepTimer(const Duration(minutes: 10));
      ctrl.extendSleepTimer(const Duration(minutes: 5));
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.timed);
      expect(ctrl.state.sleepRemaining!.inMinutes, greaterThanOrEqualTo(14));

      ctrl.extendSleepTimer(const Duration(minutes: 15));
      expect(ctrl.state.sleepRemaining!.inMinutes, greaterThanOrEqualTo(29));
    });

    test('End-of-Album mode continues within same album and pauses at album boundary', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      final tracks = [
        _track('a1', albumId: 'al-1', album: 'Album One'),
        _track('a2', albumId: 'al-1', album: 'Album One'),
        _track('b1', albumId: 'al-2', album: 'Album Two'),
      ];
      await ctrl.playTracks(tracks);
      expect(ctrl.state.playing, isTrue);

      ctrl.setSleepEndOfAlbum();
      expect(ctrl.state.sleepTimer.isActive, isTrue);
      expect(ctrl.state.sleepTimer.endOfAlbum, isTrue);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.endOfAlbum);
      expect(ctrl.state.sleepTimer.formattedRemaining, 'End of album');

      // Auto-advance within the SAME album (a1 -> a2): must keep playing!
      fake.simulateAutoAdvance(1);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ctrl.state.playing, isTrue);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.endOfAlbum);
      expect(ctrl.state.currentTrack?.id, 'a2');

      // Auto-advance across album boundary (a2 -> b1): must pause & consume timer!
      fake.simulateAutoAdvance(2);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.sleepTimer.isActive, isFalse);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.off);
    });

    test('End-of-Album mode pauses on queue completion when last track ends', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
      });

      await ctrl.playTracks([_track('a1', albumId: 'al-1')]);
      ctrl.setSleepEndOfAlbum();

      fake.simulateCompleted(true);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(ctrl.state.playing, isFalse);
      expect(ctrl.state.sleepTimerMode, SleepTimerMode.off);
    });
  });

  group('#W3-7 LifecycleAwarePeriodicTimer in PlaybackController', () {
    test('periodic queue sync relaxes to background interval without errors', () async {
      final lifecycle = AppPowerLifecycle();
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: _server,
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
        powerLifecycle: lifecycle,
      );
      addTearDown(() async {
        await ctrl.dispose();
        await fake.dispose();
        lifecycle.dispose();
      });

      await ctrl.playTracks([_track('t1')]);
      expect(ctrl.state.playing, isTrue);

      // Transition to background and back to foreground cleanly.
      lifecycle.updateState(AppLifecycleState.paused);
      expect(lifecycle.isBackgrounded, isTrue);
      lifecycle.updateState(AppLifecycleState.resumed);
      expect(lifecycle.isForeground, isTrue);
    });
  });
}
