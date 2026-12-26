import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/widgets.dart';
import '../../../shared/widgets/star_rating.dart';
import '../../player/player_widgets.dart';
import '../workspace_layout.dart';
import 'workspace_tile_colors.dart';

/// Atomic Track Info module with rich typography alignment, scaling,
/// combined Artist · Album mode, accent artist tinting, inline audio specs,
/// optional header eyebrow subtitle, and trailing Favorite + More actions.
class WorkspaceTrackInfoModule extends ConsumerWidget {
  const WorkspaceTrackInfoModule({
    super.key,
    required this.tile,
    required this.tileColors,
  });

  final WorkspaceTile tile;
  final WorkspaceTileColors tileColors;

  String _resolveHeaderSubtitle(
    AppLocalizations l10n,
    String raw,
    String album,
    String artist,
  ) {
    switch (raw) {
      case '':
        return '';
      case 'now_playing':
      case 'NOW PLAYING':
        return l10n.wsHeaderNowPlaying;
      case 'PLAYING FROM ALBUM':
        return l10n.wsHeaderPlayingFromAlbum;
      case 'album':
        return album.toUpperCase();
      case 'artist':
        return artist.toUpperCase();
      default:
        return raw;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final pb = ref.watch(playbackProvider);
    final track = pb.currentTrack;
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        track != null &&
        activeSrv != null &&
        !usesPublicShareFor(activeSrv, publicShare, track.id);

    final align = tile.infoAlign;
    final crossAlign = switch (align) {
      'center' => CrossAxisAlignment.center,
      'right' => CrossAxisAlignment.end,
      _ => CrossAxisAlignment.start,
    };
    final textAlign = switch (align) {
      'center' => TextAlign.center,
      'right' => TextAlign.right,
      _ => TextAlign.left,
    };
    final mainRowAlign = switch (align) {
      'center' => MainAxisAlignment.center,
      'right' => MainAxisAlignment.end,
      _ => MainAxisAlignment.start,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final uiScale = AppScale.of(context);
        final scale = (tile.infoScale * uiScale).clamp(0.7, 1.85);

        if (track == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                l10n.playerNothingPlaying,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: textAlign,
                style: TextStyle(
                  fontSize: (13.0 * scale).clamp(11.0, 20.0),
                  color: tileColors.dim,
                ),
              ),
            ),
          );
        }

        final headerLabel = _resolveHeaderSubtitle(
          l10n,
          tile.headerSubtitle,
          track.album,
          track.formattedArtist,
        );
        final hasHeader = headerLabel.isNotEmpty && h >= 58;
        final hasArtist = tile.showArtist && track.formattedArtist.isNotEmpty;
        final hasAlbum = tile.showAlbum && track.album.isNotEmpty;
        final combine = tile.combineArtistAlbum && hasArtist && hasAlbum;
        final showSeparateAlbum = !combine && hasAlbum && h >= 68;
        final showSpecs = tile.showInlineSpecs && h >= 64;
        final showActions = tile.showTrailingActions && w >= 120;

        // Compute adaptive font sizes that fit comfortably within height `h`.
        final heightFactor = h < 48
            ? 0.78
            : h < 72
            ? 0.90
            : 1.0;
        final titleSize = (18.0 * scale * heightFactor).clamp(12.0, 32.0);
        final artistSize = (13.5 * scale * heightFactor).clamp(10.5, 22.0);
        final albumSize = (12.0 * scale * heightFactor).clamp(10.0, 19.0);
        final headerSize = (10.0 * scale * heightFactor).clamp(9.0, 14.0);
        final specsSize = (11.0 * scale * heightFactor).clamp(9.5, 15.0);

        final isStarred = track.starred.isNotEmpty;

        Widget buildTitleColumn() {
          final lines = <Widget>[];

          if (hasHeader) {
            lines.add(
              Text(
                headerLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: textAlign,
                style: TextStyle(
                  fontSize: headerSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: tileColors.faint,
                ),
              ),
            );
            lines.add(const SizedBox(height: 2));
          }

          final compactExplicit = titleSize < 15;
          lines.add(
            MarqueeText(
              track.title,
              textAlign: textAlign,
              style: TextStyle(
                fontSize: titleSize,
                fontWeight: FontWeight.w700,
                height: 1.15,
                color: tileColors.fg,
              ),
              trailing: track.isExplicit
                  ? ExplicitBadge(
                      compact: compactExplicit,
                      color: tileColors.fg,
                    )
                  : null,
              trailingWidth: track.isExplicit
                  ? ExplicitBadge.boxSizeFor(compact: compactExplicit)
                  : 0.0,
              trailingSpacing: 6.0,
            ),
          );

          if (combine) {
            lines.add(const SizedBox(height: 2));
            lines.add(
              _WorkspaceArtistAlbumText(
                track: track,
                showAlbum: true,
                canNavigate: hasAccount,
                accentArtist: tile.accentArtist,
                artistAccentColor: tileColors.accent,
                artistDimColor: tileColors.dim,
                joinerColor: tileColors.faint,
                albumColor: tileColors.faint,
                fontSize: artistSize,
                textAlign: textAlign,
                onNavigateAway: () => ref
                    .read(playerSurfaceProvider.notifier)
                    .collapseToMini(),
              ),
            );
          } else {
            if (hasArtist && h >= 38) {
              lines.add(const SizedBox(height: 2));
              lines.add(
                _WorkspaceArtistAlbumText(
                  track: track,
                  showAlbum: false,
                  canNavigate: hasAccount,
                  accentArtist: tile.accentArtist,
                  artistAccentColor: tileColors.accent,
                  artistDimColor: tileColors.dim,
                  joinerColor: tileColors.faint,
                  albumColor: tileColors.faint,
                  fontSize: artistSize,
                  textAlign: textAlign,
                  onNavigateAway: () => ref
                      .read(playerSurfaceProvider.notifier)
                      .collapseToMini(),
                ),
              );
            }
            if (showSeparateAlbum) {
              lines.add(const SizedBox(height: 1));
              lines.add(
                InteractiveMarquee(
                  textAlign: textAlign,
                  segments: [
                    MarqueeSegment(
                      text: track.album,
                      style: TextStyle(
                        fontSize: albumSize,
                        height: 1.2,
                        color: tileColors.faint,
                      ),
                      onTap: (hasAccount && track.albumId.isNotEmpty)
                          ? () {
                              ref
                                  .read(playerSurfaceProvider.notifier)
                                  .collapseToMini();
                              unawaited(
                                context.push(
                                  '/album/${Uri.encodeComponent(track.albumId)}',
                                ),
                              );
                            }
                          : null,
                    ),
                  ],
                ),
              );
            }
          }

          if (showSpecs) {
            final specsText = formatInlineAudioSpecs(track, pb);
            lines.add(const SizedBox(height: 3));
            lines.add(
              InkWell(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                onTap: () => unawaited(showQualityPicker(context, ref)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1),
                  child: Row(
                    mainAxisAlignment: mainRowAlign,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.audioWaveform,
                        size: (specsSize + 1.0).clamp(10.0, 15.0),
                        color: tileColors.faint,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          specsText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: textAlign,
                          style: TextStyle(
                            fontSize: specsSize,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.15,
                            color: tileColors.faint,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: crossAlign,
            children: lines,
          );
        }

        final btnSize = (32.0 * math.min(scale, 1.2)).clamp(24.0, 40.0);
        final iconSize = (18.0 * math.min(scale, 1.2)).clamp(15.0, 24.0);

        final content = showActions
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: buildTitleColumn()),
                  const SizedBox(width: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: btnSize,
                        height: btnSize,
                        child: IconButton(
                          tooltip: isStarred
                              ? l10n.wsRemoveFavorite
                              : l10n.wsFavoriteTrack,
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => unawaited(
                            toggleWorkspaceTrackFavorite(context, ref, track),
                          ),
                          icon: Icon(
                            isStarred
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: iconSize,
                            color: isStarred
                                ? tileColors.accent
                                : tileColors.iconColor.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                      if (w >= 170)
                        SizedBox(
                          width: btnSize,
                          height: btnSize,
                          child: Tooltip(
                            message: l10n.wsMoreTrackOptions,
                            child: GestureDetector(
                              onTapUp: (details) => unawaited(
                                showTrackContextMenuAt(
                                  context: context,
                                  ref: ref,
                                  track: track,
                                  globalPos: details.globalPosition,
                                  includePlay: false,
                                  includeAlbumAction: true,
                                  onNavigateAway: () => ref
                                      .read(playerSurfaceProvider.notifier)
                                      .collapseToMini(),
                                ),
                              ),
                              child: Center(
                                child: Icon(
                                  LucideIcons.ellipsisVertical,
                                  size: iconSize,
                                  color: tileColors.iconColor.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              )
            : buildTitleColumn();

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: w < 140 ? 6 : 12,
            vertical: h < 42 ? 2 : 4,
          ),
          child: Align(
            alignment: switch (align) {
              'center' => Alignment.center,
              'right' => Alignment.centerRight,
              _ => Alignment.centerLeft,
            },
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: switch (align) {
                'center' => Alignment.center,
                'right' => Alignment.centerRight,
                _ => Alignment.centerLeft,
              },
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(24.0, w - (w < 140 ? 12 : 24)),
                ),
                child: content,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Renders individually tappable multi-artist links (with non-accented joiners)
/// and an optional independently tappable album link inside a smooth marquee
/// for [WorkspaceTrackInfoModule].
class _WorkspaceArtistAlbumText extends StatelessWidget {
  const _WorkspaceArtistAlbumText({
    required this.track,
    required this.showAlbum,
    required this.canNavigate,
    required this.accentArtist,
    required this.artistAccentColor,
    required this.artistDimColor,
    required this.joinerColor,
    required this.albumColor,
    required this.fontSize,
    required this.textAlign,
    required this.onNavigateAway,
  });

  final Track track;
  final bool showAlbum;
  final bool canNavigate;
  final bool accentArtist;
  final Color artistAccentColor;
  final Color artistDimColor;
  final Color joinerColor;
  final Color albumColor;
  final double fontSize;
  final TextAlign textAlign;
  final VoidCallback onNavigateAway;

  @override
  Widget build(BuildContext context) {
    final artists = track.navigableArtists;
    final joinerStyle = TextStyle(
      fontSize: fontSize,
      height: 1.2,
      color: joinerColor,
      fontWeight: FontWeight.w500,
    );
    final segments = <MarqueeSegment>[];

    if (artists.isNotEmpty) {
      for (var i = 0; i < artists.length; i++) {
        final a = artists[i];
        final canTap = canNavigate && a.id.isNotEmpty;
        segments.add(
          MarqueeSegment(
            text: a.name.isNotEmpty ? a.name : track.formattedArtist,
            style: TextStyle(
              fontSize: fontSize,
              height: 1.2,
              color: (accentArtist && canTap)
                  ? artistAccentColor
                  : artistDimColor,
              fontWeight: (accentArtist && canTap)
                  ? FontWeight.w600
                  : FontWeight.w500,
            ),
            onTap: canTap
                ? () {
                    onNavigateAway();
                    unawaited(
                      context.push('/artist/${Uri.encodeComponent(a.id)}'),
                    );
                  }
                : null,
          ),
        );
        if (i < artists.length - 1) {
          final isSecondToLast = i == artists.length - 2;
          segments.add(
            MarqueeSegment(
              text: isSecondToLast ? ' & ' : ', ',
              style: joinerStyle,
            ),
          );
        }
      }
    } else if (track.formattedArtist.isNotEmpty) {
      segments.add(
        MarqueeSegment(
          text: track.formattedArtist,
          style: TextStyle(
            fontSize: fontSize,
            height: 1.2,
            color: artistDimColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    if (showAlbum && track.album.isNotEmpty) {
      if (segments.isNotEmpty) {
        segments.add(MarqueeSegment(text: ' · ', style: joinerStyle));
      }
      segments.add(
        MarqueeSegment(
          text: track.album,
          style: TextStyle(
            fontSize: fontSize,
            height: 1.2,
            color: albumColor,
            fontWeight: FontWeight.w500,
          ),
          onTap: (canNavigate && track.albumId.isNotEmpty)
              ? () {
                  onNavigateAway();
                  unawaited(
                    context.push('/album/${Uri.encodeComponent(track.albumId)}'),
                  );
                }
              : null,
        ),
      );
    }

    if (segments.isEmpty) return const SizedBox.shrink();
    return InteractiveMarquee(
      segments: segments,
      textAlign: textAlign,
    );
  }
}
