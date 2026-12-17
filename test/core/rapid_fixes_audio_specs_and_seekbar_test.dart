import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/api/subsonic_models.dart';
import 'package:kikite/core/audio/playback_controller.dart';
import 'package:kikite/core/audio/playback_quality.dart';
import 'package:kikite/features/workspace/modules/seekbar_module.dart';
import 'package:kikite/features/workspace/modules/workspace_tile_colors.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

void main() {
  Track makeFlacTrack() => const Track(
        id: 't1',
        title: 'Test Track',
        artist: 'Test Artist',
        album: 'Test Album',
        duration: 210,
        suffix: 'flac',
        bitRate: 1024,
        size: 32 * 1024 * 1024,
      );

  group('resolveEffectiveAudioSpecs & formatters', () {
    test('uses transcoded format and measured bitrate when transcoding', () {
      final track = makeFlacTrack();
      const pb = PlaybackState(
        effectiveQuality: ResolvedQuality(
          source: PlaybackSource.stream,
          effectiveFormat: 'opus',
          effectiveBitrate: 192,
          requestFormat: 'opus',
          requestMaxBitRate: 192,
        ),
        measuredAudioBitrate: 184,
      );

      final resolved = resolveEffectiveAudioSpecs(track, pb);
      expect(resolved.isTranscoding, isTrue);
      expect(resolved.codec, 'OPUS');
      expect(resolved.bitrate, 184);

      expect(formatBadgeAudioSpecs(track, pb), 'OPUS · 184 kbps');
      expect(formatInlineAudioSpecs(track, pb), 'OPUS · 184 kbps');
    });

    test('falls back to requested maxBitRate when measured bitrate not yet available', () {
      final track = makeFlacTrack();
      const pb = PlaybackState(
        effectiveQuality: ResolvedQuality(
          source: PlaybackSource.stream,
          effectiveFormat: 'aac',
          effectiveBitrate: 256,
          requestFormat: 'aac',
          requestMaxBitRate: 256,
        ),
      );

      final resolved = resolveEffectiveAudioSpecs(track, pb);
      expect(resolved.isTranscoding, isTrue);
      expect(resolved.codec, 'AAC');
      expect(resolved.bitrate, 256);
      expect(formatBadgeAudioSpecs(track, pb), 'AAC · 256 kbps');
      expect(formatInlineAudioSpecs(track, pb), 'AAC · 256 kbps');
    });

    test('shows lossless source specs when direct playing raw stream', () {
      final track = makeFlacTrack();
      const pb = PlaybackState(
        effectiveQuality: ResolvedQuality(
          source: PlaybackSource.stream,
          effectiveFormat: 'flac',
          effectiveBitrate: 1024,
          requestFormat: 'raw',
          requestMaxBitRate: null,
        ),
      );

      final resolved = resolveEffectiveAudioSpecs(track, pb);
      expect(resolved.isTranscoding, isFalse);
      expect(resolved.codec, 'FLAC');
      expect(resolved.bitrate, 1024);

      expect(formatBadgeAudioSpecs(track, pb), 'FLAC · 1024 kbps');
      expect(formatInlineAudioSpecs(track, pb), 'FLAC · 1024 kbps · 32.0 MB');
    });
  });

  group('EdgeToEdgeSliderTrackShape', () {
    testWidgets('spans full parent width with zero horizontal inset', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                height: 40,
                child: SliderTheme(
                  data: const SliderThemeData(
                    trackHeight: 4,
                    trackShape: EdgeToEdgeSliderTrackShape(),
                    overlayShape: RoundSliderOverlayShape(overlayRadius: 12),
                  ),
                  child: Slider(
                    value: 0.5,
                    padding: EdgeInsets.zero,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final sliderBox = tester.renderObject<RenderBox>(find.byType(Slider));
      const shape = EdgeToEdgeSliderTrackShape();
      final rect = shape.getPreferredRect(
        parentBox: sliderBox,
        sliderTheme: const SliderThemeData(
          trackHeight: 4,
          overlayShape: RoundSliderOverlayShape(overlayRadius: 12),
        ),
      );

      expect(rect.left, 0.0);
      expect(rect.right, sliderBox.size.width);
      expect(rect.width, 300.0);
      expect(rect.height, 4.0);
    });
  });
}
