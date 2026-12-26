import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/audio/audio_dsp_settings.dart';
import 'package:kikite/core/audio/equalizer.dart';

void main() {
  group('LimiterConfig', () {
    test('defaults to enabled at -0.5 dBFS ceiling', () {
      const config = LimiterConfig();
      expect(config.enabled, isTrue);
      expect(config.ceilingDb, closeTo(-0.5, 1e-6));
      expect(config.ceilingLinear, closeTo(0.9441, 1e-3));
    });

    test('clamps out-of-range and non-finite values safely', () {
      const low = LimiterConfig(
        ceilingDb: -20.0,
        attackMs: -5.0,
        releaseMs: 1.0,
      );
      expect(low.ceilingDb, kMinLimiterCeilingDb);
      expect(low.attackMs, 0.1);
      expect(low.releaseMs, 5.0);

      const high = LimiterConfig(
        ceilingDb: 6.0,
        attackMs: 999.0,
        releaseMs: 5000.0,
      );
      expect(high.ceilingDb, kMaxLimiterCeilingDb);
      expect(high.attackMs, 80.0);
      expect(high.releaseMs, 1000.0);

      const nan = LimiterConfig(
        ceilingDb: double.nan,
        attackMs: double.infinity,
        releaseMs: double.negativeInfinity,
      );
      expect(nan.ceilingDb, kDefaultLimiterCeilingDb);
      expect(nan.attackMs, kDefaultLimiterAttackMs);
      expect(nan.releaseMs, kDefaultLimiterReleaseMs);
    });

    test('round-trips JSON cleanly', () {
      const original = LimiterConfig(
        enabled: false,
        ceilingDb: -1.5,
        attackMs: 2.5,
        releaseMs: 75.0,
      );
      final decoded = LimiterConfig.fromJson(original.toJson());
      expect(decoded, equals(original));
      expect(decoded.hashCode, equals(original.hashCode));
    });
  });

  group('NightModeDrcConfig', () {
    test('scales threshold, ratio, and makeup with strength', () {
      const gentle = NightModeDrcConfig(enabled: true, strength: 0.0);
      const medium = NightModeDrcConfig(enabled: true, strength: 0.6);
      const strong = NightModeDrcConfig(enabled: true, strength: 1.0);

      expect(gentle.thresholdDb, closeTo(-16.0, 1e-6));
      expect(strong.thresholdDb, closeTo(-30.0, 1e-6));
      expect(medium.thresholdDb, lessThan(gentle.thresholdDb));
      expect(medium.thresholdDb, greaterThan(strong.thresholdDb));

      expect(gentle.ratio, closeTo(2.0, 1e-6));
      expect(strong.ratio, closeTo(6.0, 1e-6));
      expect(strong.makeupDb, greaterThan(gentle.makeupDb));
    });

    test('clamps invalid strength values and round-trips JSON', () {
      const clamped = NightModeDrcConfig(enabled: true, strength: 2.5);
      expect(clamped.strength, 1.0);
      expect(
        NightModeDrcConfig.fromJson(clamped.toJson()),
        equals(clamped),
      );
    });
  });

  group('AudioDspSettings', () {
    test('serializes native MethodChannel args for Android and iOS', () {
      final settings = AudioDspSettings(
        equalizer: EqualizerConfig(
          enabled: true,
          presetName: EqualizerPresets.bassBoost,
          bandGainsDb: EqualizerPresets.gainsFor(EqualizerPresets.bassBoost),
          preampDb: 3.0,
        ),
        dsp: const AudioDspConfig(monoDownmix: true, stereoBalance: -0.25),
        limiter: const LimiterConfig(enabled: true, ceilingDb: -0.5),
        nightMode: const NightModeDrcConfig(enabled: true, strength: 0.75),
        replayGainBoostDb: 4.5,
      );

      final args = settings.toNativeMethodChannelArgs();
      expect(args['eqEnabled'], isTrue);
      expect((args['bandGainsDb'] as List<double>).length, 10);
      expect(args['preampDb'], 3.0);
      expect(args['replayGainBoostDb'], 4.5);
      expect(args['monoDownmix'], isTrue);
      expect(args['stereoBalance'], -0.25);
      expect(args['limiterEnabled'], isTrue);
      expect(args['limiterCeilingDb'], -0.5);
      expect(args['nightModeEnabled'], isTrue);
      expect(args['nightModeStrength'], 0.75);
    });

    test('zeroes preampDb in native args when EQ is disabled', () {
      final settings = AudioDspSettings(
        equalizer: EqualizerConfig(enabled: false, preampDb: 6.0),
      );
      expect(settings.toNativeMethodChannelArgs()['preampDb'], 0.0);
    });

    test('round-trips JSON accurately', () {
      final original = AudioDspSettings(
        equalizer: EqualizerConfig.fromPreset(
          EqualizerPresets.vocal,
          enabled: true,
          preampDb: -1.5,
        ),
        dsp: const AudioDspConfig(
          skipSilence: true,
          monoDownmix: true,
          stereoBalance: 0.4,
          pitchSemitones: -1.0,
        ),
        limiter: const LimiterConfig(enabled: true, ceilingDb: -1.0),
        nightMode: const NightModeDrcConfig(enabled: true, strength: 0.8),
        replayGainBoostDb: 2.0,
      );
      final restored = AudioDspSettings.fromJson(original.toJson());
      expect(restored, equals(original));
    });
  });

  group('libmpv filter builders', () {
    test('buildMpvNightModeDrcFilter emits acompressor when enabled', () {
      expect(
        buildMpvNightModeDrcFilter(const NightModeDrcConfig(enabled: false)),
        isNull,
      );
      final filter = buildMpvNightModeDrcFilter(
        const NightModeDrcConfig(enabled: true, strength: 0.6),
      );
      expect(filter, isNotNull);
      expect(filter, startsWith('lavfi=[acompressor='));
      expect(filter, contains('threshold='));
      expect(filter, contains('ratio=4.40'));
      expect(filter, contains('detection=rms'));
      expect(filter, contains('link=average'));
    });

    test('buildMpvLimiterFilter emits alimiter with level=disabled', () {
      expect(
        buildMpvLimiterFilter(const LimiterConfig(enabled: false)),
        isNull,
      );
      final filter = buildMpvLimiterFilter(
        const LimiterConfig(enabled: true, ceilingDb: -0.5),
      );
      expect(
        filter,
        equals('lavfi=[alimiter=limit=0.9441:attack=1.0:release=50.0:level=disabled]'),
      );
    });

    test('buildFullMpvAudioFilterChain orders EQ -> DSP -> DRC -> Limiter -> Visualizer', () {
      final settings = AudioDspSettings(
        equalizer: EqualizerConfig(
          enabled: true,
          preampDb: 2.0,
          bandGainsDb: const <double>[4.0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        ),
        dsp: const AudioDspConfig(monoDownmix: true),
        nightMode: const NightModeDrcConfig(enabled: true, strength: 0.5),
        limiter: const LimiterConfig(enabled: true, ceilingDb: -0.5),
      );

      final chain = buildFullMpvAudioFilterChain(
        settings: settings,
        visualizerFilter: 'lavfi=[asplit]',
      );

      final volumeIdx = chain.indexOf('volume=2.0dB');
      final eqIdx = chain.indexOf('equalizer=f=32');
      final monoIdx = chain.indexOf('pan=mono');
      final drcIdx = chain.indexOf('acompressor=');
      final limIdx = chain.indexOf('alimiter=');
      final visIdx = chain.indexOf('asplit');

      expect(volumeIdx, greaterThanOrEqualTo(0));
      expect(eqIdx, greaterThan(volumeIdx));
      expect(monoIdx, greaterThan(eqIdx));
      expect(drcIdx, greaterThan(monoIdx));
      expect(limIdx, greaterThan(drcIdx));
      expect(visIdx, greaterThan(limIdx));
    });

    test('buildFullMpvAudioFilterChain returns empty string when everything is off', () {
      const settings = AudioDspSettings(
        limiter: LimiterConfig(enabled: false),
        nightMode: NightModeDrcConfig(enabled: false),
      );
      expect(buildFullMpvAudioFilterChain(settings: settings), isEmpty);
    });
  });
}
