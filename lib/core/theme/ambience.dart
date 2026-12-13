import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Dominant cover-art color pair plus optional pre-blurred artwork texture used by [AmbienceBackdrop].
class AmbiencePalette {
  const AmbiencePalette(
    this.primary,
    this.secondary, {
    this.imageUrl,
    this.blurredImage,
  });

  final Color primary;
  final Color secondary;
  final String? imageUrl;
  final ui.Image? blurredImage;

  Color controlsColor(bool isLight) {
    final hsl = HSLColor.fromColor(primary);
    final sat = hsl.saturation < 0.08 ? 0.14 : hsl.saturation.clamp(0.42, 0.90);
    final light = isLight
        ? hsl.lightness.clamp(0.28, 0.48)
        : hsl.lightness.clamp(0.54, 0.74);
    return hsl.withSaturation(sat).withLightness(light).toColor();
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

  /// Releases all cached blurred backdrop textures and clears the cache.
  void clear() {
    _inFlight.clear();
    for (final entry in _cache.values) {
      entry.blurredImage?.dispose();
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
      existing.blurredImage?.dispose();
    }
    _cache[key] = palette;
    while (_cache.length > maxEntries) {
      final oldestKey = _cache.keys.first;
      final evicted = _cache.remove(oldestKey);
      evicted?.blurredImage?.dispose();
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

    const sampleSize = 32;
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
      final image = await completer.future.timeout(const Duration(seconds: 5));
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
      if (byteData == null || _disposed) return null;

      final rgba = byteData.buffer.asUint8List();
      final base = extractPaletteFromRgba(rgba);
      final blurredBytes = buildBlurredBackdropBytes(rgba, w, h);
      final blurredImg = await _decodeRgbaImage(blurredBytes, w, h);
      if (_disposed) {
        blurredImg.dispose();
        return null;
      }

      final palette = AmbiencePalette(
        base.primary,
        base.secondary,
        imageUrl: imageUrl,
        blurredImage: blurredImg,
      );
      _store(key, palette);
      return palette;
    } catch (_) {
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

  /// Pure function over raw RGBA bytes so palette extraction can be deterministically unit-tested without Flutter asset I/O.
  static AmbiencePalette extractPaletteFromRgba(Uint8List rgba) {
    final buckets = <int, _ColorBucket>{};
    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final a = rgba[i + 3];
      if (a < 128) continue;
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];
      final key = ((r >> 3) << 10) | ((g >> 3) << 5) | (b >> 3);
      final bucket = buckets.putIfAbsent(key, _ColorBucket.new);
      bucket.count++;
      bucket.rSum += r;
      bucket.gSum += g;
      bucket.bSum += b;
    }
    if (buckets.isEmpty) {
      return const AmbiencePalette(Color(0xFF1A343B), Color(0xFF131824));
    }

    final scored = [
      for (final b in buckets.values) (bucket: b, score: b.score),
    ]..sort((a, b) => b.score.compareTo(a.score));
    final sorted = [for (final entry in scored) entry.bucket];

    final rawPrimary = sorted.first.toColor();
    final primaryHue = HSLColor.fromColor(rawPrimary).hue;
    var rawSecondary = rawPrimary;
    for (final cand in sorted.skip(1)) {
      final c = cand.toColor();
      final hueDiff = ((HSLColor.fromColor(c).hue - primaryHue).abs()) % 360;
      final minHueDist = hueDiff > 180 ? 360 - hueDiff : hueDiff;
      if (_colorDistance(rawPrimary, c) > 105 || minHueDist > 26) {
        rawSecondary = c;
        break;
      }
    }
    if (rawSecondary == rawPrimary && sorted.length > 1) {
      rawSecondary = sorted[1].toColor();
    }

    final primary = _toneForBackdrop(rawPrimary);
    var secondary = _toneForBackdrop(rawSecondary);
    if (_colorDistance(primary, secondary) < 36) {
      final hsl = HSLColor.fromColor(primary);
      secondary = hsl
          .withHue((hsl.hue + 28) % 360)
          .withLightness((hsl.lightness * 0.78).clamp(0.16, 0.48))
          .toColor();
    }
    return AmbiencePalette(primary, secondary);
  }

  static Color _toneForBackdrop(Color input) {
    final hsl = HSLColor.fromColor(input);
    final sat = hsl.saturation < 0.08 ? 0.12 : hsl.saturation.clamp(0.28, 0.85);
    final light = hsl.lightness.clamp(0.22, 0.50);
    return hsl.withSaturation(sat).withLightness(light).toColor();
  }

  static double _colorDistance(Color a, Color b) {
    final dr = (a.r - b.r) * 255.0;
    final dg = (a.g - b.g) * 255.0;
    final db = (a.b - b.b) * 255.0;
    return dr.abs() + dg.abs() + db.abs();
  }
}

class _ColorBucket {
  int count = 0;
  int rSum = 0;
  int gSum = 0;
  int bSum = 0;

  Color toColor() => Color.fromARGB(
    255,
    (rSum / count).round().clamp(0, 255),
    (gSum / count).round().clamp(0, 255),
    (bSum / count).round().clamp(0, 255),
  );

  double get score {
    final c = toColor();
    final hsl = HSLColor.fromColor(c);
    final satBoost = 0.35 + math.pow(hsl.saturation, 1.35) * 4.5;
    final lightPenalty =
        (hsl.lightness < 0.12 || hsl.lightness > 0.90) ? 0.15 : 1.0;
    return count * satBoost * lightPenalty;
  }
}

class AmbienceBackdrop extends StatelessWidget {
  const AmbienceBackdrop({
    super.key,
    required this.style,
    required this.palette,
    required this.child,
    this.isDesktop = false,
    this.fullBleed = false,
  });

  final AmbienceStyle style;
  final AmbiencePalette? palette;
  final Widget child;
  final bool isDesktop;
  final bool fullBleed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (style == AmbienceStyle.none || palette == null) {
      return child;
    }
    final p = palette!;
    final layerKey = ValueKey<int>(
      Object.hash(
        style,
        p.primary.toARGB32(),
        p.secondary.toARGB32(),
        p.imageUrl,
        p.blurredImage != null,
        fullBleed,
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedSwitcher(
                duration: AppTokens.ambienceFade,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _BackdropLayer(
                  key: layerKey,
                  style: style,
                  palette: p,
                  bg: c.bg,
                  isLight: c.isLight,
                  isDesktop: isDesktop,
                  fullBleed: fullBleed,
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _BackdropLayer extends StatelessWidget {
  const _BackdropLayer({
    super.key,
    required this.style,
    required this.palette,
    required this.bg,
    required this.isLight,
    required this.isDesktop,
    required this.fullBleed,
  });

  final AmbienceStyle style;
  final AmbiencePalette palette;
  final Color bg;
  final bool isLight;
  final bool isDesktop;
  final bool fullBleed;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final washStrength = isLight ? 0.36 : (fullBleed ? 0.88 : 0.70);

    Widget underlayer;
    switch (style) {
      case AmbienceStyle.blur:
        if (p.blurredImage != null) {
          underlayer = RawImage(
            image: p.blurredImage,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.low,
            color: Colors.white.withValues(alpha: isLight ? 0.48 : 0.92),
            colorBlendMode: BlendMode.modulate,
          );
        } else {
          underlayer = DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  p.primary.withValues(alpha: washStrength),
                  p.secondary.withValues(alpha: washStrength),
                ],
              ),
            ),
          );
        }
      case AmbienceStyle.gradient:
        underlayer = DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: fullBleed ? Alignment.bottomRight : Alignment.centerRight,
              colors: [
                p.primary.withValues(alpha: washStrength),
                p.secondary.withValues(alpha: washStrength),
              ],
            ),
          ),
        );
      case AmbienceStyle.solid:
        underlayer = DecoratedBox(
          decoration: BoxDecoration(
            color: p.primary.withValues(alpha: washStrength * 0.92),
          ),
        );
      case AmbienceStyle.none:
        underlayer = const SizedBox.shrink();
    }

    return SizedBox.expand(
      child: Stack(
        fit: StackFit.expand,
        children: [
          underlayer,
          if (fullBleed)
            ColoredBox(
              color: bg.withValues(alpha: isLight ? 0.60 : 0.48),
            )
          else
            _SmoothCosineScrim(
              bg: bg,
              isLight: isLight,
              isDesktop: isDesktop,
              fullBleed: false,
            ),
        ],
      ),
    );
  }
}

class _SmoothCosineScrim extends StatefulWidget {
  const _SmoothCosineScrim({
    required this.bg,
    required this.isLight,
    required this.isDesktop,
    required this.fullBleed,
  });

  final Color bg;
  final bool isLight;
  final bool isDesktop;
  final bool fullBleed;

  @override
  State<_SmoothCosineScrim> createState() => _SmoothCosineScrimState();
}

class _SmoothCosineScrimState extends State<_SmoothCosineScrim> {
  static final Map<int, ui.Image> _texCache = {};
  static final Map<int, Future<ui.Image>> _inFlight = {};
  ui.Image? _tex;

  int get _cacheKey => Object.hash(
    widget.bg.toARGB32(),
    widget.isLight,
    widget.isDesktop,
    widget.fullBleed,
  );

  @override
  void initState() {
    super.initState();
    _resolveTexture();
  }

  @override
  void didUpdateWidget(covariant _SmoothCosineScrim oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bg != widget.bg ||
        oldWidget.isLight != widget.isLight ||
        oldWidget.isDesktop != widget.isDesktop ||
        oldWidget.fullBleed != widget.fullBleed) {
      _resolveTexture();
    }
  }

  void _resolveTexture() {
    final key = _cacheKey;
    final hit = _texCache[key];
    if (hit != null) {
      _tex = hit;
      return;
    }

    final existing = _inFlight[key];
    if (existing != null) {
      unawaited(
        existing.then((img) {
          if (mounted && _cacheKey == key) {
            setState(() => _tex = img);
          }
        }),
      );
      return;
    }

    const h = 64;
    final bytes = Uint8List(h * 4);
    final minAlpha = widget.isLight
        ? 0.55
        : (widget.fullBleed ? 0.14 : (widget.isDesktop ? 0.22 : 0.18));
    final maxAlpha = widget.fullBleed ? 0.88 : 1.0;
    final fadeEnd = widget.fullBleed ? 1.0 : 0.88;

    final r = (widget.bg.r * 255).round().clamp(0, 255);
    final g = (widget.bg.g * 255).round().clamp(0, 255);
    final b = (widget.bg.b * 255).round().clamp(0, 255);

    for (var y = 0; y < h; y++) {
      final t = y / (h - 1);
      final u = (t / fadeEnd).clamp(0.0, 1.0);
      final eased = 0.5 - 0.5 * math.cos(math.pi * u);
      final a = (minAlpha + (maxAlpha - minAlpha) * eased).clamp(0.0, 1.0);
      final idx = y * 4;
      bytes[idx] = r;
      bytes[idx + 1] = g;
      bytes[idx + 2] = b;
      bytes[idx + 3] = (a * 255).round().clamp(0, 255);
    }

    final completer = Completer<ui.Image>();
    _inFlight[key] = completer.future;
    ui.decodeImageFromPixels(bytes, 1, h, ui.PixelFormat.rgba8888, (img) {
      final cached = _texCache[key];
      final ui.Image result;
      if (cached != null) {
        img.dispose();
        result = cached;
      } else {
        _texCache[key] = img;
        result = img;
      }
      _inFlight.remove(key);
      completer.complete(result);
      if (mounted && _cacheKey == key) {
        setState(() => _tex = result);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tex = _tex;
    if (tex != null) {
      return RawImage(
        image: tex,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.low,
      );
    }
    // 2-stop fallback only for the single frame while 1x64 texture decodes.
    final minAlpha = widget.isLight
        ? 0.55
        : (widget.fullBleed ? 0.14 : (widget.isDesktop ? 0.22 : 0.18));
    final maxAlpha = widget.fullBleed ? 0.88 : 1.0;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            widget.bg.withValues(alpha: minAlpha),
            widget.bg.withValues(alpha: maxAlpha),
          ],
        ),
      ),
    );
  }
}
