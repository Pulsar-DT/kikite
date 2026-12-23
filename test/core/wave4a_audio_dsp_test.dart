import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/crossfade_engine.dart';
import 'package:kikite/core/audio/equalizer.dart';
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/audio/mobile_audio_player_service.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/core/audio/player_service.dart';

import '../helpers/fake_player_service.dart';

Track _track(
  String id, {
  int duration = 200,
  ReplayGainInfo replayGain = const ReplayGainInfo(),
}) => Track(
  id: id,
  title: 'Track $id',
  artist: 'Artist',
  album: 'Album',
  duration: duration,
  suffix: 'flac',
  replayGain: replayGain,
);

PlaybackTrackSource _source(
  String id, {
  ReplayGainInfo replayGain = const ReplayGainInfo(),
}) => PlaybackTrackSource(
  uid: 'uid-$id',
  track: _track(id, replayGain: replayGain),
  uri: 'https://example.com/stream/$id',
  quality: const ResolvedQuality(
    source: PlaybackSource.stream,
    requestFormat: 'raw',
    requestMaxBitRate: null,
    effectiveFormat: 'flac',
    effectiveBitrate: 1000,
  ),
);

class _MockAudioPlayer implements ja.AudioPlayer {
  final playingCtrl = StreamController<bool>.broadcast();
  final positionCtrl = StreamController<Duration>.broadcast();
  final durationCtrl = StreamController<Duration?>.broadcast();
  final bufferedPositionCtrl = StreamController<Duration>.broadcast();
  final processingStateCtrl = StreamController<ja.ProcessingState>.broadcast();
  final playbackEventCtrl = StreamController<ja.PlaybackEvent>.broadcast();
  final currentIndexCtrl = StreamController<int?>.broadcast();
  final playerStateCtrl = StreamController<ja.PlayerState>.broadcast();
  final icyMetadataCtrl = StreamController<ja.IcyMetadata?>.broadcast();

  final List<String> callLog = [];
  bool _playing = false;
  ja.ProcessingState _processingState = ja.ProcessingState.ready;
  Duration _position = Duration.zero;
  double _volume = 1.0;
  double _speed = 1.0;
  double _pitch = 1.0;
  bool _skipSilence = false;
  ja.LoopMode _loopMode = ja.LoopMode.off;
  int? _currentIndex = 0;
  bool disposed = false;
  final List<ja.IndexedAudioSource> _sequence = [];

  @override
  bool get playing => _playing;
  @override
  ja.ProcessingState get processingState => _processingState;
  @override
  Duration get position => _position;
  @override
  Duration get bufferedPosition => Duration.zero;
  @override
  Duration? get duration => const Duration(seconds: 200);
  @override
  double get volume => _volume;
  @override
  double get speed => _speed;
  @override
  double get pitch => _pitch;
  @override
  bool get skipSilenceEnabled => _skipSilence;
  @override
  ja.LoopMode get loopMode => _loopMode;
  @override
  int? get currentIndex => _currentIndex;
  @override
  List<ja.IndexedAudioSource> get sequence => List.unmodifiable(_sequence);
  @override
  List<ja.AudioSource> get audioSources => List.unmodifiable(_sequence);
  @override
  ja.SequenceState get sequenceState => ja.SequenceState(
    sequence: _sequence,
    currentIndex: _currentIndex,
    shuffleIndices: List<int>.generate(_sequence.length, (i) => i),
    shuffleModeEnabled: false,
    loopMode: _loopMode,
  );
  @override
  ja.PlaybackEvent get playbackEvent =>
      ja.PlaybackEvent(currentIndex: _currentIndex);

  @override
  Stream<bool> get playingStream => playingCtrl.stream;
  @override
  Stream<Duration> get positionStream => positionCtrl.stream;
  @override
  Stream<Duration?> get durationStream => durationCtrl.stream;
  @override
  Stream<Duration> get bufferedPositionStream => bufferedPositionCtrl.stream;
  @override
  Stream<ja.ProcessingState> get processingStateStream =>
      processingStateCtrl.stream;
  @override
  Stream<ja.PlaybackEvent> get playbackEventStream => playbackEventCtrl.stream;
  @override
  Stream<int?> get currentIndexStream => currentIndexCtrl.stream;
  @override
  Stream<ja.PlayerState> get playerStateStream => playerStateCtrl.stream;
  @override
  Stream<ja.IcyMetadata?> get icyMetadataStream => icyMetadataCtrl.stream;

  void emitCompleted() {
    _processingState = ja.ProcessingState.completed;
    playerStateCtrl.add(ja.PlayerState(_playing, ja.ProcessingState.completed));
  }

  @override
  Future<void> play() async {
    callLog.add('play');
    _playing = true;
    _processingState = ja.ProcessingState.ready;
    playingCtrl.add(true);
  }

  @override
  Future<void> pause() async {
    callLog.add('pause');
    _playing = false;
    playingCtrl.add(false);
  }

  @override
  Future<void> stop() async {
    callLog.add('stop');
    _playing = false;
    _processingState = ja.ProcessingState.idle;
  }

  @override
  Future<void> setVolume(double volume) async {
    callLog.add('setVolume:${volume.toStringAsFixed(3)}');
    _volume = volume;
  }

  @override
  Future<void> setSpeed(double speed) async {
    callLog.add('setSpeed:${speed.toStringAsFixed(2)}');
    _speed = speed;
  }

  @override
  Future<void> setPitch(double pitch) async {
    callLog.add('setPitch:${pitch.toStringAsFixed(3)}');
    _pitch = pitch;
  }

  @override
  Future<void> setSkipSilenceEnabled(bool enabled) async {
    callLog.add('setSkipSilence:$enabled');
    _skipSilence = enabled;
  }

  @override
  Future<void> setLoopMode(ja.LoopMode mode) async {
    _loopMode = mode;
    callLog.add('setLoopMode:${mode.name}');
  }

  @override
  Future<Duration?> setAudioSources(
    List<ja.AudioSource> audioSources, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
    ja.ShuffleOrder? shuffleOrder,
  }) async {
    callLog.add('setAudioSources:len=${audioSources.length}:idx=$initialIndex');
    _sequence
      ..clear()
      ..addAll(audioSources.whereType<ja.IndexedAudioSource>());
    _currentIndex = initialIndex ?? 0;
    _position = initialPosition ?? Duration.zero;
    _processingState = ja.ProcessingState.ready;
    currentIndexCtrl.add(_currentIndex);
    processingStateCtrl.add(_processingState);
    return const Duration(seconds: 200);
  }

  @override
  Future<void> addAudioSources(List<ja.AudioSource> audioSources) async {
    callLog.add('addAudioSources:len=${audioSources.length}');
    _sequence.addAll(audioSources.whereType<ja.IndexedAudioSource>());
  }

  @override
  Future<void> insertAudioSources(
    int index,
    List<ja.AudioSource> audioSources,
  ) async {
    callLog.add('insertAudioSources:idx=$index:len=${audioSources.length}');
    _sequence.insertAll(
      index,
      audioSources.whereType<ja.IndexedAudioSource>(),
    );
    if (_currentIndex != null && index <= _currentIndex!) {
      _currentIndex = _currentIndex! + audioSources.length;
    }
  }

  @override
  Future<void> removeAudioSourceRange(int start, int end) async {
    callLog.add('removeAudioSourceRange:$start..$end');
    _sequence.removeRange(start, end);
    if (_currentIndex != null) {
      if (_currentIndex! >= end) {
        _currentIndex = _currentIndex! - (end - start);
      } else if (_currentIndex! >= start) {
        _currentIndex = start.clamp(0, _sequence.length - 1);
      }
    }
  }

  @override
  Future<void> clearAudioSources() async {
    _sequence.clear();
    _currentIndex = null;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    callLog.add('seek:${position?.inSeconds ?? 0}:idx=$index');
    if (index != null) _currentIndex = index;
    if (position != null) _position = position;
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    callLog.add('dispose');
    await playingCtrl.close();
    await positionCtrl.close();
    await durationCtrl.close();
    await bufferedPositionCtrl.close();
    await processingStateCtrl.close();
    await playbackEventCtrl.close();
    await currentIndexCtrl.close();
    await playerStateCtrl.close();
    await icyMetadataCtrl.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('mpv DSP filter chain composition', () {
    test('includes EQ preamp volume filter when enabled and non-zero', () {
      const flat = EqualizerConfig.flat(enabled: true, preampDb: -3.5);
      final eqFilters = buildMpvEqualizerFilters(flat);
      expect(eqFilters, ['lavfi=[volume=-3.5dB]']);

      final withBands = flat.withBandGain(0, 4.0).withPreampDb(2.5);
      final combined = buildMpvEqualizerFilters(withBands);
      expect(combined.first, 'lavfi=[volume=2.5dB]');
      expect(
        combined.any((f) => f.contains('equalizer=f=32:width_type=o:width=1:g=4.0')),
        isTrue,
      );
    });

    test('composes skipSilence, mono, stereo balance, and pitch filters', () {
      final silenceOnly = buildMpvDspFilters(skipSilence: true);
      expect(
        silenceOnly,
        ['lavfi=[silenceremove=stop_periods=-1:stop_duration=0.4:stop_threshold=-45dB]'],
      );

      final monoOnly = buildMpvDspFilters(monoDownmix: true);
      expect(monoOnly, ['lavfi=[pan=mono|c0=0.5*c0+0.5*c1]']);

      final balanceLeft = buildMpvDspFilters(stereoBalance: -0.5);
      expect(balanceLeft, ['lavfi=[pan=stereo|c0=1.000*c0|c1=0.500*c1]']);

      final monoPlusRight = buildMpvDspFilters(
        monoDownmix: true,
        stereoBalance: 0.5,
      );
      expect(
        monoPlusRight,
        ['lavfi=[pan=stereo|c0=0.250*c0+0.250*c1|c1=0.500*c0+0.500*c1]'],
      );

      final pitchUp = buildMpvDspFilters(pitchSemitones: 2.0);
      expect(pitchUp.length, 1);
      expect(pitchUp.first, contains('aresample=48000,asetrate='));
      expect(pitchUp.first, contains(',atempo='));
      expect(pitchRatioFromSemitones(12.0), closeTo(math.pow(2.0, 0.5), 1e-4));
      expect(pitchRatioFromSemitones(0.0), 1.0);
    });

    test('buildMpvAudioFilterChain combines EQ + preamp + DSP + visualizer', () {
      final eq = EqualizerConfig.fromPreset('Bass Boost', enabled: true)
          .withPreampDb(-2.0);
      final chain = buildMpvAudioFilterChain(
        equalizer: eq,
        visualizerFilter: 'lavfi=[astats=metadata=1]',
        skipSilence: true,
        monoDownmix: true,
        stereoBalance: -0.25,
        pitchSemitones: -1.5,
      );
      expect(chain, contains('lavfi=[volume=-2.0dB]'));
      expect(chain, contains('equalizer=f=32'));
      expect(chain, contains('silenceremove='));
      expect(chain, contains('pan=stereo|c0='));
      expect(chain, contains('asetrate='));
      expect(chain, endsWith('lavfi=[astats=metadata=1]'));
    });

    test('resolveGaplessAudioValue uses weak when gapless and exclusive are both on', () {
      expect(
        MediaKitPlayerService.resolveGaplessAudioValue(
          gaplessEnabled: false,
          audioExclusiveMode: false,
        ),
        'no',
      );
      expect(
        MediaKitPlayerService.resolveGaplessAudioValue(
          gaplessEnabled: false,
          audioExclusiveMode: true,
        ),
        'no',
      );
      expect(
        MediaKitPlayerService.resolveGaplessAudioValue(
          gaplessEnabled: true,
          audioExclusiveMode: false,
        ),
        'yes',
      );
      expect(
        MediaKitPlayerService.resolveGaplessAudioValue(
          gaplessEnabled: true,
          audioExclusiveMode: true,
        ),
        'weak',
      );
    });

    test('shouldRequestMpvAudioExclusive handles Linux PipeWire vs ALSA, Windows, and macOS', () {
      // Disabled -> always false.
      expect(
        MediaKitPlayerService.shouldRequestMpvAudioExclusive(
          audioExclusiveMode: false,
          isLinux: false,
        ),
        isFalse,
      );
      // Windows / macOS -> always true when enabled.
      expect(
        MediaKitPlayerService.shouldRequestMpvAudioExclusive(
          audioExclusiveMode: true,
          isLinux: false,
        ),
        isTrue,
      );
      // Linux PipeWire / auto (PipeWire) / Pulse -> false (avoids WirePlumber drain timeout).
      expect(
        MediaKitPlayerService.shouldRequestMpvAudioExclusive(
          audioExclusiveMode: true,
          isLinux: true,
          selectedAudioDeviceId: 'auto',
          currentAo: 'pipewire',
        ),
        isFalse,
      );
      expect(
        MediaKitPlayerService.shouldRequestMpvAudioExclusive(
          audioExclusiveMode: true,
          isLinux: true,
          selectedAudioDeviceId: 'pipewire/alsa_output.usb-DAC.analog-stereo',
        ),
        isFalse,
      );
      expect(
        MediaKitPlayerService.shouldRequestMpvAudioExclusive(
          audioExclusiveMode: true,
          isLinux: true,
          selectedAudioDeviceId: 'alsa/pipewire',
        ),
        isFalse,
      );
      // Linux direct ALSA device or pure-ALSA host -> true.
      expect(
        MediaKitPlayerService.shouldRequestMpvAudioExclusive(
          audioExclusiveMode: true,
          isLinux: true,
          selectedAudioDeviceId: 'alsa/front:CARD=Audio,DEV=0',
        ),
        isTrue,
      );
      expect(
        MediaKitPlayerService.shouldRequestMpvAudioExclusive(
          audioExclusiveMode: true,
          isLinux: true,
          selectedAudioDeviceId: 'alsa',
        ),
        isTrue,
      );
      expect(
        MediaKitPlayerService.shouldRequestMpvAudioExclusive(
          audioExclusiveMode: true,
          isLinux: true,
          selectedAudioDeviceId: 'auto',
          currentAo: 'alsa',
        ),
        isTrue,
      );
    });

    test('buildNetworkProperties wires platform-appropriate exclusive & bit-perfect flags', () {
      final disabled = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: true,
        isLinux: false,
        audioExclusiveMode: false,
      );
      expect(disabled.containsKey('audio-exclusive'), isFalse);
      expect(disabled['gapless-audio'], 'yes');

      // Windows WASAPI exclusive.
      final windowsEnabled = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: true,
        isLinux: false,
        audioExclusiveMode: true,
      );
      expect(windowsEnabled['audio-exclusive'], 'yes');
      expect(windowsEnabled['gapless-audio'], 'weak');
      expect(windowsEnabled.containsKey('alsa-resample'), isFalse);
      expect(windowsEnabled.containsKey('coreaudio-change-physical-format'), isFalse);

      // macOS CoreAudio exclusive + physical format switching.
      final macEnabled = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: true,
        isLinux: false,
        isMacOS: true,
        audioExclusiveMode: true,
      );
      expect(macEnabled['audio-exclusive'], 'yes');
      expect(macEnabled['coreaudio-change-physical-format'], 'yes');
      expect(macEnabled['gapless-audio'], 'weak');

      // Linux PipeWire bit-perfect: keeps audio-exclusive off, uses weak gapless.
      final linuxPipeWire = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: true,
        isLinux: true,
        audioExclusiveMode: true,
        selectedAudioDeviceId: 'auto',
      );
      expect(linuxPipeWire.containsKey('audio-exclusive'), isFalse);
      expect(linuxPipeWire.containsKey('alsa-resample'), isFalse);
      expect(linuxPipeWire['gapless-audio'], 'weak');

      // Linux direct ALSA: enables audio-exclusive and disables alsa-resample.
      final linuxAlsa = MediaKitPlayerService.buildNetworkProperties(
        gaplessEnabled: true,
        isLinux: true,
        audioExclusiveMode: true,
        selectedAudioDeviceId: 'alsa/front:CARD=Audio,DEV=0',
      );
      expect(linuxAlsa['audio-exclusive'], 'yes');
      expect(linuxAlsa['alsa-resample'], 'no');
      expect(linuxAlsa['gapless-audio'], 'weak');
    });
  });

  group('Equal-power crossfade gain curves', () {
    test('maintains constant power out^2 + in^2 == 1.0 across full overlap', () {
      final start = CrossfadeEngine.computeDualDeckGains(0.0);
      expect(start.outgoing, 1.0);
      expect(start.incoming, 0.0);

      final end = CrossfadeEngine.computeDualDeckGains(1.0);
      expect(end.outgoing, closeTo(0.0, 1e-6));
      expect(end.incoming, closeTo(1.0, 1e-6));

      for (var i = 0; i <= 20; i++) {
        final p = i / 20.0;
        final gains = CrossfadeEngine.computeDualDeckGains(p);
        final power =
            gains.outgoing * gains.outgoing + gains.incoming * gains.incoming;
        expect(power, closeTo(1.0, 1e-6));
      }
    });
  });

  group('Positive ReplayGain boost & Android gain plan', () {
    test('computePositiveReplayGainBoostDb returns 0 for <= 1.0 and clamps <= +12 dB', () {
      expect(computePositiveReplayGainBoostDb(0.5), 0.0);
      expect(computePositiveReplayGainBoostDb(1.0), 0.0);
      expect(computePositiveReplayGainBoostDb(2.0), closeTo(6.0206, 1e-3));
      expect(computePositiveReplayGainBoostDb(10.0), 12.0);
      expect(computePositiveReplayGainBoostDb(double.nan), 0.0);
    });

    test('computeAndroidGainPlan splits positive boost into LoudnessEnhancer and <=1.0 into volume', () {
      // Positive ReplayGain (+6 dB => scale ~2.0) with no preamp:
      final boostPlan = computeAndroidGainPlan(
        userVolume: 0.8,
        replayGainScale: 2.0,
      );
      expect(boostPlan.playerVolume, closeTo(0.8, 1e-4));
      expect(boostPlan.loudnessEnhancerEnabled, isTrue);
      expect(boostPlan.loudnessEnhancerGainDb, closeTo(6.0206, 1e-3));

      // Attenuation ReplayGain (scale = 0.5) with no preamp:
      final attenPlan = computeAndroidGainPlan(
        userVolume: 0.8,
        replayGainScale: 0.5,
      );
      expect(attenPlan.playerVolume, closeTo(0.4, 1e-4));
      expect(attenPlan.loudnessEnhancerEnabled, isFalse);
      expect(attenPlan.loudnessEnhancerGainDb, 0.0);

      // Positive ReplayGain (+6 dB) + positive EQ preamp (+8 dB) clamps safely at +12 dB:
      final clampedPlan = computeAndroidGainPlan(
        userVolume: 1.0,
        replayGainScale: 2.0,
        eqEnabled: true,
        eqPreampDb: 8.0,
      );
      expect(clampedPlan.playerVolume, 1.0);
      expect(clampedPlan.loudnessEnhancerEnabled, isTrue);
      expect(clampedPlan.loudnessEnhancerGainDb, 12.0);

      // Attenuation ReplayGain (0.5) + positive EQ preamp (+4 dB) keeps enhancer at preamp-only:
      final attenWithPreamp = computeAndroidGainPlan(
        userVolume: 1.0,
        replayGainScale: 0.5,
        eqEnabled: true,
        eqPreampDb: 4.0,
      );
      expect(attenWithPreamp.playerVolume, closeTo(0.5, 1e-4));
      expect(attenWithPreamp.loudnessEnhancerEnabled, isTrue);
      expect(attenWithPreamp.loudnessEnhancerGainDb, closeTo(4.0, 1e-4));

      // Negative EQ preamp (-6 dB) with no RG boost attenuates player volume linearly:
      final negPreamp = computeAndroidGainPlan(
        userVolume: 1.0,
        replayGainScale: 1.0,
        eqEnabled: true,
        eqPreampDb: -6.0,
      );
      expect(negPreamp.loudnessEnhancerEnabled, isFalse);
      expect(negPreamp.playerVolume, closeTo(math.pow(10.0, -6.0 / 20.0), 1e-4));

      // EQ disabled ignores eqPreampDb:
      final disabledEq = computeAndroidGainPlan(
        userVolume: 1.0,
        replayGainScale: 1.0,
        eqEnabled: false,
        eqPreampDb: 6.0,
      );
      expect(disabledEq.loudnessEnhancerEnabled, isFalse);
      expect(disabledEq.playerVolume, 1.0);
    });
  });

  group('Custom EQ preset serialization & preamp round-trip', () {
    test('round-trips custom presets, deduplicates case-insensitively, and handles corrupt JSON', () {
      final presets = [
        EqualizerPreset(
          name: 'Studio Cans',
          bandGainsDb: const [2.0, 1.5, 0.0, -1.0, 0.0, 1.0, 2.5, 3.0, 2.0, 1.0],
          preampDb: -1.5,
        ),
        EqualizerPreset(
          name: 'studio cans',
          bandGainsDb: const [5.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
          preampDb: 0.0,
        ),
        EqualizerPreset(
          name: 'Late Night',
          bandGainsDb: const [-2.0, -1.0, 0.0, 1.0, 2.0, 2.0, 1.0, 0.0, -1.0, -2.0],
          preampDb: 2.0,
        ),
      ];

      final encoded = encodeCustomEqualizerPresets(presets);
      final decoded = decodeCustomEqualizerPresets(encoded);
      expect(decoded.length, 2);
      expect(decoded[0].name, 'Studio Cans');
      expect(decoded[0].preampDb, -1.5);
      expect(decoded[1].name, 'Late Night');
      expect(decoded[1].preampDb, 2.0);

      final loaded = EqualizerConfig.fromPreset(
        'late night',
        enabled: true,
        customPresets: decoded,
      );
      expect(loaded.enabled, isTrue);
      expect(loaded.presetName, 'Late Night');
      expect(loaded.preampDb, 2.0);
      expect(loaded.bandGainsDb[4], 2.0);

      final roundTripped = EqualizerConfig.fromJson(loaded.toJson());
      expect(roundTripped, loaded);

      expect(decodeCustomEqualizerPresets('not valid json'), isEmpty);
      expect(decodeCustomEqualizerPresets(null), isEmpty);
    });
  });

  group('A-B Loop pure transitions & PlaybackController runtime', () {
    test('computeNextAbLoopToggle follows A -> B (swap if B < A) -> clear', () {
      final step1 = computeNextAbLoopToggle(
        currentStart: null,
        currentEnd: null,
        position: const Duration(seconds: 25),
        duration: const Duration(seconds: 180),
      );
      expect(step1.start, const Duration(seconds: 25));
      expect(step1.end, isNull);

      // Tapping B earlier than A swaps them cleanly:
      final step2 = computeNextAbLoopToggle(
        currentStart: step1.start,
        currentEnd: step1.end,
        position: const Duration(seconds: 10),
        duration: const Duration(seconds: 180),
      );
      expect(step2.start, const Duration(seconds: 10));
      expect(step2.end, const Duration(seconds: 25));

      // 3rd tap clears:
      final step3 = computeNextAbLoopToggle(
        currentStart: step2.start,
        currentEnd: step2.end,
        position: const Duration(seconds: 15),
        duration: const Duration(seconds: 180),
      );
      expect(step3.start, isNull);
      expect(step3.end, isNull);
    });

    test('PlaybackController loops from B back to A, clears on track change, and forwards DSP config', () async {
      final fake = FakePlayerService();
      final ctrl = PlaybackController(
        player: fake,
        getServer: () => const ServerConfig(
          id: 'srv-1',
          name: 'Test',
          baseUrl: 'https://example.com',
          username: 'u',
          authMode: AuthMode.token,
          credential: 'p',
        ),
        getClient: () => null,
        getQualityPreset: () => AudioQualityPreset.max,
        getReplayGainMode: () => ReplayGainMode.off,
        getGaplessEnabled: () => true,
      );
      addTearDown(ctrl.dispose);

      await ctrl.playTracks([_track('t1'), _track('t2')]);
      fake.simulatePosition(const Duration(seconds: 12));
      await Future<void>.delayed(Duration.zero);

      // 1st tap sets A = 12s
      ctrl.toggleAbLoopPoint();
      expect(ctrl.state.abLoopStart, const Duration(seconds: 12));
      expect(ctrl.state.abLoopEnd, isNull);
      expect(ctrl.state.isAbLoopActive, isFalse);

      // 2nd tap at 30s sets B = 30s and activates loop
      fake.simulatePosition(const Duration(seconds: 30));
      await Future<void>.delayed(Duration.zero);
      ctrl.toggleAbLoopPoint();
      expect(ctrl.state.abLoopStart, const Duration(seconds: 12));
      expect(ctrl.state.abLoopEnd, const Duration(seconds: 30));
      expect(ctrl.state.isAbLoopActive, isTrue);

      // Reaching B while playing seeks cleanly back to A
      final seeksBefore = fake.seekCount;
      fake.simulatePosition(const Duration(seconds: 31));
      await Future<void>.delayed(Duration.zero);
      expect(fake.seekCount, greaterThan(seeksBefore));
      expect(fake.position, const Duration(seconds: 12));

      // Track change auto-clears A-B loop
      fake.simulateAutoAdvance(1);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.state.abLoopStart, isNull);
      expect(ctrl.state.abLoopEnd, isNull);
      expect(ctrl.state.isAbLoopActive, isFalse);

      // DSP config forwarding
      const dsp = AudioDspConfig(
        audioExclusiveMode: true,
        skipSilence: true,
        monoDownmix: true,
        stereoBalance: -0.4,
        pitchSemitones: 1.5,
      );
      await ctrl.setDspConfig(dsp);
      expect(fake.dspConfig, dsp);
    });
  });

  group('Mobile setGapless & dual-deck overlapping crossfade', () {
    test('setGapless(false) uses single-item progression and applies ReplayGain before next track', () async {
      final primary = _MockAudioPlayer();
      final handler = KikiteMobileAudioHandler(player: primary);
      final service = MobileAudioPlayerService(
        getActiveServer: () => null,
        handler: handler,
        isAndroidOverride: false,
        isIosOverride: false,
      );
      addTearDown(service.dispose);

      await service.setGapless(false);
      await service.setReplayGain(ReplayGainMode.track);
      final s1 = _source('1', replayGain: const ReplayGainInfo(trackGain: 0.0));
      final s2 = _source('2', replayGain: const ReplayGainInfo(trackGain: -6.0));
      final s3 = _source('3');

      await service.openPlaylist([s1, s2, s3], initialIndex: 0, play: true);
      expect(primary.audioSources.length, 1);
      expect(service.currentIndex, 0);

      final indexEvents = <EngineIndexEvent>[];
      final completedEvents = <bool>[];
      final idxSub = service.indexStream.listen(indexEvents.add);
      final compSub = service.completedStream.listen(completedEvents.add);
      addTearDown(() async {
        await idxSub.cancel();
        await compSub.cancel();
      });

      primary.callLog.clear();
      primary.emitCompleted();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(completedEvents, isEmpty);
      expect(service.currentIndex, 1);
      expect(primary.audioSources.length, 1);
      expect(indexEvents.any((e) => e.index == 1 && e.uid == 'uid-2'), isTrue);

      // Verify ReplayGain setVolume happened strictly BEFORE setAudioSources for track 2!
      final volIdx = primary.callLog.indexWhere((c) => c.startsWith('setVolume:0.50'));
      final loadIdx = primary.callLog.indexWhere((c) => c.startsWith('setAudioSources:'));
      expect(volIdx, greaterThanOrEqualTo(0));
      expect(loadIdx, greaterThan(volIdx));

      // Toggling gapless back ON expands surrounding sources seamlessly:
      await service.setGapless(true);
      expect(primary.audioSources.length, 3);
      expect(service.currentIndex, 1);
    });

    test('Mobile dual-deck crossfade prepares standby, ramps overlap, swaps cleanly, and cancels on pause', () async {
      final primary = _MockAudioPlayer();
      final createdStandbys = <_MockAudioPlayer>[];
      final handler = KikiteMobileAudioHandler(player: primary);
      final service = MobileAudioPlayerService(
        getActiveServer: () => null,
        handler: handler,
        isAndroidOverride: false,
        isIosOverride: false,
        standbyPlayerFactory: () {
          final p = _MockAudioPlayer();
          createdStandbys.add(p);
          return p;
        },
      );
      addTearDown(service.dispose);

      expect(service.supportsDualDeckCrossfade, isTrue);
      final s1 = _source('1');
      final s2 = _source('2', replayGain: const ReplayGainInfo(trackGain: -6.0));
      await service.setReplayGain(ReplayGainMode.track);
      await service.openPlaylist([s1, s2], initialIndex: 0, play: true);

      // Prepare standby deck -> starts at volume 0.0
      final prepared = await service.prepareCrossfadeDeck([s1, s2], nextIndex: 1);
      expect(prepared, isTrue);
      expect(createdStandbys.length, 1);
      final standby = createdStandbys.first;
      expect(standby.volume, 0.0);

      // Start overlap & ramp multipliers
      final started = await service.startCrossfadeOverlap(
        outgoingMultiplier: 0.9,
        incomingMultiplier: 0.2,
      );
      expect(started, isTrue);
      expect(standby.playing, isTrue);

      await service.setDualDeckCrossfadeMultipliers(
        outgoingMultiplier: 0.4,
        incomingMultiplier: 0.8,
      );
      expect(primary.volume, closeTo(0.4, 1e-3));
      // Track 2 has -6 dB ReplayGain (~0.501), so 0.8 * 0.501 ~= 0.401
      expect(standby.volume, closeTo(0.8 * math.pow(10.0, -6.0 / 20.0), 1e-2));

      // Commit swap transfers playback to standby and disposes primary
      final swapped = await service.commitCrossfadeSwap();
      expect(swapped, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(primary.disposed, isTrue);
      expect(standby.volume, closeTo(math.pow(10.0, -6.0 / 20.0), 1e-2));

      // Prepare another standby deck and verify pause immediately cleans it up
      final prepared2 = await service.prepareCrossfadeDeck([s1, s2], nextIndex: 0);
      expect(prepared2, isTrue);
      expect(createdStandbys.length, 2);
      final standby2 = createdStandbys[1];
      await service.pause();
      expect(standby2.disposed, isTrue);
    });
  });
}
