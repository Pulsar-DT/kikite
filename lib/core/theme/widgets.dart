import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api/subsonic_auth.dart';
import '../api/subsonic_models.dart';
import '../cache/cover_disk_cache.dart';
import '../desktop/desktop_shortcuts.dart';
import '../desktop/drag_payload.dart';
import '../downloads/download_storage.dart';
import '../theme/haptics.dart';
import '../theme/tokens.dart';
import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../shared/widgets/star_rating.dart';

int quantizeCoverBucketPx(int rawPx) =>
    rawPx <= 128 ? 128 : (rawPx <= 280 ? 256 : (rawPx <= 520 ? 384 : 640));

/// Cover image widget using CoverSizes tokens with graceful fallback & rounded corners.
class CoverArtView extends ConsumerWidget {
  const CoverArtView({
    super.key,
    required this.coverIdOrUrl,
    required this.size,
    this.radius = AppTokens.radiusMd,
    this.isCircular = false,
    this.fallbackIcon = LucideIcons.disc3,
  });

  final String coverIdOrUrl;
  final double size;
  final double radius;
  final bool isCircular;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final dlCoverPath = ref.watch(
      downloadsProvider.select((d) => d.localCoverPathFor(coverIdOrUrl)),
    );
    final localLibraryCoverPath = (srv?.isLocal ?? false)
        ? ref.watch(
            localLibraryIndexProvider.select(
              (idx) => idx.localCoverPathFor(coverIdOrUrl),
            ),
          )
        : null;
    final localCoverPath = dlCoverPath ?? localLibraryCoverPath;
    final rawPx = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final bucketPx = quantizeCoverBucketPx(rawPx);
    final uri = buildCoverArtUri(srv, coverIdOrUrl, size: bucketPx);

    final placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.card,
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircular ? null : BorderRadius.circular(radius),
        border: (!isCircular && radius <= 0) ? null : Border.all(color: c.line),
      ),
      alignment: Alignment.center,
      child: Icon(
        fallbackIcon,
        size: (size * 0.42).clamp(16, 48),
        color: c.faint,
      ),
    );

    final localImg = localCoverPath == null
        ? null
        : DownloadStorage.buildLocalImage(
            path: localCoverPath,
            width: size,
            height: size,
            cacheWidth: bucketPx,
            cacheHeight: bucketPx,
            filterQuality: size <= 96 ? FilterQuality.low : FilterQuality.medium,
            fallback: placeholder,
          );

    if (localImg == null && uri == null) return placeholder;

    final filterQuality = size <= 96 ? FilterQuality.low : FilterQuality.medium;
    final diskCache = localImg == null
        ? ref.watch(coverDiskCacheProvider)
        : null;

    final Widget img;
    final customHeaders = srv != null && srv.customHeaders.isNotEmpty
        ? srv.customHeaders
        : null;
    if (localImg != null) {
      img = localImg;
    } else if (diskCache != null &&
        diskCache.isSupported &&
        customHeaders == null &&
        srv?.allowSelfSignedCert != true) {
      img = _DiskCachedCoverImage(
        cache: diskCache,
        uri: uri!,
        size: size,
        bucketPx: bucketPx,
        filterQuality: filterQuality,
        placeholder: placeholder,
      );
    } else {
      img = Image.network(
        uri.toString(),
        headers: customHeaders,
        width: size,
        height: size,
        cacheWidth: bucketPx,
        cacheHeight: bucketPx,
        gaplessPlayback: true,
        filterQuality: filterQuality,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    final Widget clipped;
    if (isCircular) {
      clipped = ClipOval(child: img);
    } else if (radius <= 0) {
      clipped = img;
    } else {
      clipped = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: img,
      );
    }
    return SizedBox.square(
      dimension: size,
      child: AspectRatio(aspectRatio: 1, child: clipped),
    );
  }
}

class _DiskCachedCoverImage extends StatefulWidget {
  const _DiskCachedCoverImage({
    required this.cache,
    required this.uri,
    required this.size,
    required this.bucketPx,
    required this.filterQuality,
    required this.placeholder,
  });

  final CoverDiskCache cache;
  final Uri uri;
  final double size;
  final int bucketPx;
  final FilterQuality filterQuality;
  final Widget placeholder;

  @override
  State<_DiskCachedCoverImage> createState() => _DiskCachedCoverImageState();
}

class _DiskCachedCoverImageState extends State<_DiskCachedCoverImage> {
  String? _resolvedPath;
  int _loadGen = 0;

  @override
  void initState() {
    super.initState();
    _syncOrLoad();
  }

  @override
  void didUpdateWidget(covariant _DiskCachedCoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final urlChanged =
        CoverDiskCache.canonicalizeCoverUrl(oldWidget.uri.toString()) !=
        CoverDiskCache.canonicalizeCoverUrl(widget.uri.toString());
    if (oldWidget.cache != widget.cache ||
        oldWidget.bucketPx != widget.bucketPx ||
        urlChanged) {
      _syncOrLoad(clearOnMiss: urlChanged || oldWidget.cache != widget.cache);
    }
  }

  void _syncOrLoad({bool clearOnMiss = true}) {
    final url = widget.uri.toString();
    final cachedPath = widget.cache.getCachedPathSync(url, widget.bucketPx);
    if (cachedPath != null) {
      ++_loadGen;
      _resolvedPath = cachedPath;
      unawaited(widget.cache.touch(url, widget.bucketPx));
      return;
    }
    if (clearOnMiss) {
      _resolvedPath = null;
    }
    final gen = ++_loadGen;
    unawaited(_fetch(gen, widget.uri, widget.bucketPx));
  }

  Future<void> _fetch(int gen, Uri uri, int bucketPx) async {
    final path = await widget.cache.getOrFetch(uri, bucketPx);
    if (!mounted || gen != _loadGen) return;
    if (path != null && path != _resolvedPath) {
      setState(() => _resolvedPath = path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = _resolvedPath;
    if (path == null) return widget.placeholder;
    return DownloadStorage.buildLocalImage(
          path: path,
          width: widget.size,
          height: widget.size,
          cacheWidth: widget.bucketPx,
          cacheHeight: widget.bucketPx,
          filterQuality: widget.filterQuality,
          fallback: widget.placeholder,
        ) ??
        widget.placeholder;
  }
}

/// Playlist artwork: renders explicit playlist `coverArt` (e.g. Onzoku `pl-<id>`)
/// when present, otherwise a crisp 2×2 collage from [fallbackCoverIds] or
/// [playlist.entries], or a single cover / music icon placeholder.
class PlaylistCoverArt extends StatelessWidget {
  const PlaylistCoverArt({
    super.key,
    required this.playlist,
    this.size = 40,
    this.borderRadius = 6,
    this.fallbackCoverIds = const [],
  });

  final Playlist playlist;
  final double size;
  final double borderRadius;
  final List<String> fallbackCoverIds;

  List<String> _resolveFallbackCovers() {
    final seen = <String>{};
    final out = <String>[];
    void addId(String raw) {
      final id = raw.trim();
      if (id.isNotEmpty && seen.add(id)) {
        out.add(id);
      }
    }

    for (final id in fallbackCoverIds) {
      addId(id);
      if (out.length >= 4) return out;
    }
    for (final t in playlist.entries) {
      final id = t.coverArt.isNotEmpty
          ? t.coverArt
          : (t.albumId.isNotEmpty ? 'al-${t.albumId}' : '');
      addId(id);
      if (out.length >= 4) return out;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    if (playlist.coverArt.isNotEmpty) {
      return CoverArtView(
        coverIdOrUrl: playlist.coverArt,
        size: size,
        radius: borderRadius,
        fallbackIcon: LucideIcons.listMusic,
      );
    }

    final covers = _resolveFallbackCovers();
    if (covers.length >= 2) {
      final half = size / 2;
      final slots = covers.length == 2
          ? [covers[0], covers[1], covers[1], covers[0]]
          : [
              covers[0],
              covers[1],
              covers[2 % covers.length],
              covers[3 % covers.length],
            ];
      final collage = SizedBox(
        width: size,
        height: size,
        child: Column(
          children: [
            Row(
              children: [
                CoverArtView(
                  coverIdOrUrl: slots[0],
                  size: half,
                  radius: 0,
                  fallbackIcon: LucideIcons.listMusic,
                ),
                CoverArtView(
                  coverIdOrUrl: slots[1],
                  size: half,
                  radius: 0,
                  fallbackIcon: LucideIcons.listMusic,
                ),
              ],
            ),
            Row(
              children: [
                CoverArtView(
                  coverIdOrUrl: slots[2],
                  size: half,
                  radius: 0,
                  fallbackIcon: LucideIcons.listMusic,
                ),
                CoverArtView(
                  coverIdOrUrl: slots[3],
                  size: half,
                  radius: 0,
                  fallbackIcon: LucideIcons.listMusic,
                ),
              ],
            ),
          ],
        ),
      );
      if (borderRadius <= 0) return collage;
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: collage,
      );
    }

    return CoverArtView(
      coverIdOrUrl: covers.isNotEmpty ? covers.first : '',
      size: size,
      radius: borderRadius,
      fallbackIcon: LucideIcons.listMusic,
    );
  }
}

/// Lightweight 3-bar animated playing indicator respecting reduced-motion settings.
class PlayingIndicator extends StatefulWidget {
  const PlayingIndicator({
    super.key,
    this.isPlaying = true,
    this.color,
    this.size = 14,
  });

  final bool isPlaying;
  final Color? color;
  final double size;

  @override
  State<PlayingIndicator> createState() => _PlayingIndicatorState();
}

class _PlayingIndicatorState extends State<PlayingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant PlayingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    if (widget.isPlaying && !_reduceMotion) {
      if (!_ctrl.isAnimating) {
        unawaited(_ctrl.repeat());
      }
    } else {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barColor = widget.color ?? context.colors.accent;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _PlayingBarsPainter(
            animation: _ctrl,
            color: barColor,
            animated: widget.isPlaying && !_reduceMotion,
            isPlaying: widget.isPlaying,
          ),
        ),
      ),
    );
  }
}

class _PlayingBarsPainter extends CustomPainter {
  _PlayingBarsPainter({
    required this.animation,
    required this.color,
    required this.animated,
    required this.isPlaying,
  }) : _paint = Paint()
         ..color = color
         ..style = PaintingStyle.fill
         ..isAntiAlias = true,
       super(repaint: animation);

  final Animation<double> animation;
  final Color color;
  final bool animated;
  final bool isPlaying;
  final Paint _paint;

  @override
  void paint(Canvas canvas, Size size) {
    final barWidth = size.width * 0.22;
    final gap = (size.width - barWidth * 3) / 2;
    final radius = Radius.circular(barWidth * 0.5);

    final List<double> heights;
    if (animated) {
      final phase = animation.value * 2 * math.pi;
      heights = [
        0.26 + 0.74 * (0.5 + 0.5 * math.sin(phase)),
        0.26 + 0.74 * (0.5 + 0.5 * math.sin(phase + 2.1)),
        0.26 + 0.74 * (0.5 + 0.5 * math.sin(phase + 4.2)),
      ];
    } else if (isPlaying) {
      heights = const [0.48, 0.88, 0.62];
    } else {
      heights = const [0.30, 0.50, 0.36];
    }

    for (var i = 0; i < 3; i++) {
      final x = i * (barWidth + gap);
      final h = (size.height * heights[i]).clamp(barWidth, size.height);
      final rect = Rect.fromLTWH(x, size.height - h, barWidth, h);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, radius), _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PlayingBarsPainter old) =>
      old.animation != animation ||
      old.color != color ||
      old.animated != animated ||
      old.isPlaying != isPlaying;
}

/// Track row supporting optional cover thumbnails.
class TrackRowTile extends StatefulWidget {
  const TrackRowTile({
    super.key,
    required this.track,
    this.index,
    this.showCover = false,
    this.isActive = false,
    this.isPlaying = false,
    this.enableDesktopDrag = false,
    this.onTap,
    this.onPlayNext,
    this.onAddToQueue,
    this.onOpenAlbum,
    this.onMenuPressed,
  });

  final Track track;
  final int? index;
  final bool showCover;
  final bool isActive;
  final bool isPlaying;
  final bool enableDesktopDrag;
  final VoidCallback? onTap;
  final VoidCallback? onPlayNext;
  final VoidCallback? onAddToQueue;
  final VoidCallback? onOpenAlbum;
  final void Function(Offset globalPos)? onMenuPressed;

  @override
  State<TrackRowTile> createState() => _TrackRowTileState();
}

class _TrackRowTileState extends State<TrackRowTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final track = widget.track;
    final isActive = widget.isActive;
    final isPlaying = widget.isPlaying;
    final supportsHover = isDesktopOS || kIsWeb;
    final showHoverAffordance =
        supportsHover && _hovered && widget.onTap != null;
    final coverId = track.coverArt.isNotEmpty
        ? track.coverArt
        : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
    final hasMenu =
        widget.onMenuPressed != null ||
        widget.onPlayNext != null ||
        widget.onAddToQueue != null ||
        widget.onOpenAlbum != null;

    Widget leadingIndex() {
      if (showHoverAffordance) {
        return Icon(
          isActive && isPlaying
              ? Icons.pause_rounded
              : Icons.play_arrow_rounded,
          size: 17,
          color: isActive ? c.accent : c.text,
        );
      }
      if (isActive) {
        return isPlaying
            ? Center(
                child: PlayingIndicator(
                  isPlaying: true,
                  color: c.accent,
                  size: 14,
                ),
              )
            : Icon(
                Icons.play_arrow_rounded,
                size: 16,
                color: c.accent,
              );
      }
      return Text(
        widget.index.toString(),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: c.text.withValues(alpha: 0.65),
          fontSize: 13,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    }

    Widget coverWidget() {
      final art = CoverArtView(
        coverIdOrUrl: coverId,
        size: CoverSizes.row,
        radius: 7,
      );
      if (widget.index != null || (!showHoverAffordance && !isActive)) {
        return art;
      }
      return SizedBox(
        width: CoverSizes.row,
        height: CoverSizes.row,
        child: Stack(
          fit: StackFit.expand,
          children: [
            art,
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(
                  alpha: showHoverAffordance ? 0.52 : 0.40,
                ),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Center(
                child: showHoverAffordance
                    ? Icon(
                        isActive && isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 20,
                        color: Colors.white,
                      )
                    : PlayingIndicator(
                        isPlaying: isPlaying,
                        color: c.isLight ? Colors.white : c.accent,
                        size: 14,
                      ),
              ),
            ),
          ],
        ),
      );
    }

    final tile = InkWell(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      onTap: widget.onTap == null
          ? null
          : () {
              AppHaptics.light();
              widget.onTap!();
            },
      child: Container(
        decoration: isActive
            ? BoxDecoration(
                color: Color.alphaBlend(
                  c.accent.withValues(alpha: 0.14),
                  c.elevated.withValues(alpha: 0.80),
                ),
                border: Border.all(color: c.accent.withValues(alpha: 0.35)),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              )
            : null,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.spaceMd,
          vertical: 9,
        ),
        child: Row(
          children: [
            if (widget.index != null)
              SizedBox(
                width: 32,
                child: leadingIndex(),
              ),
            if (widget.showCover) ...[
              coverWidget(),
              const SizedBox(width: AppTokens.spaceMd),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isActive ? c.accent : c.text,
                            fontSize: 14.5,
                            fontWeight:
                                isActive ? FontWeight.w600 : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (track.isExplicit) ...[
                        const SizedBox(width: 6),
                        const ExplicitBadge(compact: true),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.showCover && track.album.isNotEmpty
                        ? '${track.formattedArtist} · ${track.album}'
                        : (track.formattedArtist.isNotEmpty
                            ? track.formattedArtist
                            : track.album),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.text.withValues(alpha: isActive ? 0.78 : 0.68),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppTokens.spaceSm),
            Text(
              track.formattedDuration,
              style: TextStyle(
                color: c.text.withValues(alpha: isActive ? 0.84 : 0.68),
                fontSize: 12.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (hasMenu && widget.onMenuPressed != null)
              Builder(
                builder: (btnCtx) => IconButton(
                  tooltip: btnCtx.l10n.detailTrackOptions,
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    LucideIcons.ellipsisVertical,
                    size: 17,
                    color: c.text.withValues(alpha: isActive ? 0.84 : 0.72),
                  ),
                  onPressed: () {
                    final box = btnCtx.findRenderObject() as RenderBox?;
                    final pos = box != null
                        ? box.localToGlobal(box.size.center(Offset.zero))
                        : Offset.zero;
                    widget.onMenuPressed!(pos);
                  },
                ),
              )
            else if (hasMenu)
              PopupMenuButton<String>(
                tooltip: context.l10n.detailTrackOptions,
                padding: EdgeInsets.zero,
                icon: Icon(
                  LucideIcons.ellipsisVertical,
                  size: 17,
                  color: c.text.withValues(alpha: isActive ? 0.84 : 0.72),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'play':
                      widget.onTap?.call();
                    case 'next':
                      widget.onPlayNext?.call();
                    case 'queue':
                      widget.onAddToQueue?.call();
                    case 'album':
                      widget.onOpenAlbum?.call();
                  }
                },
                itemBuilder: (menuCtx) {
                  final l10n = menuCtx.l10n;
                  return [
                    PopupMenuItem(
                      value: 'play',
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 10,
                        children: [
                          Icon(LucideIcons.play, size: 16, color: c.dim),
                          Text(l10n.commonPlay),
                        ],
                      ),
                    ),
                    if (widget.onPlayNext != null)
                      PopupMenuItem(
                        value: 'next',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.listStart, size: 16, color: c.dim),
                            Text(l10n.actionPlayNext),
                          ],
                        ),
                      ),
                    if (widget.onAddToQueue != null)
                      PopupMenuItem(
                        value: 'queue',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.listPlus, size: 16, color: c.dim),
                            Text(l10n.actionAddToQueue),
                          ],
                        ),
                      ),
                    if (widget.onOpenAlbum != null)
                      PopupMenuItem(
                        value: 'album',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.disc3, size: 16, color: c.dim),
                            Text(l10n.actionGoToAlbum),
                          ],
                        ),
                      ),
                  ];
                },
              ),
          ],
        ),
      ),
    );

    final Widget result = supportsHover
        ? MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: tile,
          )
        : tile;

    if (!widget.enableDesktopDrag) return result;
    return DesktopMusicDraggable(
      payload: MusicDragPayload.track(widget.track),
      child: result,
    );
  }
}

double responsiveCardSize(double width) {
  if (width >= 1800) return 240;
  if (width >= 1400) return 216;
  if (width >= 1050) return 192;
  if (width >= AppLayoutClass.compactMax) return 172;
  return 148;
}

/// Standard album card used in horizontal Home rows and Library grids.
class AlbumCard extends StatefulWidget {
  const AlbumCard({
    super.key,
    required this.album,
    required this.onTap,
    this.onPlay,
    this.onPlayNext,
    this.onContextMenu,
    this.coverSize = CoverSizes.homeCard,
    this.enableDesktopDrag,
  });

  final Album album;
  final VoidCallback onTap;
  final VoidCallback? onPlay;
  final VoidCallback? onPlayNext;
  final ValueChanged<Offset>? onContextMenu;
  final double coverSize;
  final bool? enableDesktopDrag;

  @override
  State<AlbumCard> createState() => _AlbumCardState();
}

class _AlbumCardState extends State<AlbumCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final supportsHover = isDesktopOS || kIsWeb;
    final cover = CoverArtView(
      coverIdOrUrl: widget.album.coverArt.isNotEmpty
          ? widget.album.coverArt
          : widget.album.id,
      size: widget.coverSize,
      radius: AppTokens.radiusMd,
    );
    final coverContent = (supportsHover && widget.onPlay != null)
        ? SizedBox(
            width: widget.coverSize,
            height: widget.coverSize,
            child: Stack(
              fit: StackFit.expand,
              children: [
                cover,
                IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _hovered ? 1.0 : 0.0,
                    duration: AppTokens.uiMotion,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.45),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: IgnorePointer(
                    ignoring: !_hovered,
                    child: AnimatedOpacity(
                      opacity: _hovered ? 1.0 : 0.0,
                      duration: AppTokens.uiMotion,
                      child: AnimatedScale(
                        scale: _hovered ? 1.0 : 0.88,
                        duration: AppTokens.uiMotion,
                        curve: Curves.easeOutCubic,
                        child: Tooltip(
                          message: context.l10n.commonPlay,
                          child: Material(
                            color: c.accent,
                            shape: const CircleBorder(),
                            elevation: 4,
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () {
                                AppHaptics.light();
                                widget.onPlay!();
                              },
                              child: SizedBox(
                                width: 38,
                                height: 38,
                                child: Icon(
                                  Icons.play_arrow_rounded,
                                  size: 22,
                                  color: c.onAccent,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        : cover;
    final coverWithHover = supportsHover
        ? DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(
                color: _hovered
                    ? c.accent.withValues(alpha: 0.72)
                    : Colors.transparent,
                width: 1.5,
              ),
              boxShadow: _hovered
                  ? [
                      BoxShadow(
                        color: c.accent.withValues(alpha: 0.18),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: coverContent,
          )
        : coverContent;

    final interactive = GestureDetector(
      onSecondaryTapDown: widget.onContextMenu == null
          ? null
          : (d) => widget.onContextMenu!(d.globalPosition),
      onLongPressStart: widget.onContextMenu == null
          ? null
          : (d) {
              AppHaptics.medium();
              widget.onContextMenu!(d.globalPosition);
            },
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: () {
          AppHaptics.light();
          widget.onTap();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            coverWithHover,
            const SizedBox(height: 8),
            Row(
              children: [
                Flexible(
                  child: Text(
                    widget.album.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: (supportsHover && _hovered) ? c.accent : c.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (widget.album.isExplicit) ...[
                  const SizedBox(width: 5),
                  const ExplicitBadge(compact: true),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              widget.album.formattedArtist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
          ],
        ),
      ),
    );

    final card = SizedBox(
      width: widget.coverSize,
      child: supportsHover
          ? MouseRegion(
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: interactive,
            )
          : interactive,
    );

    return DesktopMusicDraggable(
      payload: MusicDragPayload.album(widget.album),
      enabled: widget.enableDesktopDrag,
      child: card,
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class NetworkErrorView extends StatelessWidget {
  const NetworkErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onBrowseDownloads,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onBrowseDownloads;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.wifiOff, size: 36, color: c.warn),
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                l10n.miscCouldNotLoadFromServer,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTokens.spaceXs),
              Text(
                message,
                style: TextStyle(color: c.dim, fontSize: 12.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTokens.spaceLg),
              Wrap(
                spacing: AppTokens.spaceSm,
                runSpacing: AppTokens.spaceSm,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(LucideIcons.refreshCw, size: 16),
                    label: Text(l10n.miscRetryNow),
                  ),
                  OutlinedButton.icon(
                    onPressed: onBrowseDownloads,
                    icon: const Icon(LucideIcons.download, size: 16),
                    label: Text(l10n.miscBrowseDownloads),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SkeletonCardRow extends StatelessWidget {
  const SkeletonCardRow({super.key, this.cardSize = CoverSizes.homeCard});
  final double cardSize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: cardSize + 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 6,
        separatorBuilder: (_, _) => const SizedBox(width: AppTokens.spaceMd),
        itemBuilder: (_, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: cardSize,
              height: cardSize,
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: cardSize * 0.78,
              height: 11,
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SkeletonAlbumGrid extends StatelessWidget {
  const SkeletonAlbumGrid({super.key, this.itemCount = 12});
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 205,
        mainAxisSpacing: AppTokens.spaceLg,
        crossAxisSpacing: AppTokens.spaceLg,
        childAspectRatio: 0.74,
      ),
      itemCount: itemCount,
      itemBuilder: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
            ),
          ),
          const SizedBox(height: 8),
          FractionallySizedBox(
            widthFactor: 0.78,
            child: Container(
              height: 12,
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 6),
          FractionallySizedBox(
            widthFactor: 0.52,
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: c.elevated.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SkeletonTrackList extends StatelessWidget {
  const SkeletonTrackList({super.key, this.itemCount = 10});
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceLg,
        vertical: AppTokens.spaceSm,
      ),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (_, idx) {
        final titleFactor = idx.isEven ? 0.62 : 0.48;
        final subFactor = idx.isEven ? 0.36 : 0.44;
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: 9,
          ),
          child: Row(
            children: [
              Container(
                width: CoverSizes.row,
                height: CoverSizes.row,
                decoration: BoxDecoration(
                  color: c.elevated,
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
              const SizedBox(width: AppTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      widthFactor: titleFactor,
                      child: Container(
                        height: 13,
                        decoration: BoxDecoration(
                          color: c.elevated,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    FractionallySizedBox(
                      widthFactor: subFactor,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: c.elevated.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Container(
                width: 34,
                height: 11,
                decoration: BoxDecoration(
                  color: c.elevated.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class MarqueeSegment {
  const MarqueeSegment({
    required this.text,
    this.style,
    this.onTap,
  });

  final String text;
  final TextStyle? style;
  final VoidCallback? onTap;
}

/// Smooth GPU-translated horizontal marquee for plain single-line text.
class MarqueeText extends StatelessWidget {
  const MarqueeText(
    this.text, {
    super.key,
    this.style,
    this.gap = 40.0,
    this.pixelsPerSecond = 28.0,
    this.pauseDuration = const Duration(milliseconds: 1800),
    this.trailing,
    this.trailingWidth = 0.0,
    this.trailingSpacing = 6.0,
    this.textAlign = TextAlign.left,
  });

  final String text;
  final TextStyle? style;
  final double gap;
  final double pixelsPerSecond;
  final Duration pauseDuration;
  final Widget? trailing;
  final double trailingWidth;
  final double trailingSpacing;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => InteractiveMarquee(
        segments: [MarqueeSegment(text: text, style: style)],
        gap: gap,
        pixelsPerSecond: pixelsPerSecond,
        pauseDuration: pauseDuration,
        trailing: trailing,
        trailingWidth: trailingWidth,
        trailingSpacing: trailingSpacing,
        textAlign: textAlign,
      );
}

/// Smooth GPU-translated horizontal marquee supporting individually clickable inline text segments
/// and an optional inline [trailing] widget (e.g. a square [ExplicitBadge]) that scrolls with the text.
class InteractiveMarquee extends StatefulWidget {
  const InteractiveMarquee({
    super.key,
    required this.segments,
    this.gap = 40.0,
    this.pixelsPerSecond = 28.0,
    this.pauseDuration = const Duration(milliseconds: 1800),
    this.trailing,
    this.trailingWidth = 0.0,
    this.trailingSpacing = 6.0,
    this.textAlign = TextAlign.left,
  });

  final List<MarqueeSegment> segments;
  final double gap;
  final double pixelsPerSecond;
  final Duration pauseDuration;
  final Widget? trailing;
  final double trailingWidth;
  final double trailingSpacing;
  final TextAlign textAlign;

  @override
  State<InteractiveMarquee> createState() => _InteractiveMarqueeState();
}

class _InteractiveMarqueeState extends State<InteractiveMarquee>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  Timer? _pauseTimer;
  double _scrollDistance = 0;
  bool _metricsSyncScheduled = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _ctrl.value = 0;
          _scheduleStart();
        }
      });
  }

  void _scheduleStart() {
    _pauseTimer?.cancel();
    if (_scrollDistance <= 0) return;
    _pauseTimer = Timer(widget.pauseDuration, () {
      if (!mounted || _scrollDistance <= 0) return;
      unawaited(_ctrl.forward(from: 0));
    });
  }

  void _syncMetrics(double contentWidth, double maxWidth) {
    final needed = contentWidth > maxWidth + 1 ? contentWidth + widget.gap : 0.0;
    if ((needed - _scrollDistance).abs() < 0.5) return;
    _scrollDistance = needed;
    _pauseTimer?.cancel();
    if (_metricsSyncScheduled) return;
    _metricsSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _metricsSyncScheduled = false;
      if (!mounted) return;
      _ctrl.stop();
      _ctrl.value = 0;
      if (_scrollDistance > 0) {
        final ms = ((_scrollDistance / widget.pixelsPerSecond) * 1000)
            .round()
            .clamp(1200, 60000);
        _ctrl.duration = Duration(milliseconds: ms);
        _scheduleStart();
      }
    });
  }

  String get _signature =>
      '${widget.segments.map((s) => '${s.text}:${s.style?.fontSize}').join('|')}|t:${widget.trailing != null ? widget.trailingWidth : 0}';

  @override
  void didUpdateWidget(covariant InteractiveMarquee oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldSig =
        '${oldWidget.segments.map((s) => '${s.text}:${s.style?.fontSize}').join('|')}|t:${oldWidget.trailing != null ? oldWidget.trailingWidth : 0}';
    if (oldSig != _signature) {
      _scrollDistance = 0;
      _pauseTimer?.cancel();
      _ctrl.stop();
      _ctrl.value = 0;
    }
  }

  final List<TapGestureRecognizer> _tapRecognizers = [];

  void _disposeTapRecognizers() {
    for (final r in _tapRecognizers) {
      r.dispose();
    }
    _tapRecognizers.clear();
  }

  @override
  void dispose() {
    _disposeTapRecognizers();
    _pauseTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Widget _buildRow(TextStyle baseStyle, {bool allowEllipsis = false}) {
    final children = <Widget>[];
    for (var i = 0; i < widget.segments.length; i++) {
      final seg = widget.segments[i];
      final style = baseStyle.merge(seg.style);
      final label = Text(
        seg.text,
        maxLines: 1,
        softWrap: false,
        overflow: allowEllipsis ? TextOverflow.ellipsis : TextOverflow.visible,
        style: style,
      );
      Widget item = seg.onTap == null
          ? label
          : MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: seg.onTap,
                child: label,
              ),
            );
      if (allowEllipsis) {
        item = Flexible(child: item);
      }
      children.add(item);
    }
    if (widget.trailing != null) {
      children.add(SizedBox(width: widget.trailingSpacing));
      children.add(widget.trailing!);
    }
    final mainAlign = switch (widget.textAlign) {
      TextAlign.center => MainAxisAlignment.center,
      TextAlign.right || TextAlign.end => MainAxisAlignment.end,
      _ => MainAxisAlignment.start,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: mainAlign,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: children,
    );
  }

  Widget _buildEllipsizedRichText(TextStyle baseStyle) {
    _disposeTapRecognizers();
    final spans = <InlineSpan>[];
    for (final seg in widget.segments) {
      final style = baseStyle.merge(seg.style);
      TapGestureRecognizer? recognizer;
      if (seg.onTap != null) {
        recognizer = TapGestureRecognizer()..onTap = seg.onTap;
        _tapRecognizers.add(recognizer);
      }
      spans.add(
        TextSpan(
          text: seg.text,
          style: style,
          recognizer: recognizer,
          mouseCursor: seg.onTap != null ? SystemMouseCursors.click : null,
        ),
      );
    }
    final rich = Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: widget.textAlign,
    );
    if (widget.trailing == null) return rich;
    final mainAlign = switch (widget.textAlign) {
      TextAlign.center => MainAxisAlignment.center,
      TextAlign.right || TextAlign.end => MainAxisAlignment.end,
      _ => MainAxisAlignment.start,
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: mainAlign,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(child: rich),
        SizedBox(width: widget.trailingSpacing),
        widget.trailing!,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = DefaultTextStyle.of(context).style;
    final dir = Directionality.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final painter = TextPainter(
      text: TextSpan(
        children: [
          for (final seg in widget.segments)
            TextSpan(text: seg.text, style: baseStyle.merge(seg.style)),
        ],
      ),
      maxLines: 1,
      textDirection: dir,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final trailingExtra = widget.trailing != null
        ? widget.trailingSpacing + widget.trailingWidth
        : 0.0;
    final contentWidth = painter.width + trailingExtra;
    final contentHeight = math.max(
      painter.height,
      widget.trailing != null ? widget.trailingWidth : 0.0,
    );
    painter.dispose();

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final overflows = maxW.isFinite && contentWidth > maxW + 1;
        if (reduceMotion || !overflows) {
          _syncMetrics(contentWidth, double.infinity);
          if (reduceMotion && overflows) {
            return _buildEllipsizedRichText(baseStyle);
          }
          final row = _buildRow(baseStyle, allowEllipsis: false);
          if (maxW.isFinite && widget.textAlign != TextAlign.left) {
            return SizedBox(
              width: maxW,
              child: Align(
                alignment: switch (widget.textAlign) {
                  TextAlign.center => Alignment.center,
                  TextAlign.right || TextAlign.end => Alignment.centerRight,
                  _ => Alignment.centerLeft,
                },
                child: row,
              ),
            );
          }
          return row;
        }

        _syncMetrics(contentWidth, maxW);
        return ClipRect(
          child: RepaintBoundary(
            child: SizedBox(
              width: maxW,
              height: contentHeight,
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, child) {
                  final scrolling = _ctrl.value > 0.001 && _ctrl.value < 0.999;
                  final dx = -_ctrl.value * _scrollDistance;
                  return ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        scrolling ? Colors.transparent : Colors.white,
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.05, 0.92, 1.0],
                    ).createShader(bounds),
                    child: Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    ),
                  );
                },
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  minWidth: 0,
                  maxWidth: double.infinity,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildRow(baseStyle),
                      SizedBox(width: widget.gap),
                      ExcludeSemantics(child: _buildRow(baseStyle)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> navigateToArtistOrPick(
  BuildContext context,
  List<ArtistRef> artists, {
  VoidCallback? onBeforeNavigate,
}) async {
  final valid = artists.where((a) => a.id.isNotEmpty).toList();
  if (valid.isEmpty) return;
  if (valid.length == 1) {
    final router = GoRouter.of(context);
    onBeforeNavigate?.call();
    unawaited(router.push('/artist/${Uri.encodeComponent(valid.first.id)}'));
    return;
  }
  final chosen = await showDialog<ArtistRef>(
    context: context,
    useRootNavigator: true,
    builder: (dlgCtx) {
      final c = dlgCtx.colors;
      final l10n = dlgCtx.l10n;
      return AlertDialog(
        backgroundColor: c.elevated,
        title: Text(l10n.miscSelectArtist),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final a in valid)
                ListTile(
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: c.accentDim,
                    child: Icon(
                      LucideIcons.user,
                      size: 16,
                      color: c.accent,
                    ),
                  ),
                  title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Icon(LucideIcons.chevronRight, size: 16, color: c.dim),
                  onTap: () => Navigator.of(dlgCtx).pop(a),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text(l10n.commonCancel),
          ),
        ],
      );
    },
  );
  if (chosen != null && chosen.id.isNotEmpty && context.mounted) {
    final router = GoRouter.of(context);
    onBeforeNavigate?.call();
    unawaited(router.push('/artist/${Uri.encodeComponent(chosen.id)}'));
  }
}

class KikiteLogo extends StatelessWidget {
  const KikiteLogo({
    super.key,
    this.size = 32,
    this.bodyColor,
    this.accentColor,
    this.dotOpacity = 1.0,
    this.wave1Opacity = 1.0,
    this.wave2Opacity = 1.0,
    this.dotScale = 1.0,
    this.wave1Scale = 1.0,
    this.wave2Scale = 1.0,
  });

  final double size;
  final Color? bodyColor;
  final Color? accentColor;
  final double dotOpacity;
  final double wave1Opacity;
  final double wave2Opacity;
  final double dotScale;
  final double wave1Scale;
  final double wave2Scale;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _KikiteLogoPainter(
          bodyColor: bodyColor ?? c.text,
          accentColor: accentColor ?? c.accent,
          dotOpacity: dotOpacity.clamp(0.0, 1.0),
          wave1Opacity: wave1Opacity.clamp(0.0, 1.0),
          wave2Opacity: wave2Opacity.clamp(0.0, 1.0),
          dotScale: dotScale,
          wave1Scale: wave1Scale,
          wave2Scale: wave2Scale,
        ),
      ),
    );
  }
}

class _KikiteLogoPainter extends CustomPainter {
  const _KikiteLogoPainter({
    required this.bodyColor,
    required this.accentColor,
    required this.dotOpacity,
    required this.wave1Opacity,
    required this.wave2Opacity,
    required this.dotScale,
    required this.wave1Scale,
    required this.wave2Scale,
  });

  final Color bodyColor;
  final Color accentColor;
  final double dotOpacity;
  final double wave1Opacity;
  final double wave2Opacity;
  final double dotScale;
  final double wave1Scale;
  final double wave2Scale;

  static const Offset _focalCenter = Offset(19.0, 32.0);

  void _paintScaled(
    Canvas canvas,
    double scaleFactor,
    VoidCallback draw,
  ) {
    if (scaleFactor == 1.0) {
      draw();
      return;
    }
    canvas.save();
    canvas.translate(_focalCenter.dx, _focalCenter.dy);
    canvas.scale(scaleFactor, scaleFactor);
    canvas.translate(-_focalCenter.dx, -_focalCenter.dy);
    draw();
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    canvas.save();
    canvas.scale(s, s);

    final bodyPaint = Paint()
      ..color = bodyColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final bodyPath = Path()
      ..arcTo(
        Rect.fromCircle(center: _focalCenter, radius: 10.5),
        0.92,
        2 * math.pi - 0.92 - math.pi / 2,
        false,
      )
      ..cubicTo(26.2, 21.5, 36.2, 49.5, 48.0, 49.5)
      ..moveTo(37.6, 21.8)
      ..cubicTo(40.4, 17.6, 43.8, 14.5, 48.0, 14.5);
    canvas.drawPath(bodyPath, bodyPaint);

    if (dotOpacity > 0.005) {
      final dotPaint = Paint()
        ..color = accentColor.withValues(alpha: accentColor.a * dotOpacity)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      _paintScaled(canvas, dotScale, () {
        canvas.drawCircle(_focalCenter, 3.2, dotPaint);
      });
    }

    if (wave1Opacity > 0.005) {
      final w1Paint = Paint()
        ..color = accentColor.withValues(alpha: accentColor.a * wave1Opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.6
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      _paintScaled(canvas, wave1Scale, () {
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(23.5, 32.0), radius: 22.5),
          -0.28,
          0.56,
          false,
          w1Paint,
        );
      });
    }

    if (wave2Opacity > 0.005) {
      final w2Paint = Paint()
        ..color = accentColor.withValues(alpha: accentColor.a * wave2Opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.6
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      _paintScaled(canvas, wave2Scale, () {
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(23.5, 32.0), radius: 33.0),
          -0.34,
          0.68,
          false,
          w2Paint,
        );
      });
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _KikiteLogoPainter old) =>
      old.bodyColor != bodyColor ||
      old.accentColor != accentColor ||
      old.dotOpacity != dotOpacity ||
      old.wave1Opacity != wave1Opacity ||
      old.wave2Opacity != wave2Opacity ||
      old.dotScale != dotScale ||
      old.wave1Scale != wave1Scale ||
      old.wave2Scale != wave2Scale;
}

/// True on native Android/iOS mobile builds (hidden on web and desktop).
bool get isMobilePlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Pure-vector Onzoku infinity-tape mark matching `onzoku-icon.svg`.
class OnzokuBrandMark extends StatelessWidget {
  const OnzokuBrandMark({
    super.key,
    this.size = 18,
    this.color,
    this.dotColor,
  });

  final double size;
  final Color? color;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final primary = color ?? IconTheme.of(context).color ?? Colors.white;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _OnzokuBrandPainter(
          primary: primary,
          dotColor: dotColor ?? primary,
        ),
      ),
    );
  }
}

class _OnzokuBrandPainter extends CustomPainter {
  const _OnzokuBrandPainter({required this.primary, required this.dotColor});

  final Color primary;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    canvas.save();
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(25.36, 40.35)
      ..arcToPoint(
        const Offset(19.00, 21.50),
        radius: const Radius.circular(10.5),
        largeArc: true,
        clockwise: true,
      )
      ..cubicTo(26.50, 21.50, 37.50, 42.50, 45.00, 42.50)
      ..arcToPoint(
        const Offset(38.64, 23.65),
        radius: const Radius.circular(10.5),
        largeArc: true,
        clockwise: false,
      );
    canvas.drawPath(path, stroke);

    final dot = Paint()..color = dotColor;
    canvas.drawCircle(const Offset(19, 32), 3.2, dot);
    canvas.drawCircle(const Offset(45, 32), 3.2, dot);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OnzokuBrandPainter old) =>
      old.primary != primary || old.dotColor != dotColor;
}

/// Server identity icon: Onzoku mark for Onzoku backends, generic server icon otherwise.
class ServerBrandIcon extends StatelessWidget {
  const ServerBrandIcon({
    super.key,
    required this.isOnzoku,
    this.size = 18,
    this.color,
  });

  final bool isOnzoku;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? IconTheme.of(context).color;
    if (isOnzoku) {
      return OnzokuBrandMark(size: size, color: effectiveColor);
    }
    return Icon(LucideIcons.server, size: size, color: effectiveColor);
  }
}
