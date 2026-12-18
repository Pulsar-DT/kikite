import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/audio/media_kit_player_service.dart';

void main() {
  group('MediaKitPlayerService lavfi audio filter fallback', () {
    test('isAudioFilterError detects libmpv lavfi and audio filter init failures', () {
      expect(
        MediaKitPlayerService.isAudioFilterError(
          'Audio filter initialized failed!',
        ),
        isTrue,
      );
      expect(
        MediaKitPlayerService.isAudioFilterError(
          'parsing the filter graph failed',
        ),
        isTrue,
      );
      expect(
        MediaKitPlayerService.isAudioFilterError(
          "Creating filter 'lavfi' failed.",
        ),
        isTrue,
      );
      expect(
        MediaKitPlayerService.isAudioFilterError('Failed to open http://...'),
        isFalse,
      );
    });

    test('Windows fallback steps quickly from 16-band -> astats-only -> null', () {
      final step1 = MediaKitPlayerService.nextVisualizerFilterOnError(
        MediaKitPlayerService.debugMultiBand16Filter,
        isWindows: true,
      );
      expect(step1, MediaKitPlayerService.debugAstatsOnlyFilter);

      final step2 = MediaKitPlayerService.nextVisualizerFilterOnError(
        step1,
        isWindows: true,
      );
      expect(step2, isNull);
    });

    test('Non-Windows fallback steps 16-band -> 8-band -> astats-only -> null', () {
      final step1 = MediaKitPlayerService.nextVisualizerFilterOnError(
        MediaKitPlayerService.debugMultiBand16Filter,
        isWindows: false,
      );
      expect(step1, MediaKitPlayerService.debugMultiBand8Filter);

      final step2 = MediaKitPlayerService.nextVisualizerFilterOnError(
        step1,
        isWindows: false,
      );
      expect(step2, MediaKitPlayerService.debugAstatsOnlyFilter);

      final step3 = MediaKitPlayerService.nextVisualizerFilterOnError(
        step2,
        isWindows: false,
      );
      expect(step3, isNull);
    });
  });
}
