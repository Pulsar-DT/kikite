import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/widgets.dart';
import '../../../shared/widgets/star_rating.dart';
import '../../player/player_widgets.dart';

/// Upgraded Album Artwork module supporting `artShape` (`rounded`, `square`,
/// `circle`, `vinyl`), `artEdgeFade` (`none`, `bottom`, `radial`), `artFit`
/// (`contain`, `cover`), `elevatedShadow`, and `titleStyle` (`below`,
/// `overlay`, `hidden`, `title_only`).
class WorkspaceArtworkModule extends ConsumerWidget {
  const WorkspaceArtworkModule({
    super.key,
    this.titleStyle = 'below',
    this.artFit = 'contain',
    this.artShape = 'rounded',
    this.artEdgeFade = 'none',
    this.elevatedShadow = false,
    this.tileRadiusOverride,
  });

  final String titleStyle;
  final String artFit;
  final String artShape;
  final String artEdgeFade;
  final bool elevatedShadow;
  final double? tileRadiusOverride;

  double _resolvedRadius(double artSize) {
    switch (artShape) {
      case 'square':
        return 0.0;
      case 'circle':
      case 'vinyl':
        return artSize * 0.5;
      case 'rounded':
      default:
        final preferred = tileRadiusOverride ?? 16.0;
        return preferred.clamp(0.0, artSize * 0.5).toDouble();
    }
  }

  Widget _applyEdgeFade(Widget child) {
    switch (artEdgeFade) {
      case 'bottom':
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: <double>[0.0, 0.65, 1.0],
          ).createShader(bounds),
          child: child,
        );
      case 'radial':
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const RadialGradient(
            radius: 0.72,
            colors: <Color>[
              Colors.white,
              Colors.white,
              Colors.transparent,
            ],
            stops: <double>[0.0, 0.62, 1.0],
          ).createShader(bounds),
          child: child,
        );
      case 'none':
      default:
        return child;
    }
  }

  Widget _wrapShadow(Widget child, {required double radius, required bool circular}) {
    if (!elevatedShadow) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(radius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.44),
            blurRadius: 36,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildShapedArtwork({
    required String coverIdOrUrl,
    required double size,
    required bool playing,
  }) {
    final radius = _resolvedRadius(size);
    final isCircular = artShape == 'circle' || artShape == 'vinyl';

    Widget art;
    if (artShape == 'vinyl') {
      art = _SpinningVinylDisc(
        coverIdOrUrl: coverIdOrUrl,
        size: size,
        playing: playing,
      );
    } else if (artShape == 'circle') {
      art = SizedBox(
        width: size,
        height: size,
        child: ClipOval(
          child: CoverArtView(
            coverIdOrUrl: coverIdOrUrl,
            size: size,
            radius: 0,
          ),
        ),
      );
    } else {
      art = CoverArtView(
        coverIdOrUrl: coverIdOrUrl,
        size: size,
        radius: radius,
      );
    }

    art = _applyEdgeFade(art);
    return _wrapShadow(art, radius: radius, circular: isCircular);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pb = ref.watch(
      playbackProvider.select(
        (p) => (track: p.currentTrack, playing: p.playing),
      ),
    );
    final track = pb.track;
    final playing = pb.playing;
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        track != null &&
        activeSrv != null &&
        !usesPublicShareFor(activeSrv, publicShare, track.id);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final uiScale = AppScale.of(context);
        final textScale = math
            .max(uiScale, (w / 340.0).clamp(1.0, 1.45))
            .clamp(1.0, 1.55);

        if (track == null) {
          if (titleStyle == 'title_only') return const SizedBox.shrink();
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.disc3,
                    size: math
                        .min(36.0 * uiScale, math.min(w, h) * 0.4)
                        .clamp(16.0, 54.0),
                    color: c.faint,
                  ),
                  if (h >= 72) ...[
                    const SizedBox(height: 6),
                    Text(
                      context.l10n.playerNothingPlaying,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: (12.0 * textScale).clamp(12.0, 18.0),
                        color: c.dim,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        // Cover-only mode (either configured or tiny tile).
        if (titleStyle == 'hidden' || h < 76 || w < 110) {
          if (artFit == 'cover' &&
              artShape != 'circle' &&
              artShape != 'vinyl') {
            final artSize = math.max(w, h);
            final coverWidget = ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                child: CoverArtView(
                  coverIdOrUrl: track.coverArt,
                  size: artSize,
                  radius: 0,
                ),
              ),
            );
            final faded = _applyEdgeFade(coverWidget);
            if (artShape == 'square') return faded;
            final r = _resolvedRadius(math.min(w, h));
            if (r <= 0.1) return faded;
            return ClipRRect(
              borderRadius: BorderRadius.circular(r),
              child: faded,
            );
          }
          final pad = artShape == 'vinyl' ? 8.0 : 12.0;
          final artSize = math.max(24.0, math.min(w, h) - pad);
          return Center(
            child: _buildShapedArtwork(
              coverIdOrUrl: track.coverArt,
              size: artSize,
              playing: playing,
            ),
          );
        }

        final hasNavigableArtist =
            hasAccount && track.navigableArtists.any((a) => a.id.isNotEmpty);
        final canNavigateAlbum = hasAccount && track.albumId.isNotEmpty;

        void openArtist() => unawaited(
          navigateToArtistOrPick(
            context,
            track.navigableArtists,
            onBeforeNavigate: () =>
                ref.read(playerSurfaceProvider.notifier).collapseToMini(),
          ),
        );

        void openAlbum() {
          ref.read(playerSurfaceProvider.notifier).collapseToMini();
          unawaited(
            context.push('/album/${Uri.encodeComponent(track.albumId)}'),
          );
        }

        // Title-only typography mode.
        if (titleStyle == 'title_only') {
          final titleOnlyScale = math.min(
            textScale,
            (h / 80.0).clamp(1.0, 1.55),
          );
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: math.max(24.0, w - 28.0),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              track.title,
                              maxLines: h >= 115 ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: ((h >= 110 ? 18.0 : 14.0) *
                                        titleOnlyScale)
                                    .clamp(14.0, 28.0),
                                fontWeight: FontWeight.w700,
                                color: c.text,
                              ),
                            ),
                          ),
                          if (track.isExplicit) ...[
                            const SizedBox(width: 6),
                            const ExplicitBadge(compact: true),
                          ],
                        ],
                      ),
                      if (track.formattedArtist.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        GestureDetector(
                          onTap: hasNavigableArtist ? openArtist : null,
                          child: Text(
                            track.formattedArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: (13.0 * titleOnlyScale).clamp(
                                13.0,
                                20.0,
                              ),
                              color: c.dim,
                            ),
                          ),
                        ),
                      ],
                      if (h >= 96 && track.album.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: canNavigateAlbum ? openAlbum : null,
                          child: Text(
                            track.album,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: (11.0 * titleOnlyScale).clamp(
                                11.0,
                                17.0,
                              ),
                              color: c.faint,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        // Title overlay mode: full cover art with bottom gradient scrim.
        if (titleStyle == 'overlay') {
          final artSize = math.max(44.0, math.min(w, h) - 12);
          final overlayScale = math.min(
            textScale,
            (artSize / 160.0).clamp(1.0, 1.55),
          );
          final radius = _resolvedRadius(artSize);
          final isCircular = artShape == 'circle' || artShape == 'vinyl';

          Widget content = SizedBox(
            width: artSize,
            height: artSize,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _applyEdgeFade(
                  artShape == 'vinyl'
                      ? _SpinningVinylDisc(
                          coverIdOrUrl: track.coverArt,
                          size: artSize,
                          playing: playing,
                        )
                      : CoverArtView(
                          coverIdOrUrl: track.coverArt,
                          size: artSize,
                          radius: 0,
                        ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 24, 10, 8),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xCC000000)],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: isCircular
                          ? CrossAxisAlignment.center
                          : CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: isCircular
                              ? MainAxisAlignment.center
                              : MainAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: isCircular
                                    ? TextAlign.center
                                    : TextAlign.start,
                                style: TextStyle(
                                  fontSize: (13.0 * overlayScale).clamp(
                                    13.0,
                                    21.0,
                                  ),
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (track.isExplicit) ...[
                              const SizedBox(width: 5),
                              const ExplicitBadge(
                                compact: true,
                                onDarkOverlay: true,
                              ),
                            ],
                          ],
                        ),
                        if (track.formattedArtist.isNotEmpty)
                          GestureDetector(
                            onTap: hasNavigableArtist ? openArtist : null,
                            child: Text(
                              track.formattedArtist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: isCircular
                                  ? TextAlign.center
                                  : TextAlign.start,
                              style: TextStyle(
                                fontSize: (11.0 * overlayScale).clamp(
                                  11.0,
                                  17.0,
                                ),
                                color: Colors.white.withValues(alpha: 0.78),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );

          content = isCircular
              ? ClipOval(child: content)
              : ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: content,
                );

          return Center(
            child: _wrapShadow(content, radius: radius, circular: isCircular),
          );
        }

        // Horizontal mode when wide & short.
        if (w > h * 1.25 && h < 190) {
          final artSize = math.max(40.0, h - 20).clamp(40.0, 140.0);
          final hTextScale = math.min(textScale, (h / 90.0).clamp(1.0, 1.55));
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _buildShapedArtwork(
                  coverIdOrUrl: track.coverArt,
                  size: artSize,
                  playing: playing,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: (14.0 * hTextScale).clamp(14.0, 22.0),
                                fontWeight: FontWeight.w600,
                                color: c.text,
                              ),
                            ),
                          ),
                          if (track.isExplicit) ...[
                            const SizedBox(width: 5),
                            const ExplicitBadge(compact: true),
                          ],
                        ],
                      ),
                      if (track.formattedArtist.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: hasNavigableArtist ? openArtist : null,
                          child: Text(
                            track.formattedArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: (12.0 * hTextScale).clamp(12.0, 18.0),
                              color: c.dim,
                            ),
                          ),
                        ),
                      ],
                      if (h >= 110 && track.album.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        GestureDetector(
                          onTap: canNavigateAlbum ? openAlbum : null,
                          child: Text(
                            track.album,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: (11.0 * hTextScale).clamp(11.0, 16.0),
                              color: c.faint,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Vertical mode for tall or balanced tiles.
        final showAlbum = h >= 210 && track.album.isNotEmpty;
        final vTextScale = math.min(textScale, (h / 160.0).clamp(1.0, 1.55));
        final textBlockH = (showAlbum ? 62.0 : 44.0) * vTextScale;
        final artSize = math
            .min(w - 24, h - textBlockH - 24)
            .clamp(44.0, 340.0 * uiScale);

        return Padding(
          padding: EdgeInsets.all(h < 115 ? 6 : 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _buildShapedArtwork(
                    coverIdOrUrl: track.coverArt,
                    size: artSize,
                    playing: playing,
                  ),
                ),
              ),
              SizedBox(height: h < 115 ? 4 : 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: (14.0 * vTextScale).clamp(14.0, 22.0),
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                  ),
                  if (track.isExplicit) ...[
                    const SizedBox(width: 5),
                    const ExplicitBadge(compact: true),
                  ],
                ],
              ),
              if (track.formattedArtist.isNotEmpty)
                GestureDetector(
                  onTap: hasNavigableArtist ? openArtist : null,
                  child: Text(
                    track.formattedArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: (12.0 * vTextScale).clamp(12.0, 18.0),
                      color: c.dim,
                    ),
                  ),
                ),
              if (showAlbum)
                GestureDetector(
                  onTap: canNavigateAlbum ? openAlbum : null,
                  child: Text(
                    track.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: (11.0 * vTextScale).clamp(11.0, 16.0),
                      color: c.faint,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Spinning dark vinyl record disc with concentric grooves, subtle specular
/// sheen, and centered cover art label. Rotates smoothly while [playing].
class _SpinningVinylDisc extends StatefulWidget {
  const _SpinningVinylDisc({
    required this.coverIdOrUrl,
    required this.size,
    required this.playing,
  });

  final String coverIdOrUrl;
  final double size;
  final bool playing;

  @override
  State<_SpinningVinylDisc> createState() => _SpinningVinylDiscState();
}

class _SpinningVinylDiscState extends State<_SpinningVinylDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncSpin();
  }

  @override
  void didUpdateWidget(covariant _SpinningVinylDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playing != widget.playing) {
      _syncSpin();
    }
  }

  void _syncSpin() {
    if (_disableAnimations || !widget.playing) {
      if (_spinController.isAnimating) {
        _spinController.stop();
      }
    } else if (!_spinController.isAnimating) {
      unawaited(_spinController.repeat());
    }
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final labelSize = (widget.size * 0.44).clamp(16.0, widget.size * 0.56);
    final spindleSize = (widget.size * 0.055).clamp(4.0, 14.0);

    return RepaintBoundary(
      child: RotationTransition(
        turns: _spinController,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: ClipOval(
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size.square(widget.size),
                  painter: const _VinylGroovesPainter(),
                ),
                ClipOval(
                  child: CoverArtView(
                    coverIdOrUrl: widget.coverIdOrUrl,
                    size: labelSize,
                    radius: 0,
                  ),
                ),
                Container(
                  width: spindleSize,
                  height: spindleSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF0E0F12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VinylGroovesPainter extends CustomPainter {
  const _VinylGroovesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = math.min(size.width, size.height) * 0.5;
    if (radius <= 2) return;

    // Deep glossy vinyl base disc.
    final basePaint = Paint()
      ..shader = const RadialGradient(
        colors: <Color>[
          Color(0xFF1A1B20),
          Color(0xFF0D0E12),
          Color(0xFF16171C),
          Color(0xFF090A0D),
        ],
        stops: <double>[0.0, 0.45, 0.78, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, basePaint);

    // Subtle specular sheen across opposite quadrants.
    final sheenPaint = Paint()
      ..shader = SweepGradient(
        colors: <Color>[
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.11),
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.09),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.14, 0.28, 0.50, 0.64, 0.78],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, sheenPaint);

    // Concentric micro-grooves between label edge and rim.
    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75
      ..color = Colors.white.withValues(alpha: 0.065);
    final startR = radius * 0.48;
    final endR = radius * 0.96;
    final step = math.max(2.6, (endR - startR) / 14.0);
    for (var r = startR; r < endR; r += step) {
      canvas.drawCircle(center, r, groovePaint);
    }

    // Crisp outer rim highlight.
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.16);
    canvas.drawCircle(center, radius - 0.6, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _VinylGroovesPainter oldDelegate) => false;
}
