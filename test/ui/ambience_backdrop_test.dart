import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/theme/ambience.dart';
import 'package:kikite/core/theme/app_theme.dart';
import 'package:kikite/core/theme/tokens.dart';
import 'package:material_ui/material_ui.dart';

class _MountTracker extends StatefulWidget {
  const _MountTracker({
    required this.onMount,
    required this.onDispose,
    required this.label,
  });

  final VoidCallback onMount;
  final VoidCallback onDispose;
  final String label;

  @override
  State<_MountTracker> createState() => _MountTrackerState();
}

class _MountTrackerState extends State<_MountTracker> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(child: Text(widget.label));
}

Future<ui.Image> _solidImage(Color color, {int size = 4}) {
  final bytes = Uint8List(size * size * 4);
  final r = (color.r * 255).round();
  final g = (color.g * 255).round();
  final b = (color.b * 255).round();
  final a = (color.a * 255).round();
  for (var i = 0; i < bytes.length; i += 4) {
    bytes[i] = r;
    bytes[i + 1] = g;
    bytes[i + 2] = b;
    bytes[i + 3] = a;
  }
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    bytes,
    size,
    size,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}

Finder _backdropCustomPaint() => find.descendant(
  of: find.byType(AmbienceBackdrop),
  matching: find.byType(CustomPaint),
);

Widget _wrap({
  required AmbienceStyle style,
  required AmbiencePalette? palette,
  required Widget child,
  bool isDesktop = true,
  bool fullBleed = false,
  AppThemeMode themeMode = AppThemeMode.dark,
}) {
  return MaterialApp(
    theme: buildAppTheme(themeMode, AppAccent.teal),
    home: SizedBox(
      width: 1280,
      height: 720,
      child: AmbienceBackdrop(
        style: style,
        palette: palette,
        isDesktop: isDesktop,
        fullBleed: fullBleed,
        child: child,
      ),
    ),
  );
}

void main() {
  const paletteA = AmbiencePalette(
    Color(0xFF1F4B6E),
    Color(0xFF6B2D5C),
    imageUrl: 'mock://cover-a',
  );
  const paletteB = AmbiencePalette(
    Color(0xFF2E6B4E),
    Color(0xFF8C4A27),
    imageUrl: 'mock://cover-b',
  );

  testWidgets(
    'smoothly fades out to AmbienceStyle.none and null palette without unmounting child',
    (tester) async {
      var mountCount = 0;
      var disposeCount = 0;

      final trackedChild = _MountTracker(
        label: 'Route Content',
        onMount: () => mountCount++,
        onDispose: () => disposeCount++,
      );

      await tester.pumpWidget(
        _wrap(
          style: AmbienceStyle.gradient,
          palette: paletteA,
          child: trackedChild,
        ),
      );
      await tester.pumpAndSettle();

      expect(_backdropCustomPaint(), findsOneWidget);
      expect(mountCount, 1);
      expect(disposeCount, 0);

      // Transition to AmbienceStyle.none + null palette (like navigating Home -> Library)
      await tester.pumpWidget(
        _wrap(style: AmbienceStyle.none, palette: null, child: trackedChild),
      );

      // Mid-fade: CustomPaint must still be mounted to render the smooth fade-out
      await tester.pump(const Duration(milliseconds: 250));
      expect(_backdropCustomPaint(), findsOneWidget);
      expect(mountCount, 1);
      expect(disposeCount, 0);

      // After fade-out completes: CustomPaint is skipped, child remains mounted
      await tester.pumpAndSettle();
      expect(_backdropCustomPaint(), findsNothing);
      expect(mountCount, 1);
      expect(disposeCount, 0);

      // Transition back from none/null to active palette: fades in smoothly
      await tester.pumpWidget(
        _wrap(
          style: AmbienceStyle.gradient,
          palette: paletteB,
          child: trackedChild,
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(_backdropCustomPaint(), findsOneWidget);

      await tester.pumpAndSettle();
      expect(_backdropCustomPaint(), findsOneWidget);
      expect(mountCount, 1);
      expect(disposeCount, 0);
    },
  );

  testWidgets(
    'smoothly crossfades palettes across gradient, solid, and blur without unmounting child',
    (tester) async {
      var mountCount = 0;
      var disposeCount = 0;

      final trackedChild = _MountTracker(
        label: 'Stable Child',
        onMount: () => mountCount++,
        onDispose: () => disposeCount++,
      );

      // Gradient crossfade
      await tester.pumpWidget(
        _wrap(
          style: AmbienceStyle.gradient,
          palette: paletteA,
          child: trackedChild,
        ),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        _wrap(
          style: AmbienceStyle.gradient,
          palette: paletteB,
          child: trackedChild,
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(_backdropCustomPaint(), findsOneWidget);
      await tester.pumpAndSettle();

      // Solid crossfade
      await tester.pumpWidget(
        _wrap(
          style: AmbienceStyle.solid,
          palette: paletteA,
          child: trackedChild,
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(_backdropCustomPaint(), findsOneWidget);
      await tester.pumpAndSettle();

      // Blur crossfade with real ui.Image textures
      final imgA = await tester.runAsync(() => _solidImage(paletteA.primary));
      final imgB = await tester.runAsync(() => _solidImage(paletteB.primary));
      addTearDown(() {
        imgA?.dispose();
        imgB?.dispose();
      });

      final blurA = AmbiencePalette(
        paletteA.primary,
        paletteA.secondary,
        imageUrl: 'mock://blur-a',
        blurredImage: imgA,
      );
      final blurB = AmbiencePalette(
        paletteB.primary,
        paletteB.secondary,
        imageUrl: 'mock://blur-b',
        blurredImage: imgB,
      );

      await tester.pumpWidget(
        _wrap(style: AmbienceStyle.blur, palette: blurA, child: trackedChild),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        _wrap(style: AmbienceStyle.blur, palette: blurB, child: trackedChild),
      );
      await tester.pump(const Duration(milliseconds: 350));
      expect(_backdropCustomPaint(), findsOneWidget);
      await tester.pumpAndSettle();

      expect(mountCount, 1);
      expect(disposeCount, 0);
      expect(find.text('Stable Child'), findsOneWidget);
    },
  );

  testWidgets('isDesktop triggers painter shouldRepaint', (tester) async {
    await tester.pumpWidget(
      _wrap(
        style: AmbienceStyle.gradient,
        palette: paletteA,
        isDesktop: false,
        child: const SizedBox.expand(),
      ),
    );
    await tester.pumpAndSettle();

    final mobilePainter = tester
        .widget<CustomPaint>(_backdropCustomPaint())
        .painter!;

    await tester.pumpWidget(
      _wrap(
        style: AmbienceStyle.gradient,
        palette: paletteA,
        isDesktop: true,
        child: const SizedBox.expand(),
      ),
    );
    await tester.pumpAndSettle();

    final desktopPainter = tester
        .widget<CustomPaint>(_backdropCustomPaint())
        .painter!;

    expect(desktopPainter.shouldRepaint(mobilePainter), isTrue);
    expect(desktopPainter.shouldRepaint(desktopPainter), isFalse);
  });

  testWidgets('renders cosine scrim in light and dark modes', (tester) async {
    for (final mode in [AppThemeMode.dark, AppThemeMode.light]) {
      for (final isDesktop in [false, true]) {
        await tester.pumpWidget(
          _wrap(
            style: AmbienceStyle.gradient,
            palette: paletteA,
            isDesktop: isDesktop,
            themeMode: mode,
            child: const Center(child: Text('Body')),
          ),
        );
        await tester.pumpAndSettle();
        expect(_backdropCustomPaint(), findsOneWidget);
        expect(find.text('Body'), findsOneWidget);
      }
    }
  });

  testWidgets('desktop AMOLED cosine scrim fades monotonically without hard cutoff', (
    tester,
  ) async {
    final blurImg = await tester.runAsync(
      () => _solidImage(const Color(0xFF4050C0), size: 32),
    );
    final blurPalette = AmbiencePalette(
      const Color(0xFF4050C0),
      const Color(0xFF503090),
      imageUrl: 'mock://amoled-fade',
      blurredImage: blurImg,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AppThemeMode.amoled, AppAccent.teal),
        home: ColoredBox(
          color: const Color(0xFF000000),
          child: SizedBox(
            width: 400,
            height: 400,
            child: AmbienceBackdrop(
              style: AmbienceStyle.blur,
              palette: blurPalette,
              isDesktop: true,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final painter = tester.widget<CustomPaint>(_backdropCustomPaint()).painter!;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 400, 400),
      Paint()..color = const Color(0xFF000000),
    );
    painter.paint(canvas, const Size(400, 400));
    final picture = recorder.endRecording();
    final image = await tester.runAsync(() => picture.toImage(400, 400));
    final byteData = await tester.runAsync(
      () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    image!.dispose();
    picture.dispose();
    blurImg!.dispose();

    final rgba = byteData!.buffer.asUint8List();
    int blueAt(int y) => rgba[(y * 400 + 200) * 4 + 2];

    // Top should show visible blue ambience; bottom should reach pure black bg.
    expect(blueAt(4), greaterThan(100));
    expect(blueAt(395), equals(0));
    // Mid-height (~40%) should still be visibly non-zero (no early ~22% cutoff).
    expect(blueAt(160), greaterThan(40));

    // Verify smooth monotonic decay with no large single-row cliff.
    var prev = blueAt(0);
    for (var y = 1; y < 400; y++) {
      final cur = blueAt(y);
      expect(
        prev - cur,
        lessThanOrEqualTo(4),
        reason: 'Unexpected sudden drop between y=${y - 1} ($prev) and y=$y ($cur)',
      );
      expect(
        cur - prev,
        lessThanOrEqualTo(1),
        reason: 'Unexpected brightness increase between y=${y - 1} ($prev) and y=$y ($cur)',
      );
      prev = cur;
    }
  });
}
