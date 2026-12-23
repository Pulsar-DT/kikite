import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/audio/media_kit_player_service.dart';
import 'package:kikite/core/audio/visualizer_config.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/features/player/ambient_visualizer.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('VisualizerConfig model & serialization', () {
    test('has backward-compatible defaults and valid constants', () {
      const cfg = VisualizerConfig();
      expect(cfg.barCount, kDefaultVisualizerBarCount);
      expect(cfg.sensitivity, kDefaultVisualizerSensitivity);
      expect(cfg.smoothing, kDefaultVisualizerSmoothing);
      expect(cfg.barGap, kDefaultVisualizerBarGap);
      expect(cfg.style, kVisualizerStyleBars);
      expect(cfg.peakHold, isFalse);
      expect(cfg.colorMode, kVisualizerColorModeAccent);
      expect(cfg.reflection, isTrue);

      expect(
        kVisualizerStyles,
        equals(const [
          'bars',
          'area',
          'led',
          'mirrored',
          'line',
          'radial',
          'waveform',
        ]),
      );
      expect(
        kVisualizerColorModes,
        equals(const ['accent', 'spectrum', 'heat']),
      );
    });

    test('normalizes styles and color modes cleanly', () {
      for (final style in kVisualizerStyles) {
        expect(normalizeVisualizerStyle(style), style);
        expect(normalizeVisualizerStyle('  ${style.toUpperCase()} '), style);
      }
      expect(normalizeVisualizerStyle('invalid'), kDefaultVisualizerStyle);
      expect(normalizeVisualizerStyle(null), kDefaultVisualizerStyle);

      for (final mode in kVisualizerColorModes) {
        expect(normalizeVisualizerColorMode(mode), mode);
        expect(normalizeVisualizerColorMode(' ${mode.toUpperCase()} '), mode);
      }
      expect(
        normalizeVisualizerColorMode('invalid'),
        kDefaultVisualizerColorMode,
      );
      expect(normalizeVisualizerColorMode(null), kDefaultVisualizerColorMode);
    });

    test('toMap / fromMap round-trips and clamps invalid values', () {
      const original = VisualizerConfig(
        barCount: 64,
        sensitivity: 1.4,
        smoothing: 0.35,
        barGap: 2.0,
        style: kVisualizerStyleArea,
        peakHold: true,
        colorMode: kVisualizerColorModeHeat,
        reflection: false,
      );

      final map = original.toMap();
      final decoded = VisualizerConfig.fromMap(map);
      expect(decoded, equals(original));
      expect(decoded.hashCode, equals(original.hashCode));

      // Out-of-range and unknown values clamp or fall back cleanly.
      final clamped = VisualizerConfig.fromMap(
        const <String, dynamic>{
          'barCount': 9999,
          'sensitivity': -5.0,
          'smoothing': 4.2,
          'barGap': 99.0,
          'style': 'bogus',
          'peakHold': 'true',
          'colorMode': 'unknown',
          'reflection': 0,
        },
        fallback: const VisualizerConfig(
          style: kVisualizerStyleLed,
          colorMode: kVisualizerColorModeSpectrum,
        ),
      );
      expect(clamped.barCount, kMaxVisualizerBarCount);
      expect(clamped.sensitivity, kMinVisualizerSensitivity);
      expect(clamped.smoothing, kMaxVisualizerSmoothing);
      expect(clamped.barGap, kMaxVisualizerBarGap);
      expect(clamped.style, kVisualizerStyleLed);
      expect(clamped.peakHold, isTrue);
      expect(clamped.colorMode, kVisualizerColorModeSpectrum);
      expect(clamped.reflection, isFalse);
    });

    test('copyWith clamps updated fields and preserves equality', () {
      const base = VisualizerConfig();
      final updated = base.copyWith(
        barCount: 5,
        sensitivity: 9.0,
        style: kVisualizerStyleLine,
        colorMode: kVisualizerColorModeSpectrum,
        peakHold: true,
        reflection: false,
      );
      expect(updated.barCount, kMinVisualizerBarCount);
      expect(updated.sensitivity, kMaxVisualizerSensitivity);
      expect(updated.style, kVisualizerStyleLine);
      expect(updated.colorMode, kVisualizerColorModeSpectrum);
      expect(updated.peakHold, isTrue);
      expect(updated.reflection, isFalse);
      expect(updated == base, isFalse);
    });
  });

  group('AmbientVisualizerPainter styles, color modes, and reflections', () {
    test(
      'paints all 5 styles x 3 color modes x reflection/peakHold across 12..1024 bars',
      () {
        for (final style in kVisualizerStyles) {
          for (final colorMode in kVisualizerColorModes) {
            for (final reflection in const [true, false]) {
              for (final barCount in const [12, 48, 256, 1024]) {
                final bands = List<double>.generate(
                  barCount,
                  (i) => (0.15 + 0.8 * math.sin(i * 0.25).abs()).clamp(0.0, 1.0),
                );
                final peaks = List<double>.generate(
                  barCount,
                  (i) => math.min(1.0, bands[i] + 0.12),
                );
                final painter = AmbientVisualizerPainter(
                  accentColor: const Color(0xFF4F8BFF),
                  secondaryColor: const Color(0xFF9E6BFF),
                  baselineColor: const Color(0x33FFFFFF),
                  barCount: barCount,
                  realBands: bands,
                  peakBands: peaks,
                  barGap: 2.0,
                  style: style,
                  peakHold: true,
                  colorMode: colorMode,
                  reflection: reflection,
                );

                for (final size in const [Size(220, 26), Size(960, 220)]) {
                  final recorder = ui.PictureRecorder();
                  final canvas = Canvas(recorder);
                  expect(
                    () => painter.paint(canvas, size),
                    returnsNormally,
                    reason:
                        'style=$style colorMode=$colorMode reflection=$reflection barCount=$barCount size=$size',
                  );
                  final picture = recorder.endRecording();
                  picture.dispose();
                }
              }
            }
          }
        }
      },
    );

    testWidgets(
      'AmbientVisualizerBar honors configOverride and fillAvailableHeight',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final fakePlayer = FakePlayerService()
          ..supportsRealVisualizerValue = true;
        addTearDown(fakePlayer.dispose);

        final container = ProviderContainer(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            playerServiceProvider.overrideWithValue(fakePlayer),
            activeServerProvider.overrideWithValue(null),
          ],
        );
        addTearDown(container.dispose);

        const override = VisualizerConfig(
          barCount: 48,
          style: kVisualizerStyleLed,
          colorMode: kVisualizerColorModeHeat,
          peakHold: true,
          reflection: true,
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 600,
                  height: 240,
                  child: AmbientVisualizerBar(
                    accentColor: Color(0xFF4F8BFF),
                    configOverride: override,
                    fillAvailableHeight: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        fakePlayer.simulateVisualizerBands(List<double>.filled(64, 0.85));
        await tester.pump(const Duration(milliseconds: 32));
        expect(tester.takeException(), isNull);

        // Verify full-bleed height expansion instead of default 26px cap.
        final renderSize = tester.getSize(find.byType(AmbientVisualizerBar));
        expect(renderSize.width, closeTo(600, 0.1));
        expect(renderSize.height, closeTo(240, 0.1));

        // Drop signal to silence and pump frames so gravity peak hold decays cleanly.
        fakePlayer.simulateVisualizerBands(List<double>.filled(64, 0.0));
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('16-band desktop spectral extraction & dynamic range', () {
    test('isolates 16-band lavfi channels (3..18) into 64 smooth bands', () {
      // Sub-bass + bass hot (channels 3..6), mids & highs silent.
      final bassMeta = <String, dynamic>{
        'lavfi.astats.Overall.RMS_level': '-16.0',
        'lavfi.astats.Overall.Peak_level': '-10.0',
        'lavfi.astats.1.RMS_level': '-16.0',
        'lavfi.astats.2.RMS_level': '-16.0',
        for (var ch = 3; ch <= 18; ch++)
          'lavfi.astats.$ch.RMS_level': ch <= 5 ? '-12.0' : '-inf',
        for (var ch = 3; ch <= 5; ch++) 'lavfi.astats.$ch.Peak_level': '-7.0',
      };

      final bass64 = MediaKitPlayerService.computeVisualizerBandsFromAstats(
        bassMeta,
        bandCount: 64,
      );
      expect(bass64.length, 64);
      expect(bass64.every((v) => v >= 0.0 && v <= 1.0), isTrue);

      final lowAvg = bass64.sublist(0, 10).reduce((a, b) => a + b) / 10;
      final midAvg = bass64.sublist(26, 38).reduce((a, b) => a + b) / 12;
      final highAvg = bass64.sublist(52, 64).reduce((a, b) => a + b) / 12;
      expect(lowAvg, greaterThan(0.55));
      expect(midAvg, lessThan(0.05));
      expect(highAvg, lessThan(0.05));

      // Upper-mid / treble hot (channels 14..18), bass silent.
      final trebleMeta = <String, dynamic>{
        'lavfi.astats.Overall.RMS_level': '-16.0',
        'lavfi.astats.Overall.Peak_level': '-10.0',
        'lavfi.astats.1.RMS_level': '-16.0',
        'lavfi.astats.2.RMS_level': '-16.0',
        for (var ch = 3; ch <= 18; ch++)
          'lavfi.astats.$ch.RMS_level': ch >= 15 ? '-14.0' : '-inf',
        for (var ch = 15; ch <= 18; ch++) 'lavfi.astats.$ch.Peak_level': '-9.0',
      };
      final treble64 = MediaKitPlayerService.computeVisualizerBandsFromAstats(
        trebleMeta,
        bandCount: 64,
      );
      final trebleLow = treble64.sublist(0, 12).reduce((a, b) => a + b) / 12;
      final trebleHigh = treble64.sublist(52, 64).reduce((a, b) => a + b) / 12;
      expect(trebleHigh, greaterThan(0.55));
      expect(trebleLow, lessThan(0.05));
    });

    test('quiet intros stay calm instead of pegging at 75%', () {
      final envelope = VisualizerEnvelopeState();
      final quietIntroMeta = <String, dynamic>{
        'lavfi.astats.Overall.RMS_level': '-38.0',
        'lavfi.astats.Overall.Peak_level': '-32.0',
        'lavfi.astats.1.RMS_level': '-38.0',
        'lavfi.astats.2.RMS_level': '-38.0',
        for (var ch = 3; ch <= 18; ch++) ...{
          'lavfi.astats.$ch.RMS_level': '-40.0',
          'lavfi.astats.$ch.Peak_level': '-34.0',
        },
      };

      late List<double> bands;
      for (var i = 0; i < 12; i++) {
        bands = MediaKitPlayerService.computeVisualizerBandsFromAstats(
          quietIntroMeta,
          bandCount: 64,
          envelope: envelope,
        );
      }
      final maxVal = bands.reduce(math.max);
      final avgVal = bands.reduce((a, b) => a + b) / bands.length;
      expect(maxVal, lessThan(0.35));
      expect(avgVal, lessThan(0.25));
      expect(maxVal, greaterThan(0.02));
    });
  });

  group('VisualizerSyncQueue (Desktop PTS alignment)', () {
    test('extractFramePtsMod100 reads channel 19 for 16-band and channel 11 for 8-band', () {
      expect(
        VisualizerSyncQueue.extractFramePtsMod100({
          'lavfi.astats.18.RMS_level': '-20.0',
          'lavfi.astats.19.DC_offset': '0.123456',
        }),
        closeTo(12.3456, 1e-4),
      );
      expect(
        VisualizerSyncQueue.extractFramePtsMod100({
          'lavfi.astats.10.RMS_level': '-20.0',
          'lavfi.astats.11.DC_offset': '0.045000',
        }),
        closeTo(4.5, 1e-4),
      );
      // 16-band without channel 19 must not misread channel 11 (audio band).
      expect(
        VisualizerSyncQueue.extractFramePtsMod100({
          'lavfi.astats.11.DC_offset': '0.045000',
          'lavfi.astats.12.RMS_level': '-20.0',
        }),
        isNull,
      );
    });

    test('unwrapFramePtsSec handles 100s modular boundary seamlessly', () {
      expect(
        VisualizerSyncQueue.unwrapFramePtsSec(
          framePtsMod100: 0.15,
          currentStreamSec: 99.90,
        ),
        closeTo(100.15, 1e-6),
      );
      expect(
        VisualizerSyncQueue.unwrapFramePtsSec(
          framePtsMod100: 0.20,
          currentStreamSec: 299.95,
        ),
        closeTo(300.20, 1e-6),
      );
      expect(
        VisualizerSyncQueue.unwrapFramePtsSec(
          framePtsMod100: 99.95,
          currentStreamSec: 100.05,
        ),
        closeTo(99.95, 1e-6),
      );
    });

    test('buffers future AO frames and releases them at exact audible PTS', () {
      final queue = VisualizerSyncQueue();
      final quiet = List<double>.filled(64, 0.05);
      final hit = List<double>.filled(64, 0.95);

      // Filter graph runs ~250ms ahead of audible output.
      expect(
        queue.enqueue(
          framePtsMod100: 0.95,
          currentStreamSec: 0.70,
          bands: quiet,
        ),
        isTrue,
      );
      expect(
        queue.enqueue(
          framePtsMod100: 1.00,
          currentStreamSec: 0.75,
          bands: hit,
        ),
        isTrue,
      );
      // Duplicate poll of same chunk does not grow queue.
      expect(
        queue.enqueue(
          framePtsMod100: 1.001,
          currentStreamSec: 0.76,
          bands: hit,
        ),
        isTrue,
      );
      expect(queue.length, 2);

      // At t=0.80s, neither 0.95s nor 1.00s is audible yet.
      expect(queue.popReady(0.80), isNull);
      // At t=0.95s, quiet frame releases; hit at 1.00s still waits.
      expect(queue.popReady(0.95), same(quiet));
      expect(queue.popReady(0.97), isNull);
      // At t=0.995s (within 10ms display presentation lead of 1.00s), hit releases!
      expect(queue.popReady(0.995), same(hit));
      expect(queue.length, 0);

      // Backward seek clears stale future frames.
      queue.enqueue(framePtsMod100: 10.25, currentStreamSec: 10.00, bands: hit);
      expect(queue.length, 1);
      queue.enqueue(framePtsMod100: 2.25, currentStreamSec: 2.00, bands: quiet);
      expect(queue.length, 1);
      expect(queue.popReady(2.25), same(quiet));
    });
  });

  group('VisualizerLatencyDelayQueue (Web outputLatency alignment)', () {
    test('passes through immediately for low latency and delays accurately for Bluetooth', () {
      final q = VisualizerLatencyDelayQueue();
      final frameA = List<double>.filled(64, 0.2);
      final frameB = List<double>.filled(64, 0.9);

      // Low wired latency (< 14ms) -> immediate release.
      expect(
        q.pushAndPop(nowSec: 1.0, delaySec: 0.012, bands: frameA),
        same(frameA),
      );
      expect(q.length, 0);

      // High Bluetooth latency (200ms -> ~190ms net delay after 10ms display lead).
      expect(
        q.pushAndPop(nowSec: 2.00, delaySec: 0.20, bands: frameA),
        isNull,
      );
      expect(
        q.pushAndPop(nowSec: 2.05, delaySec: 0.20, bands: frameB),
        isNull,
      );
      // Still before 2.19s release time.
      expect(
        q.pushAndPop(nowSec: 2.15, delaySec: 0.20, bands: frameA),
        isNull,
      );
      // At 2.195s, frameA (scheduled for 2.19s) releases!
      expect(
        q.pushAndPop(nowSec: 2.195, delaySec: 0.20, bands: frameA),
        same(frameA),
      );
      // At 2.245s, frameB (scheduled for 2.24s) releases!
      expect(
        q.pushAndPop(nowSec: 2.245, delaySec: 0.20, bands: frameB),
        same(frameB),
      );
    });
  });
}
