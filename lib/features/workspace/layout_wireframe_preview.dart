import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';
import 'workspace_layout.dart';

/// Lightweight miniature wireframe preview of a [WorkspaceBucketLayout].
///
/// Renders rounded, color-coded blocks on the bucket's `(cols, rows)` grid so
/// users can visually recognize each player layout at a glance.
class LayoutWireframePreview extends StatelessWidget {
  const LayoutWireframePreview({
    super.key,
    required this.layout,
    this.bucket = WorkspaceAspectBucket.landscape,
    this.isActive = false,
    this.accentColor,
    this.aspectRatio,
    this.style,
  });

  final WorkspaceBucketLayout layout;
  final WorkspaceAspectBucket bucket;
  final bool isActive;
  final Color? accentColor;
  final double? aspectRatio;
  final WorkspaceStyleConfig? style;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasCustomStyle = style != null && !style!.isDefault;
    final resolved = hasCustomStyle
        ? resolveWorkspaceTheme(base: c, style: style!, palette: null)
        : null;
    final effectiveAccent = accentColor ?? resolved?.colors.accent ?? c.accent;
    final effectiveAspect = aspectRatio ?? layout.effectiveAspectRatio(bucket);

    Color bgColor = c.bg.withValues(alpha: c.isLight ? 0.85 : 0.92);
    Gradient? bgGradient;
    if (hasCustomStyle && resolved != null) {
      switch (style!.bgMode) {
        case WorkspaceBgMode.staticColor:
          if (resolved.solidBackgroundColor != null) {
            bgColor = resolved.solidBackgroundColor!;
          }
        case WorkspaceBgMode.ambientBlur:
        case WorkspaceBgMode.coverBlur:
        case WorkspaceBgMode.ambientGradient:
          bgGradient = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              effectiveAccent.withValues(alpha: c.isLight ? 0.22 : 0.34),
              c.secondary.withValues(alpha: c.isLight ? 0.18 : 0.28),
              bgColor,
            ],
          );
        case WorkspaceBgMode.coverDominant:
        case WorkspaceBgMode.coverSecondary:
          bgColor =
              Color.lerp(
                bgColor,
                style!.bgMode == WorkspaceBgMode.coverSecondary
                    ? c.secondary
                    : effectiveAccent,
                c.isLight ? 0.16 : 0.26,
              ) ??
              bgColor;
        case WorkspaceBgMode.theme:
          break;
      }
    }

    return AspectRatio(
      aspectRatio: effectiveAspect,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bgColor,
          gradient: bgGradient,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(
            color: isActive
                ? effectiveAccent.withValues(alpha: 0.8)
                : c.line.withValues(alpha: 0.8),
            width: isActive ? 1.5 : 1.0,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd - 1),
          child: CustomPaint(
            painter: _LayoutWireframePainter(
              layout: layout,
              bucket: bucket,
              isActive: isActive,
              accent: effectiveAccent,
              secondary: c.secondary,
              tertiary: c.tertiary,
              ok: c.ok,
              warn: c.warn,
              dim: resolved?.colors.dim ?? c.dim,
              line: resolved?.colors.line ?? c.line,
              isLight: resolved?.colors.isLight ?? c.isLight,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _LayoutWireframePainter extends CustomPainter {
  const _LayoutWireframePainter({
    required this.layout,
    required this.bucket,
    required this.isActive,
    required this.accent,
    required this.secondary,
    required this.tertiary,
    required this.ok,
    required this.warn,
    required this.dim,
    required this.line,
    required this.isLight,
  });

  final WorkspaceBucketLayout layout;
  final WorkspaceAspectBucket bucket;
  final bool isActive;
  final Color accent;
  final Color secondary;
  final Color tertiary;
  final Color ok;
  final Color warn;
  final Color dim;
  final Color line;
  final bool isLight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    const pad = 6.0;
    final innerW = math.max(1.0, size.width - pad * 2);
    final innerH = math.max(1.0, size.height - pad * 2);
    final cellW = innerW / bucket.cols;
    final cellH = innerH / bucket.rows;

    // Subtle background grid dots for spatial grounding.
    final dotPaint = Paint()
      ..color = line.withValues(alpha: isLight ? 0.35 : 0.25)
      ..style = PaintingStyle.fill;
    for (var col = 1; col < bucket.cols; col++) {
      for (var row = 1; row < bucket.rows; row++) {
        canvas.drawCircle(
          Offset(pad + col * cellW, pad + row * cellH),
          0.6,
          dotPaint,
        );
      }
    }

    if (layout.tiles.isEmpty) {
      final emptyRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pad + 4, pad + 4, innerW - 8, innerH - 8),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        emptyRect,
        Paint()
          ..color = dim.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      return;
    }

    const gap = 2.0;
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    final detailPaint = Paint()
      ..style = PaintingStyle.fill
      ..strokeCap = StrokeCap.round;

    for (final tile in layout.tiles) {
      final left = pad + tile.col * cellW + gap * 0.5;
      final top = pad + tile.row * cellH + gap * 0.5;
      final width = math.max(2.0, tile.colSpan * cellW - gap);
      final height = math.max(2.0, tile.rowSpan * cellH - gap);
      final rect = Rect.fromLTWH(left, top, width, height);
      final radius =
          (tile.type == WorkspaceModuleType.layoutSwitch ||
              tile.type == WorkspaceModuleType.actionButton ||
              tile.type == WorkspaceModuleType.quickChips)
          ? math.min(height * 0.45, 6.0)
          : 3.5;
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

      final (fillColor, borderColor, glyphColor) = _colorsFor(tile.type);
      fillPaint.color = fillColor;
      strokePaint.color = borderColor;
      detailPaint.color = glyphColor;

      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, strokePaint);

      _paintTileMotif(canvas, rect, tile.type, detailPaint);
    }
  }

  (Color fill, Color border, Color glyph) _colorsFor(WorkspaceModuleType type) {
    final boost = isActive ? 0.08 : 0.0;
    return switch (type) {
      WorkspaceModuleType.artwork => (
        accent.withValues(alpha: 0.28 + boost),
        accent.withValues(alpha: 0.62 + boost),
        accent.withValues(alpha: 0.85),
      ),
      WorkspaceModuleType.transport => (
        secondary.withValues(alpha: 0.24 + boost),
        secondary.withValues(alpha: 0.54 + boost),
        secondary.withValues(alpha: 0.85),
      ),
      WorkspaceModuleType.lyrics => (
        tertiary.withValues(alpha: 0.22 + boost),
        tertiary.withValues(alpha: 0.50 + boost),
        tertiary.withValues(alpha: 0.80),
      ),
      WorkspaceModuleType.queue => (
        ok.withValues(alpha: 0.18 + boost),
        ok.withValues(alpha: 0.46 + boost),
        ok.withValues(alpha: 0.78),
      ),
      WorkspaceModuleType.visualizer => (
        warn.withValues(alpha: 0.20 + boost),
        warn.withValues(alpha: 0.50 + boost),
        warn.withValues(alpha: 0.82),
      ),
      WorkspaceModuleType.equalizer => (
        secondary.withValues(alpha: 0.18 + boost),
        secondary.withValues(alpha: 0.45 + boost),
        secondary.withValues(alpha: 0.75),
      ),
      WorkspaceModuleType.audioSpecs => (
        dim.withValues(alpha: 0.18 + boost),
        dim.withValues(alpha: 0.42 + boost),
        dim.withValues(alpha: 0.72),
      ),
      WorkspaceModuleType.sessions => (
        tertiary.withValues(alpha: 0.16 + boost),
        tertiary.withValues(alpha: 0.40 + boost),
        tertiary.withValues(alpha: 0.70),
      ),
      WorkspaceModuleType.library => (
        dim.withValues(alpha: 0.16 + boost),
        dim.withValues(alpha: 0.38 + boost),
        dim.withValues(alpha: 0.68),
      ),
      WorkspaceModuleType.layoutSwitch => (
        accent.withValues(alpha: 0.18 + boost),
        accent.withValues(alpha: 0.55 + boost),
        accent.withValues(alpha: 0.85),
      ),
      WorkspaceModuleType.trackInfo ||
      WorkspaceModuleType.upNextPreview ||
      WorkspaceModuleType.clock => (
        dim.withValues(alpha: 0.18 + boost),
        dim.withValues(alpha: 0.44 + boost),
        dim.withValues(alpha: 0.78),
      ),
      WorkspaceModuleType.seekbar ||
      WorkspaceModuleType.playbackButtons ||
      WorkspaceModuleType.volumeSlider => (
        secondary.withValues(alpha: 0.22 + boost),
        secondary.withValues(alpha: 0.52 + boost),
        secondary.withValues(alpha: 0.82),
      ),
      WorkspaceModuleType.actionBar ||
      WorkspaceModuleType.actionButton ||
      WorkspaceModuleType.rating ||
      WorkspaceModuleType.quickChips => (
        accent.withValues(alpha: 0.18 + boost),
        accent.withValues(alpha: 0.50 + boost),
        accent.withValues(alpha: 0.82),
      ),
      WorkspaceModuleType.signalPath => (
        warn.withValues(alpha: 0.18 + boost),
        warn.withValues(alpha: 0.46 + boost),
        warn.withValues(alpha: 0.78),
      ),
      WorkspaceModuleType.albumTracklist => (
        ok.withValues(alpha: 0.18 + boost),
        ok.withValues(alpha: 0.44 + boost),
        ok.withValues(alpha: 0.76),
      ),
      WorkspaceModuleType.spacer => (
        dim.withValues(alpha: 0.06),
        dim.withValues(alpha: 0.22),
        dim.withValues(alpha: 0.35),
      ),
    };
  }

  void _paintTileMotif(
    Canvas canvas,
    Rect rect,
    WorkspaceModuleType type,
    Paint paint,
  ) {
    if (rect.width < 8 || rect.height < 6) return;

    switch (type) {
      case WorkspaceModuleType.artwork:
        final radius = math.min(rect.width, rect.height) * 0.22;
        if (radius >= 2.0) {
          canvas.drawCircle(
            rect.center,
            radius,
            Paint()
              ..color = paint.color.withValues(alpha: 0.45)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.1,
          );
          canvas.drawCircle(rect.center, math.max(1.0, radius * 0.28), paint);
        }
      case WorkspaceModuleType.transport:
        final barY = rect.top + rect.height * 0.38;
        final inset = math.min(6.0, rect.width * 0.15);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              rect.left + inset,
              barY,
              math.max(2.0, rect.width - inset * 2),
              1.6,
            ),
            const Radius.circular(1),
          ),
          paint,
        );
        final dotY = rect.top + rect.height * 0.68;
        final cx = rect.center.dx;
        final spread = math.min(7.0, rect.width * 0.2);
        canvas.drawCircle(Offset(cx - spread, dotY), 1.2, paint);
        canvas.drawCircle(Offset(cx, dotY), 1.8, paint);
        canvas.drawCircle(Offset(cx + spread, dotY), 1.2, paint);
      case WorkspaceModuleType.lyrics:
      case WorkspaceModuleType.queue:
      case WorkspaceModuleType.library:
      case WorkspaceModuleType.albumTracklist:
      case WorkspaceModuleType.trackInfo:
        final lineCount = rect.height >= 24 ? 3 : 2;
        final inset = math.min(5.0, rect.width * 0.14);
        final availW = math.max(2.0, rect.width - inset * 2);
        final stepY = rect.height / (lineCount + 1);
        for (var i = 0; i < lineCount; i++) {
          final frac = i == 0 ? 0.72 : (i == 1 ? 0.9 : 0.58);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                rect.left + inset,
                rect.top + stepY * (i + 1) - 0.8,
                availW * frac,
                1.6,
              ),
              const Radius.circular(1),
            ),
            paint,
          );
        }
      case WorkspaceModuleType.visualizer:
      case WorkspaceModuleType.equalizer:
        const bars = 5;
        final inset = math.min(5.0, rect.width * 0.14);
        final availW = math.max(4.0, rect.width - inset * 2);
        final slotW = availW / bars;
        final barW = math.max(1.2, slotW * 0.55);
        const heights = <double>[0.38, 0.72, 0.52, 0.85, 0.44];
        final baseBottom = rect.bottom - math.min(3.5, rect.height * 0.18);
        final maxH = math.max(2.0, rect.height * 0.58);
        for (var i = 0; i < bars; i++) {
          final h = maxH * heights[i];
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                rect.left + inset + i * slotW + (slotW - barW) * 0.5,
                baseBottom - h,
                barW,
                h,
              ),
              const Radius.circular(0.8),
            ),
            paint,
          );
        }
      case WorkspaceModuleType.audioSpecs:
      case WorkspaceModuleType.sessions:
      case WorkspaceModuleType.signalPath:
      case WorkspaceModuleType.upNextPreview:
      case WorkspaceModuleType.clock:
        final pillW = math.min(rect.width * 0.55, 22.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: rect.center, width: pillW, height: 2.0),
            const Radius.circular(1),
          ),
          paint,
        );
      case WorkspaceModuleType.seekbar:
      case WorkspaceModuleType.volumeSlider:
        final inset = math.min(5.0, rect.width * 0.14);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              rect.left + inset,
              rect.center.dy - 0.9,
              math.max(2.0, rect.width - inset * 2),
              1.8,
            ),
            const Radius.circular(1),
          ),
          paint,
        );
      case WorkspaceModuleType.playbackButtons:
      case WorkspaceModuleType.actionBar:
      case WorkspaceModuleType.rating:
      case WorkspaceModuleType.quickChips:
        final cx = rect.center.dx;
        final cy = rect.center.dy;
        final spread = math.min(7.0, rect.width * 0.22);
        canvas.drawCircle(Offset(cx - spread, cy), 1.2, paint);
        canvas.drawCircle(Offset(cx, cy), 1.6, paint);
        canvas.drawCircle(Offset(cx + spread, cy), 1.2, paint);
      case WorkspaceModuleType.layoutSwitch:
      case WorkspaceModuleType.actionButton:
        final pillW = math.min(rect.width * 0.48, 16.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: rect.center, width: pillW, height: 1.8),
            const Radius.circular(1),
          ),
          paint,
        );
      case WorkspaceModuleType.spacer:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _LayoutWireframePainter oldDelegate) =>
      oldDelegate.layout != layout ||
      oldDelegate.bucket != bucket ||
      oldDelegate.isActive != isActive ||
      oldDelegate.accent != accent ||
      oldDelegate.secondary != secondary ||
      oldDelegate.tertiary != tertiary ||
      oldDelegate.ok != ok ||
      oldDelegate.warn != warn ||
      oldDelegate.dim != dim ||
      oldDelegate.line != line ||
      oldDelegate.isLight != isLight;
}
