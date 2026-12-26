import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/lifecycle/power_lifecycle.dart';
import 'package:media_kit/media_kit.dart' hide Track;

class _FakePlayerStream implements PlayerStream {
  final playlistCtrl = StreamController<Playlist>.broadcast();
  final playingCtrl = StreamController<bool>.broadcast();
  final completedCtrl = StreamController<bool>.broadcast();
  final positionCtrl = StreamController<Duration>.broadcast();
  final durationCtrl = StreamController<Duration>.broadcast();
  final volumeCtrl = StreamController<double>.broadcast();
  final rateCtrl = StreamController<double>.broadcast();
  final pitchCtrl = StreamController<double>.broadcast();
  final bufferingCtrl = StreamController<bool>.broadcast();
  final bufferCtrl = StreamController<Duration>.broadcast();
  final playlistModeCtrl = StreamController<PlaylistMode>.broadcast();
  final audioBitrateCtrl = StreamController<double?>.broadcast();
  final audioDeviceCtrl = StreamController<AudioDevice>.broadcast();
  final audioDevicesCtrl = StreamController<List<AudioDevice>>.broadcast();
  final errorCtrl = StreamController<String>.broadcast();
  final logCtrl = StreamController<PlayerLog>.broadcast();

  @override
  Stream<Playlist> get playlist => playlistCtrl.stream;
  @override
  Stream<bool> get playing => playingCtrl.stream;
  @override
  Stream<bool> get completed => completedCtrl.stream;
  @override
  Stream<Duration> get position => positionCtrl.stream;
  @override
  Stream<Duration> get duration => durationCtrl.stream;
  @override
  Stream<double> get volume => volumeCtrl.stream;
  @override
  Stream<double> get rate => rateCtrl.stream;
  @override
  Stream<double> get pitch => pitchCtrl.stream;
  @override
  Stream<bool> get buffering => bufferingCtrl.stream;
  @override
  Stream<Duration> get buffer => bufferCtrl.stream;
  @override
  Stream<PlaylistMode> get playlistMode => playlistModeCtrl.stream;
  @override
  Stream<double?> get audioBitrate => audioBitrateCtrl.stream;
  @override
  Stream<AudioDevice> get audioDevice => audioDeviceCtrl.stream;
  @override
  Stream<List<AudioDevice>> get audioDevices => audioDevicesCtrl.stream;
  @override
  Stream<String> get error => errorCtrl.stream;
  @override
  Stream<PlayerLog> get log => logCtrl.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  Future<void> close() async {
    await playlistCtrl.close();
    await playingCtrl.close();
    await completedCtrl.close();
    await positionCtrl.close();
    await durationCtrl.close();
    await volumeCtrl.close();
    await rateCtrl.close();
    await pitchCtrl.close();
    await bufferingCtrl.close();
    await bufferCtrl.close();
    await playlistModeCtrl.close();
    await audioBitrateCtrl.close();
    await audioDeviceCtrl.close();
    await audioDevicesCtrl.close();
    await errorCtrl.close();
    await logCtrl.close();
  }
}

class _FakePlayer implements Player {
  _FakePlayer({bool playing = false})
    : _state = PlayerState(
        playing: playing,
        duration: const Duration(minutes: 3),
      );

  final _FakePlayerStream _stream = _FakePlayerStream();
  PlayerState _state;
  int pauseCalls = 0;

  @override
  PlayerState get state => _state;

  @override
  PlayerStream get stream => _stream;

  @override
  PlatformPlayer? get platform => null;

  void setPlayingState(bool playing) {
    _state = _state.copyWith(playing: playing);
    _stream.playingCtrl.add(playing);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    setPlayingState(false);
  }

  @override
  Future<void> dispose() async {
    await _stream.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  group('AppPowerLifecycle', () {
    test('tracks foreground, inactive, and background states cleanly', () {
      final lifecycle = AppPowerLifecycle();
      final states = <AppLifecycleState>[];
      lifecycle.addListener(() => states.add(lifecycle.state));

      expect(lifecycle.state, AppLifecycleState.resumed);
      expect(lifecycle.powerMode, BackgroundPowerMode.foreground);
      expect(lifecycle.isForeground, isTrue);
      expect(lifecycle.isInactive, isFalse);
      expect(lifecycle.isBackgrounded, isFalse);

      // Duplicate updates do not notify listeners.
      lifecycle.updateState(AppLifecycleState.resumed);
      expect(states, isEmpty);

      // Inactive (e.g. desktop window unfocused) is not backgrounded.
      lifecycle.updateState(AppLifecycleState.inactive);
      expect(lifecycle.powerMode, BackgroundPowerMode.inactive);
      expect(lifecycle.isInactive, isTrue);
      expect(lifecycle.isBackgrounded, isFalse);

      // Hidden / paused / detached all enter background power mode.
      lifecycle.updateState(AppLifecycleState.hidden);
      expect(lifecycle.powerMode, BackgroundPowerMode.background);
      expect(lifecycle.isBackgrounded, isTrue);

      lifecycle.updateState(AppLifecycleState.paused);
      expect(lifecycle.isBackgrounded, isTrue);

      lifecycle.updateState(AppLifecycleState.detached);
      expect(lifecycle.isBackgrounded, isTrue);

      // Returning to resumed exits background power mode.
      lifecycle.updateState(AppLifecycleState.resumed);
      expect(lifecycle.powerMode, BackgroundPowerMode.foreground);
      expect(lifecycle.isForeground, isTrue);
      expect(lifecycle.isBackgrounded, isFalse);

      expect(states, [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.detached,
        AppLifecycleState.resumed,
      ]);

      lifecycle.dispose();
    });
  });

  group('LifecycleAwarePeriodicTimer', () {
    test('pauses while backgrounded and resumes on foreground', () async {
      final lifecycle = AppPowerLifecycle();
      var ticks = 0;
      final timer = LifecycleAwarePeriodicTimer(
        foregroundInterval: const Duration(milliseconds: 20),
        lifecycle: lifecycle,
        onTick: () => ticks++,
      );

      timer.start();
      expect(timer.isActive, isTrue);
      expect(timer.isRunning, isTrue);
      expect(timer.isPausedForBackground, isFalse);
      expect(timer.currentInterval, const Duration(milliseconds: 20));

      await Future<void>.delayed(const Duration(milliseconds: 55));
      expect(ticks, greaterThanOrEqualTo(2));

      // Backgrounding suspends the timer completely.
      lifecycle.updateState(AppLifecycleState.paused);
      expect(timer.isActive, isTrue);
      expect(timer.isRunning, isFalse);
      expect(timer.isPausedForBackground, isTrue);
      expect(timer.currentInterval, isNull);

      final ticksWhenPaused = ticks;
      await Future<void>.delayed(const Duration(milliseconds: 65));
      expect(ticks, equals(ticksWhenPaused));

      // Resuming restarts periodic ticks seamlessly.
      lifecycle.updateState(AppLifecycleState.resumed);
      expect(timer.isRunning, isTrue);
      expect(timer.isPausedForBackground, isFalse);
      expect(timer.currentInterval, const Duration(milliseconds: 20));

      await Future<void>.delayed(const Duration(milliseconds: 55));
      expect(ticks, greaterThan(ticksWhenPaused));

      timer.cancel();
      expect(timer.isActive, isFalse);
      expect(timer.isRunning, isFalse);
      final ticksAfterCancel = ticks;
      lifecycle.updateState(AppLifecycleState.paused);
      lifecycle.updateState(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 45));
      expect(ticks, equals(ticksAfterCancel));

      lifecycle.dispose();
    });

    test('relaxes interval when backgroundInterval is provided', () {
      final lifecycle = AppPowerLifecycle();
      var ticks = 0;
      final timer = LifecycleAwarePeriodicTimer(
        foregroundInterval: const Duration(seconds: 30),
        backgroundInterval: const Duration(minutes: 4),
        lifecycle: lifecycle,
        onTick: () => ticks++,
      );

      timer.start();
      expect(timer.currentInterval, const Duration(seconds: 30));
      expect(timer.isPausedForBackground, isFalse);

      lifecycle.updateState(AppLifecycleState.hidden);
      expect(timer.isRunning, isTrue);
      expect(timer.isPausedForBackground, isFalse);
      expect(timer.currentInterval, const Duration(minutes: 4));

      lifecycle.updateState(AppLifecycleState.resumed);
      expect(timer.currentInterval, const Duration(seconds: 30));
      expect(ticks, 0);

      timer.dispose();
      lifecycle.dispose();
    });

    test('fireOnResume triggers immediately only after backgrounding', () {
      final lifecycle = AppPowerLifecycle();
      var ticks = 0;
      final timer = LifecycleAwarePeriodicTimer(
        foregroundInterval: const Duration(minutes: 1),
        fireOnResume: true,
        lifecycle: lifecycle,
        onTick: () => ticks++,
      );

      timer.start();
      // Inactive -> resumed should NOT fire immediately.
      lifecycle.updateState(AppLifecycleState.inactive);
      lifecycle.updateState(AppLifecycleState.resumed);
      expect(ticks, 0);

      // Paused -> resumed SHOULD fire once immediately.
      lifecycle.updateState(AppLifecycleState.paused);
      expect(timer.isPausedForBackground, isTrue);
      lifecycle.updateState(AppLifecycleState.resumed);
      expect(ticks, 1);

      timer.dispose();
      lifecycle.dispose();
    });

    test('starts paused if already backgrounded', () {
      final lifecycle = AppPowerLifecycle(
        initialState: AppLifecycleState.paused,
      );
      var ticks = 0;
      final timer = LifecycleAwarePeriodicTimer(
        foregroundInterval: const Duration(milliseconds: 20),
        fireOnResume: true,
        lifecycle: lifecycle,
        onTick: () => ticks++,
      );

      timer.start();
      expect(timer.isActive, isTrue);
      expect(timer.isRunning, isFalse);
      expect(timer.isPausedForBackground, isTrue);

      lifecycle.updateState(AppLifecycleState.resumed);
      expect(timer.isRunning, isTrue);
      expect(ticks, 1);

      timer.dispose();
      lifecycle.dispose();
    });
  });

  group('MediaKitPlayerService visualizer background power mode', () {
    test('caps desktop visualizer poll interval to 16ms (~60Hz)', () {
      expect(
        MediaKitPlayerService.visualizerPollInterval,
        const Duration(milliseconds: 16),
      );
      expect(
        MediaKitPlayerService.visualizerPollInterval.inMilliseconds,
        greaterThanOrEqualTo(16),
      );
    });

    test(
      'suspends desktop visualizer timer when backgrounded and resumes without pausing audio',
      () async {
        final lifecycle = AppPowerLifecycle();
        final fakePlayer = _FakePlayer(playing: true);
        final service = MediaKitPlayerService(
          player: fakePlayer,
          powerLifecycle: lifecycle,
        );

        await service.setVisualizerEnabled(true);
        expect(service.isVisualizerTimerActive, isTrue);

        // Backgrounding via paused suspends the visualizer timer while keeping
        // audio playback untouched.
        lifecycle.updateState(AppLifecycleState.paused);
        expect(service.isVisualizerTimerActive, isFalse);
        expect(fakePlayer.pauseCalls, 0);
        expect(fakePlayer.state.playing, isTrue);

        // Returning to foreground resumes the visualizer timer seamlessly.
        lifecycle.updateState(AppLifecycleState.resumed);
        expect(service.isVisualizerTimerActive, isTrue);

        // Backgrounding via hidden also suspends the timer.
        lifecycle.updateState(AppLifecycleState.hidden);
        expect(service.isVisualizerTimerActive, isFalse);

        // Even if playback toggles while backgrounded, timer stays suspended.
        fakePlayer.setPlayingState(false);
        await Future<void>.delayed(Duration.zero);
        fakePlayer.setPlayingState(true);
        await Future<void>.delayed(Duration.zero);
        expect(service.isVisualizerTimerActive, isFalse);

        // Resuming restarts it because playback is active and visualizer is on.
        lifecycle.updateState(AppLifecycleState.resumed);
        expect(service.isVisualizerTimerActive, isTrue);

        await service.dispose();
        lifecycle.dispose();
      },
    );
  });
}
