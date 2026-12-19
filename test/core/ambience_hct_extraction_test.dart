import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:material_color_utilities/material_color_utilities.dart';

Uint8List _solidRgba(int r, int g, int b, {int size = 64}) {
  final out = Uint8List(size * size * 4);
  for (var i = 0; i < out.length; i += 4) {
    out[i] = r;
    out[i + 1] = g;
    out[i + 2] = b;
    out[i + 3] = 255;
  }
  return out;
}

Uint8List _splitRgba({
  required List<int> bgRgb,
  required List<int> fgRgb,
  required double fgFraction,
  int size = 64,
}) {
  final total = size * size;
  final fgCount = (total * fgFraction).round();
  final out = Uint8List(total * 4);
  for (var idx = 0; idx < total; idx++) {
    final rgb = idx < fgCount ? fgRgb : bgRgb;
    final i = idx * 4;
    out[i] = rgb[0];
    out[i + 1] = rgb[1];
    out[i + 2] = rgb[2];
    out[i + 3] = 255;
  }
  return out;
}

void main() {
  group('AmbienceExtractor HCT Material Color Utilities extraction', () {
    test('vivid covers preserve true perceptual hue and vibrancy', () {
      final vividCases = <String, List<int>>{
        'crimson': [225, 28, 48],
        'golden yellow': [255, 208, 0],
        'electric cyan': [0, 218, 245],
        'magenta': [232, 30, 148],
      };

      for (final entry in vividCases.entries) {
        final rgb = entry.value;
        final inputArgb = 0xFF000000 | (rgb[0] << 16) | (rgb[1] << 8) | rgb[2];
        final inputHct = Hct.fromInt(inputArgb);

        final palette = AmbienceExtractor.extractPaletteFromRgba(
          _solidRgba(rgb[0], rgb[1], rgb[2]),
        );
        final primaryHct = Hct.fromInt(palette.primary.toARGB32());

        expect(
          MathUtils.differenceDegrees(primaryHct.hue, inputHct.hue),
          lessThan(12.0),
          reason: '${entry.key} primary hue shifted too far',
        );
        expect(
          primaryHct.chroma,
          greaterThan(30.0),
          reason: '${entry.key} primary chroma collapsed',
        );
        expect(
          primaryHct.tone,
          inInclusiveRange(33.0, 55.0),
          reason: '${entry.key} primary tone outside backdrop range',
        );
        expect(palette.primary, isNot(equals(palette.secondary)));
      }

      // Golden yellow specifically should remain warm golden, not muddy dark brown.
      final yellowPalette = AmbienceExtractor.extractPaletteFromRgba(
        _solidRgba(255, 208, 0),
      );
      final yellowPrimaryHct = Hct.fromInt(yellowPalette.primary.toARGB32());
      final yellowPrimaryHsl = HSLColor.fromColor(yellowPalette.primary);
      expect(yellowPrimaryHct.tone, greaterThanOrEqualTo(52.0));
      expect(yellowPrimaryHsl.hue, inInclusiveRange(38.0, 62.0));
      expect(yellowPrimaryHsl.saturation, greaterThan(0.70));
    });

    test('mixed cover with dark background and vivid subject selects vivid subject', () {
      // 85% near-black background + 15% vivid coral-orange subject.
      final rgba = _splitRgba(
        bgRgb: [14, 14, 18],
        fgRgb: [242, 82, 46],
        fgFraction: 0.15,
      );
      final palette = AmbienceExtractor.extractPaletteFromRgba(rgba);
      final subjectHct = Hct.fromInt(const Color(0xFFF2522E).toARGB32());
      final primaryHct = Hct.fromInt(palette.primary.toARGB32());

      expect(
        MathUtils.differenceDegrees(primaryHct.hue, subjectHct.hue),
        lessThan(12.0),
      );
      expect(primaryHct.chroma, greaterThan(45.0));
      expect(palette.primary, isNot(equals(palette.secondary)));
    });

    test('mixed cover with two distinct vivid accents selects both as primary & secondary', () {
      // 70% dark charcoal + 18% electric cyan + 12% vivid magenta.
      const size = 64;
      const total = size * size;
      final out = Uint8List(total * 4);
      for (var idx = 0; idx < total; idx++) {
        final List<int> rgb;
        if (idx < (total * 0.18).round()) {
          rgb = [0, 210, 240];
        } else if (idx < (total * 0.30).round()) {
          rgb = [232, 36, 152];
        } else {
          rgb = [18, 18, 22];
        }
        final i = idx * 4;
        out[i] = rgb[0];
        out[i + 1] = rgb[1];
        out[i + 2] = rgb[2];
        out[i + 3] = 255;
      }

      final palette = AmbienceExtractor.extractPaletteFromRgba(out);
      final pHct = Hct.fromInt(palette.primary.toARGB32());
      final sHct = Hct.fromInt(palette.secondary.toARGB32());

      expect(pHct.chroma, greaterThan(35.0));
      expect(sHct.chroma, greaterThan(35.0));
      expect(
        MathUtils.differenceDegrees(pHct.hue, sHct.hue),
        greaterThanOrEqualTo(22.0),
      );
    });

    test('monochrome and black-and-white covers stay clean neutral without injecting blue', () {
      // High-contrast B&W cover (50% near-black, 40% white, 10% mid-gray).
      const size = 64;
      const total = size * size;
      final bw = Uint8List(total * 4);
      for (var idx = 0; idx < total; idx++) {
        final v = idx < total * 0.5
            ? 16
            : (idx < total * 0.9 ? 242 : 128);
        final i = idx * 4;
        bw[i] = v;
        bw[i + 1] = v;
        bw[i + 2] = v;
        bw[i + 3] = 255;
      }

      final palette = AmbienceExtractor.extractPaletteFromRgba(bw);
      final primaryHct = Hct.fromInt(palette.primary.toARGB32());
      final secondaryHct = Hct.fromInt(palette.secondary.toARGB32());
      final darkControlHct = Hct.fromInt(
        palette.controlsColor(false).toARGB32(),
      );
      final lightControlHct = Hct.fromInt(
        palette.controlsColor(true).toARGB32(),
      );

      expect(primaryHct.chroma, lessThanOrEqualTo(5.0));
      expect(secondaryHct.chroma, lessThanOrEqualTo(5.0));
      expect(darkControlHct.chroma, lessThanOrEqualTo(12.0));
      expect(lightControlHct.chroma, lessThanOrEqualTo(12.0));
      expect(palette.primary, isNot(equals(palette.secondary)));
    });

    test('controlsColor produces WCAG-contrasting Android media notification tones', () {
      final covers = [
        _solidRgba(225, 28, 48), // crimson
        _solidRgba(255, 208, 0), // golden yellow
        _solidRgba(0, 218, 245), // electric cyan
        _solidRgba(232, 30, 148), // magenta
        _solidRgba(128, 128, 128), // monochrome gray
      ];

      for (final rgba in covers) {
        final palette = AmbienceExtractor.extractPaletteFromRgba(rgba);
        final onDark = palette.controlsColor(false);
        final onLight = palette.controlsColor(true);

        final darkHct = Hct.fromInt(onDark.toARGB32());
        final lightHct = Hct.fromInt(onLight.toARGB32());

        // Dark UI control tone ~82 (strong contrast against dark ~T12 backdrop).
        expect(darkHct.tone, inInclusiveRange(79.0, 85.0));
        expect(Contrast.ratioOfTones(darkHct.tone, 12.0), greaterThan(4.5));

        // Light UI control tone ~40 (strong contrast against light ~T98 surface).
        expect(lightHct.tone, inInclusiveRange(37.0, 43.0));
        expect(Contrast.ratioOfTones(lightHct.tone, 98.0), greaterThan(4.5));
      }
    });

    test('empty or transparent RGBA returns deterministic fallback palette', () {
      final empty = AmbienceExtractor.extractPaletteFromRgba(Uint8List(0));
      expect(empty.primary, const Color(0xFF1A343B));
      expect(empty.secondary, const Color(0xFF131824));

      final transparent = Uint8List.fromList([
        255, 0, 0, 0,
        0, 255, 0, 64,
      ]);
      final fallback = AmbienceExtractor.extractPaletteFromRgba(transparent);
      expect(fallback.primary, const Color(0xFF1A343B));
      expect(fallback.secondary, const Color(0xFF131824));
    });
  });
}
