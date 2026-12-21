import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/audio/visualizer_config.dart';

void main() {
  group('computeWebVisualizerBands volume invariance', () {
    List<double> makeSpectrumDb(double volume) {
      final volDb = 20.0 * math.log(volume) / math.ln10;
      return List<double>.generate(1024, (k) {
        if (k == 0) return double.negativeInfinity;
        // Realistic pink-ish spectrum with peaks in bass, mids, and highs.
        final baseDb = -26.0 - 8.0 * (k / 1024.0) + (k % 17 == 0 ? 10.0 : 0.0);
        return baseDb + volDb;
      });
    }

    test('produces identical bands across element volumes 1.0 down to 0.005', () {
      final reference = computeWebVisualizerBands(
        makeSpectrumDb(1.0),
        sampleRate: 48000.0,
        elementVolume: 1.0,
      );
      expect(reference, hasLength(64));
      expect(reference.reduce(math.max), greaterThan(0.5));

      for (final vol in const [0.75, 0.5, 0.25, 0.1, 0.02, 0.005]) {
        final bands = computeWebVisualizerBands(
          makeSpectrumDb(vol),
          sampleRate: 48000.0,
          elementVolume: vol,
        );
        for (var i = 0; i < reference.length; i++) {
          expect(
            bands[i],
            closeTo(reference[i], 1e-6),
            reason: 'Band $i diverged at elementVolume=$vol',
          );
        }
      }
    });

    test('returns all zeros when muted or elementVolume is 0', () {
      final bands = computeWebVisualizerBands(
        List<double>.filled(1024, double.negativeInfinity),
        sampleRate: 48000.0,
        elementVolume: 0.0,
      );
      expect(bands, everyElement(0.0));
    });
  });
}
