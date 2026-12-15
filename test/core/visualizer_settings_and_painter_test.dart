import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/app/providers.dart';
import 'package:kikite/core/audio/visualizer_config.dart';
import 'package:kikite/core/persistence/app_database.dart';
import 'package:kikite/features/player/ambient_visualizer.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_player_service.dart';

void main() {
  group('Visualizer config math & clamping', () {
    test('clamps all parameters within valid bounds', () {
      expect(clampVisualizerBarCount(1), kMinVisualizerBarCount);
      expect(clampVisualizerBarCount(12), 12);
      expect(clampVisualizerBarCount(512), 512);
      expect(clampVisualizerBarCount(4096), kMaxVisualizerBarCount);

      expect(clampVisualizerSensitivity(0.1), kMinVisualizerSensitivity);
      expect(clampVisualizerSensitivity(1.5), 1.5);
      expect(clampVisualizerSensitivity(5.0), kMaxVisualizerSensitivity);
      expect(
        clampVisualizerSensitivity(double.nan),
        kDefaultVisualizerSensitivity,
      );

      expect(clampVisualizerSmoothing(-0.5), kMinVisualizerSmoothing);
      expect(clampVisualizerSmoothing(0.75), 0.75);
      expect(clampVisualizerSmoothing(2.0), kMaxVisualizerSmoothing);
      expect(
        clampVisualizerSmoothing(double.infinity),
        kDefaultVisualizerSmoothing,
      );

      expect(clampVisualizerBarGap(-1.0), kMinVisualizerBarGap);
      expect(clampVisualizerBarGap(4.5), 4.5);
      expect(clampVisualizerBarGap(12.0), kMaxVisualizerBarGap);

      expect(normalizeVisualizerStyle('mirrored'), kVisualizerStyleMirrored);
      expect(normalizeVisualizerStyle('bars'), kVisualizerStyleBars);
      expect(normalizeVisualizerStyle('unknown'), kVisualizerStyleBars);
      expect(normalizeVisualizerStyle(null), kVisualizerStyleBars);
    });

    test('maps smoothing 0..1 to snappy..smooth attack/decay rates', () {
      final snappy = visualizerRatesForSmoothing(0.0);
      final mid = visualizerRatesForSmoothing(0.5);
      final smooth = visualizerRatesForSmoothing(1.0);

      expect(snappy.attackRate, closeTo(38.0, 0.01));
      expect(snappy.decayRate, closeTo(14.0, 0.01));
      expect(smooth.attackRate, closeTo(8.0, 0.01));
      expect(smooth.decayRate, closeTo(2.5, 0.01));
      expect(mid.attackRate, lessThan(snappy.attackRate));
      expect(mid.attackRate, greaterThan(smooth.attackRate));
      expect(mid.decayRate, lessThan(snappy.decayRate));
      expect(mid.decayRate, greaterThan(smooth.decayRate));
    });

    test('cosine resampling smoothly upsamples 64 bands to 1024 bars', () {
      final incoming = List<double>.generate(
        64,
        (i) => 0.5 + 0.4 * math.sin(i * 0.25),
      );
      final target = List<double>.filled(1024, 0.0);
      resampleVisualizerBandsCosine(incoming, target, sensitivity: 1.25);

      for (final v in target) {
        expect(v, inInclusiveRange(0.0, 1.0));
      }
      // Endpoints match scaled incoming endpoints.
      expect(
        target.first,
        closeTo((incoming.first * 1.25).clamp(0.0, 1.0), 1e-6),
      );
      expect(
        target.last,
        closeTo((incoming.last * 1.25).clamp(0.0, 1.0), 1e-6),
      );
    });

    test('nearestVisualizerBarCountStopIndex snaps cleanly in log space', () {
      expect(nearestVisualizerBarCountStopIndex(12), 0);
      expect(
        nearestVisualizerBarCountStopIndex(1024),
        kVisualizerBarCountStops.length - 1,
      );
      expect(
        kVisualizerBarCountStops[nearestVisualizerBarCountStopIndex(24)],
        24,
      );
      expect(
        kVisualizerBarCountStops[nearestVisualizerBarCountStopIndex(256)],
        256,
      );
    });
  });

  group('Visualizer settings persistence & clamping', () {
    test('persists, clamps, reloads, and resets all 6 visualizer settings', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final fakePlayer = FakePlayerService();
      addTearDown(fakePlayer.dispose);

      ProviderContainer makeContainer() => ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          playerServiceProvider.overrideWithValue(fakePlayer),
          activeServerProvider.overrideWithValue(null),
        ],
      );

      final c1 = makeContainer();
      addTearDown(c1.dispose);
      c1.read(settingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final notifier = c1.read(settingsProvider.notifier);
      // Verify defaults.
      var s = c1.read(settingsProvider);
      expect(s.visualizerBarCount, 24);
      expect(s.visualizerSensitivity, 1.0);
      expect(s.visualizerSmoothing, 0.5);
      expect(s.visualizerBarGap, 3.0);
      expect(s.visualizerStyle, 'bars');
      expect(s.visualizerPeakHold, isFalse);

      // Verify clamping on out-of-range setters.
      await notifier.setVisualizerBarCount(9999);
      await notifier.setVisualizerSensitivity(5.5);
      await notifier.setVisualizerSmoothing(-2.0);
      await notifier.setVisualizerBarGap(20.0);
      await notifier.setVisualizerStyle('invalid_style');
      await notifier.setVisualizerPeakHold(true);

      s = c1.read(settingsProvider);
      expect(s.visualizerBarCount, 1024);
      expect(s.visualizerSensitivity, 2.0);
      expect(s.visualizerSmoothing, 0.0);
      expect(s.visualizerBarGap, 6.0);
      expect(s.visualizerStyle, 'bars');
      expect(s.visualizerPeakHold, isTrue);

      // Set custom valid values and verify reload persistence.
      await notifier.setVisualizerBarCount(256);
      await notifier.setVisualizerSensitivity(1.35);
      await notifier.setVisualizerSmoothing(0.8);
      await notifier.setVisualizerBarGap(1.5);
      await notifier.setVisualizerStyle('mirrored');
      await notifier.setVisualizerPeakHold(true);

      final c2 = makeContainer();
      addTearDown(c2.dispose);
      c2.read(settingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final reloaded = c2.read(settingsProvider);
      expect(reloaded.visualizerBarCount, 256);
      expect(reloaded.visualizerSensitivity, closeTo(1.35, 0.001));
      expect(reloaded.visualizerSmoothing, closeTo(0.8, 0.001));
      expect(reloaded.visualizerBarGap, closeTo(1.5, 0.001));
      expect(reloaded.visualizerStyle, 'mirrored');
      expect(reloaded.visualizerPeakHold, isTrue);

      // Verify clamping when loading corrupt/out-of-range persisted values.
      await db.setSetting('player.visualizerBarCount', '2');
      await db.setSetting('player.visualizerSensitivity', '0.01');
      await db.setSetting('player.visualizerSmoothing', '9.9');
      await db.setSetting('player.visualizerBarGap', '-3.0');
      await db.setSetting('player.visualizerStyle', 'weird');
      await db.setSetting('player.visualizerPeakHold', 'false');

      final c3 = makeContainer();
      addTearDown(c3.dispose);
      c3.read(settingsProvider);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final clampedLoad = c3.read(settingsProvider);
      expect(clampedLoad.visualizerBarCount, 12);
      expect(clampedLoad.visualizerSensitivity, 0.5);
      expect(clampedLoad.visualizerSmoothing, 1.0);
      expect(clampedLoad.visualizerBarGap, 0.0);
      expect(clampedLoad.visualizerStyle, 'bars');
      expect(clampedLoad.visualizerPeakHold, isFalse);

      // Verify resetVisualizerDefaults restores all 6 defaults.
      await c2.read(settingsProvider.notifier).resetVisualizerDefaults();
      final reset = c2.read(settingsProvider);
      expect(reset.visualizerBarCount, 24);
      expect(reset.visualizerSensitivity, 1.0);
      expect(reset.visualizerSmoothing, 0.5);
      expect(reset.visualizerBarGap, 3.0);
      expect(reset.visualizerStyle, 'bars');
      expect(reset.visualizerPeakHold, isFalse);
    });
  });

  group('AmbientVisualizerPainter & AmbientVisualizerBar rendering', () {
    test(
      'paints 12, 24, 256, and 1024 bars in bars & mirrored styles with peakHold without throwing',
      () {
        for (final barCount in [12, 24, 256, 1024]) {
          for (final style in [kVisualizerStyleBars, kVisualizerStyleMirrored]) {
            final bands = List<double>.generate(
              barCount,
              (i) => (i % 17) / 16.0,
            );
            final peaks = List<double>.generate(
              barCount,
              (i) => math.min(1.0, bands[i] + 0.15),
            );
            final painter = AmbientVisualizerPainter(
              accentColor: const Color(0xFF4F8BFF),
              secondaryColor: const Color(0xFF9E6BFF),
              baselineColor: const Color(0x33FFFFFF),
              barCount: barCount,
              realBands: bands,
              peakBands: peaks,
              barGap: 3.0,
              style: style,
              peakHold: true,
            );

            for (final size in const [
              Size(200, 24),
              Size(400, 38),
              Size(1280, 120),
            ]) {
              final recorder = ui.PictureRecorder();
              final canvas = Canvas(recorder);
              expect(
                () => painter.paint(canvas, size),
                returnsNormally,
                reason: 'barCount=$barCount style=$style size=$size',
              );
              final picture = recorder.endRecording();
              picture.dispose();
            }
          }
        }
      },
    );

    testWidgets(
      'AmbientVisualizerBar renders & dynamically resizes across 12, 24, 256, 1024 bars in both styles with peakHold',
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

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 320,
                    child: AmbientVisualizerBar(
                      accentColor: Color(0xFF4F8BFF),
                      height: 40,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final notifier = container.read(settingsProvider.notifier);
        await notifier.setVisualizerPeakHold(true);

        final sampleBands = List<double>.generate(
          64,
          (i) => (0.2 + 0.7 * math.sin(i * 0.2).abs()).clamp(0.0, 1.0),
        );

        for (final barCount in [12, 24, 256, 1024]) {
          for (final style in [kVisualizerStyleBars, kVisualizerStyleMirrored]) {
            await notifier.setVisualizerBarCount(barCount);
            await notifier.setVisualizerStyle(style);
            fakePlayer.simulateVisualizerBands(sampleBands);
            await tester.pump(const Duration(milliseconds: 24));
            expect(tester.takeException(), isNull);
            expect(find.byType(AmbientVisualizerBar), findsOneWidget);
          }
        }
      },
    );
  });
}
