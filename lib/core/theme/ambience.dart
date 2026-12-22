import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:material_color_utilities/material_color_utilities.dart'
    show Hct, MathUtils, QuantizerWsmeans, QuantizerWu, Score;
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

class _BlurredImageState {
  bool disposed = false;
}

/// Dominant cover-art color pair plus optional pre-blurred artwork texture used by [AmbienceBackdrop].
class AmbiencePalette {
  const AmbiencePalette(
    this.primary,
    this.secondary, {
    this.imageUrl,
    this.blurredImage,
    this.coverImageProvider,
    this.seedColor,
  }) : _imageState = null;

  AmbiencePalette._managed(
    this.primary,
    this.secondary, {
    this.imageUrl,
    this.blurredImage,
    this.coverImageProvider,
    this.seedColor,
  }) : _imageState = blurredImage != null ? _BlurredImageState() : null;

  final Color primary;
  final Color secondary;

  /// Top-scored perceptual seed color from the cover art before backdrop tone mapping.
  final Color? seedColor;
  final String? imageUrl;
  final ui.Image? blurredImage;
  final ImageProvider<Object>? coverImageProvider;
  final _BlurredImageState? _imageState;

  /// Whether [blurredImage] is non-null and has not been disposed (safe in release builds).
  bool get hasLiveBlurredImage =>
      blurredImage != null && !(_imageState?.disposed ?? false);

  /// Safely clones [blurredImage] if it has not been disposed.
  ui.Image? cloneBlurredImage() {
    if (!hasLiveBlurredImage) return null;
    return blurredImage!.clone();
  }

  /// Disposes [blurredImage] at most once and records disposal for release-mode safety.
  void disposeBlurredImage() {
    final state = _imageState;
    if (state != null) {
      if (state.disposed) return;
      state.disposed = true;
    }
    blurredImage?.dispose();
  }

  /// Returns a perceptually legible control/accent color derived via HCT,
  /// matching Android 13–15 Media Notification `accentPrimary` tones
  /// (T82 on dark surfaces, T40 on light surfaces).
  Color controlsColor(bool isLight) {
    final source = seedColor ?? primary;
    final hct = Hct.fromInt(source.toARGB32());
    final isMonochrome = hct.chroma < 5.0;
    final targetChroma = isMonochrome
        ? math.min(hct.chroma, 12.0)
        : math.max(hct.chroma, 48.0);
    final targetTone = isLight ? 40.0 : 82.0;
    return Color(Hct.from(hct.hue, targetChroma, targetTone).toInt());
  }
}

/// Cached, fast off-layout color + blurred-backdrop generator for cover art.
class AmbienceExtractor {
  AmbienceExtractor({this.maxEntries = 120});

  final int maxEntries;
  final LinkedHashMap<String, AmbiencePalette> _cache =
      LinkedHashMap<String, AmbiencePalette>();
  final Map<String, Future<AmbiencePalette?>> _inFlight = {};
  bool _disposed = false;
  int _generation = 0;

  /// Releases all cached blurred backdrop textures and clears the cache.
  void clear() {
    _generation++;
    _inFlight.clear();
    for (final entry in _cache.values) {
      entry.disposeBlurredImage();
    }
    _cache.clear();
  }

  /// Disposes this extractor and releases all cached GPU image textures.
  void dispose() {
    _disposed = true;
    clear();
  }

  AmbiencePalette? cached(String? key) {
    if (_disposed || key == null || key.isEmpty) return null;
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
    }
    return hit;
  }

  void _store(String key, AmbiencePalette palette) {
    final existing = _cache.remove(key);
    if (existing != null &&
        !identical(existing.blurredImage, palette.blurredImage)) {
      existing.disposeBlurredImage();
    }
    _cache[key] = palette;
    while (_cache.length > maxEntries) {
      final oldestKey = _cache.keys.first;
      final evicted = _cache.remove(oldestKey);
      evicted?.disposeBlurredImage();
    }
  }

  Future<AmbiencePalette?> extract(
    String key,
    ImageProvider provider, {
    String? imageUrl,
  }) {
    if (_disposed) return Future<AmbiencePalette?>.value(null);
    final hit = cached(key);
    if (hit != null) return Future<AmbiencePalette?>.value(hit);

    final existing = _inFlight[key];
    if (existing != null) return existing;

    final future = _extractUncached(key, provider, imageUrl: imageUrl);
    _inFlight[key] = future;
    return future.whenComplete(() {
      if (identical(_inFlight[key], future)) {
        _inFlight.remove(key);
      }
    });
  }

  Future<AmbiencePalette?> _extractUncached(
    String key,
    ImageProvider provider, {
    String? imageUrl,
  }) async {
    final gen = _generation;

    const sampleSize = 64;
    final resized = ResizeImage(
      provider,
      width: sampleSize,
      height: sampleSize,
    );
    final stream = resized.resolve(ImageConfiguration.empty);
    final completer = Completer<ui.Image>();
    var listenerAttached = true;
    late final ImageStreamListener listener;
    void detach() {
      if (listenerAttached) {
        listenerAttached = false;
        stream.removeListener(listener);
      }
    }

    listener = ImageStreamListener(
      (info, _) {
        detach();
        if (!completer.isCompleted) {
          completer.complete(info.image);
        } else {
          info.image.dispose();
        }
      },
      onError: (Object error, StackTrace? stack) {
        detach();
        if (!completer.isCompleted) {
          completer.completeError(error, stack);
        }
      },
    );
    stream.addListener(listener);

    try {
      final image = await completer.future.timeout(const Duration(seconds: 30));
      if (_disposed || gen != _generation) {
        image.dispose();
        return null;
      }
      final w = image.width;
      final h = image.height;
      ByteData? byteData;
      try {
        byteData = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
      } finally {
        image.dispose();
      }
      if (byteData == null || _disposed || gen != _generation) return null;

      final rgba = byteData.buffer.asUint8List();
      final base = extractPaletteFromRgba(rgba);
      final blurredBytes = buildBlurredBackdropBytes(rgba, w, h);
      final blurredImg = await _decodeRgbaImage(blurredBytes, w, h);
      if (_disposed || gen != _generation) {
        blurredImg.dispose();
        return null;
      }

      final palette = AmbiencePalette._managed(
        base.primary,
        base.secondary,
        imageUrl: imageUrl,
        blurredImage: blurredImg,
        coverImageProvider: provider,
        seedColor: base.seedColor,
      );
      _store(key, palette);
      return palette;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AmbienceExtractor($key) failed: $e');
      }
      return null;
    } finally {
      detach();
    }
  }

  static Uint8List buildBlurredBackdropBytes(
    Uint8List rgba,
    int width,
    int height,
  ) {
    if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
      return Uint8List.fromList(rgba);
    }
    var cur = Uint8List.fromList(rgba);
    var tmp = Uint8List(cur.length);

    for (var pass = 0; pass < 3; pass++) {
      _blurHorizontal(cur, tmp, width, height, radius: 3);
      _blurVertical(tmp, cur, width, height, radius: 3);
    }

    for (var i = 0; i + 3 < cur.length; i += 4) {
      final r = cur[i];
      final g = cur[i + 1];
      final b = cur[i + 2];
      final avg = (r + g + b) ~/ 3;
      const satBoost = 1.32;
      cur[i] = (avg + ((r - avg) * satBoost)).round().clamp(16, 172);
      cur[i + 1] = (avg + ((g - avg) * satBoost)).round().clamp(16, 172);
      cur[i + 2] = (avg + ((b - avg) * satBoost)).round().clamp(18, 176);
      cur[i + 3] = 255;
    }
    return cur;
  }

  static void _blurHorizontal(
    Uint8List src,
    Uint8List dst,
    int w,
    int h, {
    required int radius,
  }) {
    for (var y = 0; y < h; y++) {
      final rowOffset = y * w;
      for (var x = 0; x < w; x++) {
        var rSum = 0;
        var gSum = 0;
        var bSum = 0;
        var count = 0;
        for (var dx = -radius; dx <= radius; dx++) {
          final sx = (x + dx).clamp(0, w - 1);
          final idx = (rowOffset + sx) * 4;
          rSum += src[idx];
          gSum += src[idx + 1];
          bSum += src[idx + 2];
          count++;
        }
        final outIdx = (rowOffset + x) * 4;
        dst[outIdx] = rSum ~/ count;
        dst[outIdx + 1] = gSum ~/ count;
        dst[outIdx + 2] = bSum ~/ count;
        dst[outIdx + 3] = 255;
      }
    }
  }

  static void _blurVertical(
    Uint8List src,
    Uint8List dst,
    int w,
    int h, {
    required int radius,
  }) {
    for (var y = 0; y < h; y++) {
      final rowOffset = y * w;
      for (var x = 0; x < w; x++) {
        var rSum = 0;
        var gSum = 0;
        var bSum = 0;
        var count = 0;
        for (var dy = -radius; dy <= radius; dy++) {
          final sy = (y + dy).clamp(0, h - 1);
          final idx = (sy * w + x) * 4;
          rSum += src[idx];
          gSum += src[idx + 1];
          bSum += src[idx + 2];
          count++;
        }
        final outIdx = (rowOffset + x) * 4;
        dst[outIdx] = rSum ~/ count;
        dst[outIdx + 1] = gSum ~/ count;
        dst[outIdx + 2] = bSum ~/ count;
        dst[outIdx + 3] = 255;
      }
    }
  }

  static Future<ui.Image> _decodeRgbaImage(
    Uint8List bytes,
    int width,
    int height,
  ) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      bytes,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  /// Pure function over raw RGBA bytes using Material Color Utilities
  /// (Wu + WSMeans Celebi quantization, Score ranking, and HCT tone mapping)
  /// to match Android 13–15 Media Notification colors deterministically.
  static AmbiencePalette extractPaletteFromRgba(Uint8List rgba) {
    final pixels = <int>[];
    final pixelToCount = <int, int>{};
    for (var i = 0; i + 3 < rgba.length; i += 4) {
      if (rgba[i + 3] < 128) continue;
      final argb =
          0xFF000000 | (rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2];
      pixels.add(argb);
      pixelToCount[argb] = (pixelToCount[argb] ?? 0) + 1;
    }
    if (pixels.isEmpty) {
      return const AmbiencePalette(Color(0xFF1A343B), Color(0xFF131824));
    }

    // Synchronous equivalent of QuantizerCelebi.quantize(pixels, 128).
    const maxColors = 128;
    final wu = QuantizerWu();
    wu.constructHistogram(pixelToCount);
    wu.computeMoments();
    final wuBoxes = wu.createBoxes(maxColors);
    final wuColors = wu.createResult(wuBoxes.resultCount);
    final quantized = QuantizerWsmeans.quantize(
      pixels,
      maxColors,
      startingClusters: wuColors,
    );

    // Sentinel alpha=0x00 unambiguously signals that no chromatic cluster
    // passed Score's chroma/excited-proportion filter (e.g. B&W artwork),
    // preventing Score's default Google Blue fallback on monochrome covers.
    const noChromaticMatchSentinel = 0x00000000;
    var scored = Score.score(
      quantized.colorToCount,
      desired: 4,
      fallbackColorARGB: noChromaticMatchSentinel,
      filter: true,
    );
    final isMonochrome =
        scored.length == 1 && scored.first == noChromaticMatchSentinel;
    if (isMonochrome) {
      scored = Score.score(
        quantized.colorToCount,
        desired: 4,
        fallbackColorARGB: 0xFF5A5E66,
        filter: false,
      );
    }

    final rawSeedHct = Hct.fromInt(scored.first);
    final primarySeedHct = isMonochrome
        ? Hct.from(
            rawSeedHct.hue,
            math.min(rawSeedHct.chroma, 4.0),
            rawSeedHct.tone,
          )
        : rawSeedHct;

    final primaryHct = _toneForBackdropHct(
      primarySeedHct,
      isMonochrome: isMonochrome,
    );

    Hct? secondaryHct;
    if (!isMonochrome) {
      for (final candArgb in scored.skip(1)) {
        final candHct = Hct.fromInt(candArgb);
        if (candHct.chroma < 5.0) continue;
        final hueDiff = MathUtils.differenceDegrees(
          primarySeedHct.hue,
          candHct.hue,
        );
        if (hueDiff >= 22.0) {
          secondaryHct = _toneForBackdropHct(candHct, isMonochrome: false);
          break;
        }
      }
    }

    if (secondaryHct == null || secondaryHct.toInt() == primaryHct.toInt()) {
      final shiftedHue = isMonochrome
          ? primaryHct.hue
          : MathUtils.sanitizeDegreesDouble(primaryHct.hue + 26.0);
      final secondaryTone = (primaryHct.tone - 10.0).clamp(24.0, 44.0);
      secondaryHct = Hct.from(shiftedHue, primaryHct.chroma, secondaryTone);
    }

    return AmbiencePalette(
      Color(primaryHct.toInt()),
      Color(secondaryHct.toInt()),
      seedColor: Color(primarySeedHct.toInt()),
    );
  }

  static Hct _toneForBackdropHct(
    Hct source, {
    required bool isMonochrome,
  }) {
    final targetTone = source.tone.clamp(34.0, 54.0);
    final targetChroma = isMonochrome
        ? math.min(source.chroma, 4.0)
        : source.chroma;
    return Hct.from(source.hue, targetChroma, targetTone);
  }
}

/// Default Gaussian blur sigma used by Cover Blur backdrops.
const double kDefaultCoverBlurSigma = 18.0;

/// Default dark scrim opacity painted above Cover Blur backdrops.
const double kDefaultCoverBlurScrim = 0.45;

/// Renders an actual album cover decoded at medium resolution (~300px wide)
/// with a smooth GPU Gaussian blur ([ui.ImageFilter.blur]) and crossfade on
/// cover change. When [blurSigma] <= 0.1, skips [ImageFiltered] so `0` blur
/// renders the sharp cover cleanly.
class CoverBlurLayer extends StatelessWidget {
  const CoverBlurLayer({
    super.key,
    required this.coverImageProvider,
    this.blurSigma = kDefaultCoverBlurSigma,
  });

  final ImageProvider<Object> coverImageProvider;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final sigma = blurSigma.clamp(0.0, 48.0).toDouble();
    final resized = ResizeImage.resizeIfNeeded(300, null, coverImageProvider);
    final Widget imageSwitcher = AnimatedSwitcher(
      duration: AppTokens.ambienceFade,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeOutCubic,
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        children: [
          ...previousChildren,
          ?currentChild,
        ],
      ),
      child: Image(
        key: ValueKey<Object>(coverImageProvider),
        image: resized,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0.0 : 1.0,
            duration: AppTokens.ambienceFade,
            curve: Curves.easeOutCubic,
            child: child,
          );
        },
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );

    final Widget content = sigma > 0.1
        ? ImageFiltered(
            imageFilter: ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.clamp,
            ),
            child: imageSwitcher,
          )
        : imageSwitcher;

    return RepaintBoundary(child: ClipRect(child: content));
  }
}

class AmbienceBackdrop extends StatefulWidget {
  const AmbienceBackdrop({
    super.key,
    required this.style,
    required this.palette,
    required this.child,
    this.coverImageProvider,
    this.blurSigma = kDefaultCoverBlurSigma,
    this.scrimOpacity,
    this.isDesktop = false,
    this.fullBleed = false,
  });

  final AmbienceStyle style;
  final AmbiencePalette? palette;
  final Widget child;
  final ImageProvider<Object>? coverImageProvider;
  final double blurSigma;
  final double? scrimOpacity;
  final bool isDesktop;
  final bool fullBleed;

  @override
  State<AmbienceBackdrop> createState() => _AmbienceBackdropState();
}

class _AmbienceBackdropState extends State<AmbienceBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeCtrl;
  AmbiencePalette? _fromPalette;
  AmbienceStyle _fromStyle = AmbienceStyle.none;
  AmbiencePalette? _toPalette;
  AmbienceStyle _toStyle = AmbienceStyle.none;

  static bool _isActive(AmbienceStyle style, AmbiencePalette? palette) =>
      style != AmbienceStyle.none && palette != null;

  @override
  void initState() {
    super.initState();
    _toStyle = widget.style;
    _toPalette = _ownPalette(widget.palette);
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: AppTokens.ambienceFade,
      value: 1.0,
    )..addStatusListener(_onFadeStatus);
  }

  void _onFadeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _disposePaletteImage(_fromPalette);
      _fromPalette = null;
      _fromStyle = AmbienceStyle.none;
    }
  }

  @override
  void didUpdateWidget(covariant AmbienceBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_samePalette(oldWidget.palette, widget.palette) ||
        oldWidget.style != widget.style) {
      final wasActive = _isActive(_toStyle, _toPalette);
      final willBeActive = _isActive(widget.style, widget.palette);

      if (!wasActive && !willBeActive) {
        _disposePaletteImage(_toPalette);
        _toPalette = _ownPalette(widget.palette);
        _toStyle = widget.style;
        return;
      }

      _disposePaletteImage(_fromPalette);
      _fromPalette = _toPalette;
      _fromStyle = _toStyle;
      _toPalette = _ownPalette(widget.palette);
      _toStyle = widget.style;
      _fadeCtrl.forward(from: 0.0);
    }
  }

  static AmbiencePalette? _ownPalette(AmbiencePalette? source) {
    if (source == null) return null;
    final cloned = source.cloneBlurredImage();
    return AmbiencePalette._managed(
      source.primary,
      source.secondary,
      imageUrl: source.imageUrl,
      blurredImage: cloned,
      coverImageProvider: source.coverImageProvider,
      seedColor: source.seedColor,
    );
  }

  static void _disposePaletteImage(AmbiencePalette? palette) {
    palette?.disposeBlurredImage();
  }

  static bool _samePalette(AmbiencePalette? a, AmbiencePalette? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null) return false;
    return a.primary == b.primary &&
        a.secondary == b.secondary &&
        a.seedColor == b.seedColor &&
        a.imageUrl == b.imageUrl &&
        a.coverImageProvider == b.coverImageProvider &&
        a.hasLiveBlurredImage == b.hasLiveBlurredImage &&
        identical(a.blurredImage, b.blurredImage);
  }

  @override
  void dispose() {
    _fadeCtrl.removeStatusListener(_onFadeStatus);
    _disposePaletteImage(_fromPalette);
    _fromPalette = null;
    _disposePaletteImage(_toPalette);
    _toPalette = null;
    _fadeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final effectiveCover =
        widget.coverImageProvider ?? widget.palette?.coverImageProvider;
    final useCoverBlur =
        widget.style == AmbienceStyle.coverBlur && effectiveCover != null;

    if (useCoverBlur) {
      final effectiveScrim =
          (widget.scrimOpacity ?? kDefaultCoverBlurScrim).clamp(0.0, 0.9);
      final Widget coverStack = Stack(
        fit: StackFit.expand,
        children: [
          if (_toPalette != null)
            RepaintBoundary(
              child: CustomPaint(
                painter: _BackdropCrossfadePainter(
                  fromStyle: AmbienceStyle.none,
                  toStyle: AmbienceStyle.blur,
                  from: null,
                  to: _toPalette,
                  progress: 1.0,
                  bg: c.bg,
                  isLight: c.isLight,
                  isDesktop: widget.isDesktop,
                  fullBleed: widget.fullBleed,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          CoverBlurLayer(
            coverImageProvider: effectiveCover,
            blurSigma: widget.blurSigma,
          ),
          if (widget.fullBleed) ...[
            if (effectiveScrim > 0)
              ColoredBox(
                color: Colors.black.withValues(alpha: effectiveScrim),
              ),
          ] else
            CustomPaint(
              painter: _CoverBlurCosineScrimPainter(
                bg: c.bg,
                isLight: c.isLight,
                isDesktop: widget.isDesktop,
              ),
              child: const SizedBox.expand(),
            ),
        ],
      );
      final translucentFullBleed = widget.fullBleed && c.bg.a < 0.999;
      return Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: translucentFullBleed
                  ? Opacity(
                      opacity: c.bg.a.clamp(0.0, 1.0),
                      child: coverStack,
                    )
                  : coverStack,
            ),
          ),
          widget.child,
        ],
      );
    }

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _fadeCtrl,
                builder: (context, _) {
                  final toActive = _isActive(_toStyle, _toPalette);
                  if (_fadeCtrl.isCompleted && !toActive) {
                    return const SizedBox.shrink();
                  }
                  final t = Curves.easeOutCubic.transform(_fadeCtrl.value);
                  final from = _fadeCtrl.isCompleted ? null : _fromPalette;
                  final fromStyle = _fadeCtrl.isCompleted
                      ? AmbienceStyle.none
                      : _fromStyle;
                  return CustomPaint(
                    painter: _BackdropCrossfadePainter(
                      fromStyle: fromStyle,
                      toStyle: _toStyle,
                      from: from,
                      to: _toPalette,
                      progress: t,
                      bg: c.bg,
                      isLight: c.isLight,
                      isDesktop: widget.isDesktop,
                      fullBleed: widget.fullBleed,
                    ),
                    child: const SizedBox.expand(),
                  );
                },
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _CoverBlurCosineScrimPainter extends CustomPainter {
  const _CoverBlurCosineScrimPainter({
    required this.bg,
    required this.isLight,
    required this.isDesktop,
  });

  final Color bg;
  final bool isLight;
  final bool isDesktop;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final minAlpha = isLight
        ? (isDesktop ? 0.52 : 0.46)
        : (isDesktop ? 0.34 : 0.28);
    final fadeEnd = isDesktop ? 0.78 : 0.86;
    final midAlpha = minAlpha + (1.0 - minAlpha) * 0.42;
    const stops = <double>[0.0, 0.52, 1.0];
    final colors = <Color>[
      bg.withValues(alpha: minAlpha),
      bg.withValues(alpha: midAlpha),
      bg,
    ];
    final fadeHeight = (rect.height * fadeEnd).clamp(0.0, rect.height);
    if (fadeHeight > 0.0) {
      final fadeRect = Rect.fromLTWH(
        rect.left,
        rect.top,
        rect.width,
        fadeHeight,
      );
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: stops,
        colors: colors,
      );
      canvas.drawRect(
        fadeRect,
        Paint()..shader = gradient.createShader(fadeRect),
      );
    }
    if (fadeHeight < rect.height) {
      final solidTop = math.max(rect.top, rect.top + fadeHeight - 1.0);
      canvas.drawRect(
        Rect.fromLTRB(rect.left, solidTop, rect.right, rect.bottom),
        Paint()..color = bg,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CoverBlurCosineScrimPainter oldDelegate) =>
      oldDelegate.bg != bg ||
      oldDelegate.isLight != isLight ||
      oldDelegate.isDesktop != isDesktop;
}

/// Zero-saveLayer backdrop renderer: paints the blurred artwork texture (or
/// gradient/solid fill) and its smooth crossfade directly onto the canvas
/// without `Opacity` / `AnimatedSwitcher` offscreen 4K buffer allocations.
class _BackdropCrossfadePainter extends CustomPainter {
  const _BackdropCrossfadePainter({
    required this.fromStyle,
    required this.toStyle,
    required this.from,
    required this.to,
    required this.progress,
    required this.bg,
    required this.isLight,
    required this.isDesktop,
    required this.fullBleed,
  });

  final AmbienceStyle fromStyle;
  final AmbienceStyle toStyle;
  final AmbiencePalette? from;
  final AmbiencePalette? to;
  final double progress;
  final Color bg;
  final bool isLight;
  final bool isDesktop;
  final bool fullBleed;

  bool get _fromActive => from != null && fromStyle != AmbienceStyle.none;
  bool get _toActive => to != null && toStyle != AmbienceStyle.none;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final windowAlpha = fullBleed ? bg.a.clamp(0.0, 1.0) : 1.0;
    final washStrength =
        (isLight ? 0.36 : (fullBleed ? 0.88 : 0.70)) * windowAlpha;

    final fromActive = _fromActive;
    final toActive = _toActive;
    if (!fromActive && !toActive) return;

    if (fromActive && toActive && progress < 1.0) {
      if (fromStyle == toStyle &&
          (toStyle == AmbienceStyle.gradient ||
              toStyle == AmbienceStyle.solid)) {
        final blended = AmbiencePalette(
          Color.lerp(from!.primary, to!.primary, progress)!,
          Color.lerp(from!.secondary, to!.secondary, progress)!,
        );
        _paintPalette(
          canvas,
          rect,
          toStyle,
          blended,
          1.0,
          washStrength,
          windowAlpha,
        );
      } else {
        _paintPalette(
          canvas,
          rect,
          fromStyle,
          from!,
          1.0,
          washStrength,
          windowAlpha,
        );
        _paintPalette(
          canvas,
          rect,
          toStyle,
          to!,
          progress,
          washStrength,
          windowAlpha,
        );
      }
    } else if (toActive) {
      final alpha = progress < 1.0 ? progress : 1.0;
      _paintPalette(
        canvas,
        rect,
        toStyle,
        to!,
        alpha,
        washStrength,
        windowAlpha,
      );
    } else if (fromActive && progress < 1.0) {
      _paintPalette(
        canvas,
        rect,
        fromStyle,
        from!,
        1.0 - progress,
        washStrength,
        windowAlpha,
      );
    }

    // Scrim overlay
    if (fullBleed) {
      canvas.drawRect(
        rect,
        Paint()
          ..color = bg.withValues(
            alpha: (isLight ? 0.60 : 0.48) * windowAlpha,
          ),
      );
    } else {
      _paintCosineScrim(canvas, rect);
    }
  }

  void _paintCosineScrim(Canvas canvas, Rect rect) {
    final minAlpha = isLight
        ? (isDesktop ? 0.52 : 0.46)
        : (isDesktop ? 0.22 : 0.16);
    final fadeEnd = isDesktop ? 0.78 : 0.86;

    // Keep stop count <= 3 so Skia's OpenGL backend ALWAYS uses the purely
    // analytic DualIntervalColorizer shader and never falls back to the 1D
    // texture-backed gradient LUT (which hard-clips to opaque bg mid-frame on
    // Linux/Wayland Mesa OpenGL drivers at >= 5 stops).
    final midAlpha = minAlpha + (1.0 - minAlpha) * 0.42;
    final stops = const <double>[0.0, 0.52, 1.0];
    final colors = <Color>[
      bg.withValues(alpha: minAlpha),
      bg.withValues(alpha: midAlpha),
      bg,
    ];

    final fadeHeight = (rect.height * fadeEnd).clamp(0.0, rect.height);
    if (fadeHeight > 0.0) {
      final fadeRect = Rect.fromLTWH(
        rect.left,
        rect.top,
        rect.width,
        fadeHeight,
      );
      final gradient = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: stops,
        colors: colors,
      );
      canvas.drawRect(
        fadeRect,
        Paint()..shader = gradient.createShader(fadeRect),
      );
    }

    if (fadeHeight < rect.height) {
      final solidTop = math.max(rect.top, rect.top + fadeHeight - 1.0);
      canvas.drawRect(
        Rect.fromLTRB(rect.left, solidTop, rect.right, rect.bottom),
        Paint()..color = bg,
      );
    }
  }

  void _paintPalette(
    Canvas canvas,
    Rect rect,
    AmbienceStyle style,
    AmbiencePalette p,
    double alpha,
    double washStrength,
    double windowAlpha,
  ) {
    if (alpha <= 0.001) return;
    switch (style) {
      case AmbienceStyle.blur:
      case AmbienceStyle.coverBlur:
        if (p.hasLiveBlurredImage) {
          final img = p.blurredImage!;
          final src = _coverSrcRect(
            Size(img.width.toDouble(), img.height.toDouble()),
            rect.size,
          );
          final tintAlpha = (isLight ? 0.48 : 0.92) * alpha * windowAlpha;
          final paint = Paint()
            ..filterQuality = FilterQuality.low
            ..color = Color.fromRGBO(255, 255, 255, tintAlpha.clamp(0.0, 1.0));
          canvas.drawImageRect(img, src, rect, paint);
        } else {
          _paintGradient(canvas, rect, p, alpha, washStrength);
        }
      case AmbienceStyle.gradient:
        _paintGradient(canvas, rect, p, alpha, washStrength);
      case AmbienceStyle.solid:
        canvas.drawRect(
          rect,
          Paint()
            ..color = p.primary.withValues(alpha: washStrength * 0.92 * alpha),
        );
      case AmbienceStyle.none:
        break;
    }
  }

  void _paintGradient(
    Canvas canvas,
    Rect rect,
    AmbiencePalette p,
    double alpha,
    double washStrength,
  ) {
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: fullBleed ? Alignment.bottomRight : Alignment.centerRight,
      colors: [
        p.primary.withValues(alpha: washStrength * alpha),
        p.secondary.withValues(alpha: washStrength * alpha),
      ],
    );
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
  }

  static Rect _coverSrcRect(Size imageSize, Size outputSize) {
    final imgAspect = imageSize.width / imageSize.height;
    final outAspect = outputSize.width / outputSize.height;
    if (imgAspect > outAspect) {
      final w = imageSize.height * outAspect;
      final dx = (imageSize.width - w) * 0.5;
      return Rect.fromLTWH(dx, 0, w, imageSize.height);
    } else {
      final h = imageSize.width / outAspect;
      final dy = (imageSize.height - h) * 0.5;
      return Rect.fromLTWH(0, dy, imageSize.width, h);
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropCrossfadePainter oldDelegate) {
    return oldDelegate.fromStyle != fromStyle ||
        oldDelegate.toStyle != toStyle ||
        oldDelegate.progress != progress ||
        oldDelegate.bg != bg ||
        oldDelegate.isLight != isLight ||
        oldDelegate.isDesktop != isDesktop ||
        oldDelegate.fullBleed != fullBleed ||
        !_AmbienceBackdropState._samePalette(oldDelegate.from, from) ||
        !_AmbienceBackdropState._samePalette(oldDelegate.to, to);
  }
}
