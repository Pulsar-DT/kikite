import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/mix/mix_engine.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../player/player_widgets.dart';
import '../playlists/playlist_dialogs.dart';
import '../shares/shares_sheet.dart';

String formatTotalDuration(int seconds) {
  if (seconds <= 0) return '';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = (seconds % 60).toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$s';
  return '$m:$s';
}

void syncDetailAmbience(
  WidgetRef ref,
  ServerConfig? srv,
  String coverIdOrUrl,
  bool mounted, {
  String? cacheScope,
}) {
  if (coverIdOrUrl.isEmpty) return;
  final uri = buildCoverArtUri(srv, coverIdOrUrl, size: 128);
  if (uri == null) return;
  final key = '${cacheScope ?? srv?.id ?? 'public'}:$coverIdOrUrl';
  unawaited(
    ref
        .read(ambienceExtractorProvider)
        .extract(key, NetworkImage(uri.toString()), imageUrl: uri.toString())
        .then((palette) {
          if (mounted && palette != null) {
            ref.read(ambiencePaletteProvider.notifier).setPalette(palette);
          }
        }),
  );
}

class _DesktopBackStrip extends StatelessWidget {
  const _DesktopBackStrip();

  @override
  Widget build(BuildContext context) {
    if (!GoRouter.of(context).canPop()) return const SizedBox.shrink();
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
      child: Align(
        alignment: Alignment.centerLeft,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          onTap: () => context.pop(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.chevronLeft, size: 16, color: c.dim),
                const SizedBox(width: 4),
                Text('Back', style: TextStyle(color: c.dim, fontSize: 12.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TrackTableHeader extends StatelessWidget {
  const TrackTableHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final headerColor = c.text.withValues(alpha: 0.68);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            0,
            AppTokens.spaceMd,
            6,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                child: Text(
                  '#',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  'TITLE',
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              Icon(LucideIcons.clock, size: 14, color: headerColor),
              const SizedBox(width: 48),
            ],
          ),
        ),
        Divider(height: 1, color: c.text.withValues(alpha: 0.16)),
        const SizedBox(height: 4),
      ],
    );
  }
}

class ActionPills extends StatelessWidget {
  const ActionPills({
    super.key,
    this.centered = false,
    this.onPlay,
    this.onShuffle,
    this.onDownload,
    this.isDownloaded = false,
    this.onRadio,
    this.onShare,
    this.onSavePlaylist,
    this.onEdit,
    this.onDelete,
  });

  final bool centered;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;
  final VoidCallback? onDownload;
  final bool isDownloaded;
  final VoidCallback? onRadio;
  final VoidCallback? onShare;
  final VoidCallback? onSavePlaylist;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  ButtonStyle _secondaryStyle(
    BuildContext context, {
    EdgeInsetsGeometry padding = EdgeInsets.zero,
    Size minimumSize = const Size(48, 42),
  }) {
    final c = context.colors;
    return OutlinedButton.styleFrom(
      backgroundColor: c.elevated.withValues(alpha: 0.72),
      foregroundColor: c.text,
      side: BorderSide(color: c.text.withValues(alpha: 0.16)),
      padding: padding,
      minimumSize: minimumSize,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  VoidCallback? _haptic(VoidCallback? fn, {bool medium = false}) {
    if (fn == null) return null;
    return () {
      if (medium) {
        AppHaptics.medium();
      } else {
        AppHaptics.light();
      }
      fn();
    };
  }

  @override
  Widget build(BuildContext context) {
    final secondaryIconStyle = _secondaryStyle(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: centered ? WrapAlignment.center : WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          height: 42,
          child: FilledButton.icon(
            onPressed: _haptic(onPlay),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              minimumSize: const Size(0, 42),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.play_arrow_rounded, size: 20),
            label: const Text('Play', style: TextStyle(fontSize: 14)),
          ),
        ),
        SizedBox(
          width: 48,
          height: 42,
          child: OutlinedButton(
            onPressed: _haptic(onShuffle),
            style: secondaryIconStyle,
            child: const Icon(LucideIcons.shuffle, size: 17),
          ),
        ),
        if (onDownload != null)
          SizedBox(
            width: 48,
            height: 42,
            child: Tooltip(
              message: isDownloaded ? 'Remove download' : 'Download for offline',
              child: OutlinedButton(
                onPressed: _haptic(onDownload, medium: isDownloaded),
                style: secondaryIconStyle,
                child: Icon(
                  isDownloaded ? LucideIcons.circleCheck : LucideIcons.download,
                  size: 17,
                  color: isDownloaded ? context.colors.accent : null,
                ),
              ),
            ),
          ),
        if (onRadio != null)
          SizedBox(
            width: 48,
            height: 42,
            child: OutlinedButton(
              onPressed: _haptic(onRadio),
              style: secondaryIconStyle,
              child: const Icon(LucideIcons.radio, size: 17),
            ),
          ),
        if (onShare != null)
          SizedBox(
            width: 48,
            height: 42,
            child: OutlinedButton(
              onPressed: _haptic(onShare),
              style: secondaryIconStyle,
              child: const Icon(LucideIcons.share2, size: 17),
            ),
          ),
        if (onSavePlaylist != null)
          SizedBox(
            height: 42,
            child: OutlinedButton.icon(
              onPressed: _haptic(onSavePlaylist),
              style: _secondaryStyle(
                context,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(0, 42),
              ),
              icon: const Icon(LucideIcons.listPlus, size: 16),
              label: const Text('Save playlist'),
            ),
          ),
        if (onEdit != null)
          SizedBox(
            width: 48,
            height: 42,
            child: OutlinedButton(
              onPressed: _haptic(onEdit),
              style: secondaryIconStyle,
              child: const Icon(LucideIcons.pencil, size: 17),
            ),
          ),
        if (onDelete != null)
          SizedBox(
            width: 48,
            height: 42,
            child: OutlinedButton(
              onPressed: _haptic(onDelete, medium: true),
              style: secondaryIconStyle,
              child: Icon(
                LucideIcons.trash2,
                size: 17,
                color: context.colors.err,
              ),
            ),
          ),
      ],
    );
  }
}

/// Album detail matching: Desktop/wide (>=600): two columns (120px cover + metadata + actions left; track table right).
class AlbumDetailScreen extends ConsumerStatefulWidget {
  const AlbumDetailScreen({super.key, required this.albumId});

  final String albumId;

  @override
  ConsumerState<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends ConsumerState<AlbumDetailScreen> {
  String _lastCoverKey = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final bundleAsync = ref.watch(albumDetailProvider(widget.albumId));
    final width = MediaQuery.sizeOf(context).width;
    final layout = AppLayoutClass.fromWidth(width);
    final isWide = width >= AppLayoutClass.compactMax;

    return bundleAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => NetworkErrorView(
        message: e.toString(),
        onRetry: () => ref.invalidate(albumDetailProvider(widget.albumId)),
        onBrowseDownloads: () => context.go('/downloads'),
      ),
      data: (bundle) {
        final alb = bundle.album;
        final coverId = alb.coverArt.isNotEmpty ? alb.coverArt : alb.id;
        if (_lastCoverKey != coverId) {
          _lastCoverKey = coverId;
          syncDetailAmbience(ref, srv, coverId, mounted);
        }

        final count = alb.songs.isNotEmpty ? alb.songs.length : alb.songCount;
        final totalSecs = alb.duration > 0
            ? alb.duration
            : alb.songs.fold<int>(0, (acc, t) => acc + t.duration);
        final durLabel = formatTotalDuration(totalSecs);
        final metaParts = <String>[
          if (alb.displayReleaseDate.isNotEmpty) alb.displayReleaseDate,
          if (alb.genre.isNotEmpty) alb.genre,
          '$count tracks',
          if (durLabel.isNotEmpty) durLabel,
          if (alb.version.isNotEmpty) alb.version,
        ];

        final tracksList = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TrackTableHeader(),
            for (var i = 0; i < alb.songs.length; i++)
              buildPlayableTrackRow(
                context: context,
                ref: ref,
                track: alb.songs[i],
                trackList: alb.songs,
                listIndex: i,
                displayIndex:
                    alb.songs[i].track > 0 ? alb.songs[i].track : i + 1,
              ),
          ],
        );
        final ctrl = ref.read(playbackControllerProvider);
        final onPlayAlbum = alb.songs.isNotEmpty
            ? () => ctrl.playTracks(alb.songs, startIndex: 0)
            : null;
        final onShuffleAlbum = alb.songs.isNotEmpty
            ? () => ctrl.playTracks(
                  alb.songs,
                  shuffle: true,
                  pickRandomStart: true,
                )
            : null;
        final dlState = ref.watch(downloadsProvider);
        final isAlbumSaved =
            dlState.albums.any((a) => a.id == alb.id) ||
            (alb.songs.isNotEmpty &&
                alb.songs.every((t) => dlState.isTrackDownloaded(t.id)));
        final onDownloadAlbum = (DownloadStorage.isSupported && alb.songs.isNotEmpty)
            ? () {
                final dm = ref.read(downloadManagerProvider);
                if (isAlbumSaved) {
                  unawaited(dm.removeContainerDownload('album', alb.id));
                } else {
                  unawaited(dm.enqueueAlbum(alb, alb.songs));
                }
              }
            : null;
        final onRadioAlbum = alb.songs.isNotEmpty
            ? () => ctrl.startRadio(alb.songs.first, fallbackPool: alb.songs)
            : null;
        final onShareAlbum = alb.songs.isNotEmpty
            ? () => showCreateShareDialog(
                  context,
                  ref,
                  itemIds: [for (final t in alb.songs) t.id],
                  itemLabel: alb.name,
                  kind: ShareKind.album,
                )
            : null;

        if (isWide) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppTokens.spaceXl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (layout.isDesktopShell) const _DesktopBackStrip(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: (width * 0.23).clamp(236.0, 296.0),
                      child: Column(
                        children: [
                          CoverArtView(
                            coverIdOrUrl: coverId,
                            size: (width * 0.16).clamp(172.0, 224.0),
                            radius: AppTokens.radiusLg,
                          ),
                          const SizedBox(height: AppTokens.spaceMd),
                          Text(
                            alb.name,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 5),
                          InkWell(
                            onTap: alb.navigableArtists.any((a) => a.id.isNotEmpty)
                                ? () => navigateToArtistOrPick(
                                      context,
                                      alb.navigableArtists,
                                    )
                                : null,
                            child: Text(
                              alb.formattedArtist,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.accent,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (metaParts.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              metaParts.join(' · '),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: c.dim, fontSize: 12.5),
                            ),
                          ],
                          if (alb.recordLabels.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              alb.recordLabels.join(', '),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: c.faint, fontSize: 12),
                            ),
                          ],
                          const SizedBox(height: AppTokens.spaceMd),
                          ActionPills(
                            centered: true,
                            onPlay: onPlayAlbum,
                            onShuffle: onShuffleAlbum,
                            onDownload: onDownloadAlbum,
                            isDownloaded: isAlbumSaved,
                            onRadio: onRadioAlbum,
                            onShare: onShareAlbum,
                          ),
                          if (alb.moods.isNotEmpty) ...[
                            const SizedBox(height: AppTokens.spaceMd),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final mood in alb.moods)
                                  Chip(
                                    label: Text(
                                      mood,
                                      style: const TextStyle(fontSize: 10.5),
                                    ),
                                    backgroundColor: c.elevated,
                                    side: BorderSide(color: c.line),
                                    visualDensity: VisualDensity.compact,
                                  ),
                              ],
                            ),
                          ],
                          if (bundle.info.notes.isNotEmpty) ...[
                            const SizedBox(height: AppTokens.spaceMd),
                            Text(
                              bundle.info.notes,
                              maxLines: 5,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.dim,
                                fontSize: 11.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTokens.spaceXl),
                    Expanded(child: tracksList),
                  ],
                ),
              ],
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CoverArtView(
                  coverIdOrUrl: coverId,
                  size: 116,
                  radius: AppTokens.radiusLg,
                ),
                const SizedBox(width: AppTokens.spaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alb.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: alb.navigableArtists.any((a) => a.id.isNotEmpty)
                            ? () => navigateToArtistOrPick(
                                  context,
                                  alb.navigableArtists,
                                )
                            : null,
                        child: Text(
                          alb.formattedArtist,
                          style: TextStyle(
                            color: c.accent,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (metaParts.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          metaParts.join(' · '),
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                      ],
                      const SizedBox(height: 8),
                      ActionPills(
                        onPlay: onPlayAlbum,
                        onShuffle: onShuffleAlbum,
                        onDownload: onDownloadAlbum,
                        isDownloaded: isAlbumSaved,
                        onRadio: onRadioAlbum,
                        onShare: onShareAlbum,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (bundle.info.notes.isNotEmpty) ...[
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                bundle.info.notes,
                style: TextStyle(color: c.dim, fontSize: 12, height: 1.45),
              ),
            ],
            const SizedBox(height: AppTokens.spaceLg),
            tracksList,
          ],
        );
      },
    );
  }
}

class ArtistDetailScreen extends ConsumerStatefulWidget {
  const ArtistDetailScreen({super.key, required this.artistId});

  final String artistId;

  @override
  ConsumerState<ArtistDetailScreen> createState() =>
      _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends ConsumerState<ArtistDetailScreen> {
  String _lastCoverKey = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final bundleAsync = ref.watch(artistDetailProvider(widget.artistId));
    final width = MediaQuery.sizeOf(context).width;
    final layout = AppLayoutClass.fromWidth(width);
    final isWide = width >= AppLayoutClass.compactMax;

    return bundleAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => NetworkErrorView(
        message: e.toString(),
        onRetry: () => ref.invalidate(artistDetailProvider(widget.artistId)),
        onBrowseDownloads: () => context.go('/downloads'),
      ),
      data: (bundle) {
        final art = bundle.artist;
        final albums = bundle.albumsNewestFirst;
        final singles = bundle.singlesAndEpsNewestFirst;
        final img = bundle.info.preferredImageUrl.isNotEmpty
            ? bundle.info.preferredImageUrl
            : art.preferredCoverId;
        if (_lastCoverKey != img) {
          _lastCoverKey = img;
          syncDetailAmbience(ref, srv, img, mounted);
        }

        final releaseCount = art.albums.isNotEmpty
            ? art.albums.length
            : art.albumCount;

        return ListView(
          padding: EdgeInsets.all(
            isWide ? AppTokens.spaceXl : AppTokens.spaceLg,
          ),
          children: [
            if (layout.isDesktopShell) const _DesktopBackStrip(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CoverArtView(
                  coverIdOrUrl: img,
                  size: isWide ? 160 : 104,
                  radius: AppTokens.radiusLg,
                  fallbackIcon: LucideIcons.user,
                ),
                SizedBox(
                  width: isWide ? AppTokens.spaceXl : AppTokens.spaceMd,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        art.name,
                        style: isWide
                            ? Theme.of(context).textTheme.headlineMedium
                            : Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          '$releaseCount releases',
                          if (art.disambiguation.isNotEmpty) art.disambiguation,
                        ].join(' · '),
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      if (isWide && bundle.info.biography.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Text(
                            bundle.info.biography,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.dim,
                              fontSize: 12,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: AppTokens.spaceMd),
                      ActionPills(
                        onPlay: bundle.topSongs.isNotEmpty
                            ? () => ref
                                .read(playbackControllerProvider)
                                .playTracks(bundle.topSongs, startIndex: 0)
                            : (art.albums.isNotEmpty
                                ? () async {
                                    final b = await ref.read(
                                      albumDetailProvider(
                                        art.albums.first.id,
                                      ).future,
                                    );
                                    if (b.album.songs.isNotEmpty) {
                                      await ref
                                          .read(playbackControllerProvider)
                                          .playTracks(b.album.songs);
                                    }
                                  }
                                : null),
                        onShuffle: bundle.topSongs.isNotEmpty
                            ? () => ref
                                .read(playbackControllerProvider)
                                .playTracks(
                                  bundle.topSongs,
                                  shuffle: true,
                                  pickRandomStart: true,
                                )
                            : null,
                        onRadio: bundle.topSongs.isNotEmpty
                            ? () => ref
                                .read(playbackControllerProvider)
                                .startRadio(
                                  bundle.topSongs.first,
                                  fallbackPool: bundle.topSongs,
                                )
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!isWide && bundle.info.biography.isNotEmpty) ...[
              const SizedBox(height: AppTokens.spaceMd),
              Text(
                bundle.info.biography,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.dim, fontSize: 12, height: 1.45),
              ),
            ],
            if (bundle.topSongs.isNotEmpty) ...[
              const SizedBox(height: AppTokens.spaceXl),
              const SectionHeader(title: 'Top songs'),
              for (var i = 0; i < bundle.topSongs.length; i++)
                buildPlayableTrackRow(
                  context: context,
                  ref: ref,
                  track: bundle.topSongs[i],
                  trackList: bundle.topSongs,
                  listIndex: i,
                  displayIndex: i + 1,
                  showCover: true,
                  includeAlbumAction: true,
                ),
            ],
            if (albums.isNotEmpty) ...[
              const SizedBox(height: AppTokens.spaceXl),
              SectionHeader(
                title: 'Albums',
                trailing: Text(
                  '${albums.length}',
                  style: TextStyle(color: c.faint, fontSize: 12),
                ),
              ),
              _HorizontalAlbums(albums: albums),
            ],
            if (singles.isNotEmpty) ...[
              const SizedBox(height: AppTokens.spaceXl),
              SectionHeader(
                title: 'Singles & EPs',
                trailing: Text(
                  '${singles.length}',
                  style: TextStyle(color: c.faint, fontSize: 12),
                ),
              ),
              _HorizontalAlbums(albums: singles),
            ],
            if (bundle.info.similarArtists.isNotEmpty) ...[
              const SizedBox(height: AppTokens.spaceXl),
              const SectionHeader(title: 'Similar artists'),
              SizedBox(
                height: 104,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: bundle.info.similarArtists.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppTokens.spaceMd),
                  itemBuilder: (context, idx) {
                    final sim = bundle.info.similarArtists[idx];
                    return SizedBox(
                      width: 74,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        onTap: sim.id.isNotEmpty
                            ? () => context.push('/artist/${sim.id}')
                            : null,
                        child: Column(
                          children: [
                            CoverArtView(
                              coverIdOrUrl: sim.preferredCoverId,
                              size: 62,
                              isCircular: true,
                              fallbackIcon: LucideIcons.user,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              sim.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _HorizontalAlbums extends ConsumerWidget {
  const _HorizontalAlbums({required this.albums});

  final List<Album> albums;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: CoverSizes.homeCard + 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: albums.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppTokens.spaceMd),
        itemBuilder: (context, idx) => AlbumCard(
          album: albums[idx],
          onTap: () => context.push('/album/${albums[idx].id}'),
          onContextMenu: (pos) =>
              showAlbumContextMenu(context, ref, albums[idx], pos),
        ),
      ),
    );
  }
}

/// Playlist detail matching inside AppShell.
class PlaylistDetailScreen extends ConsumerStatefulWidget {
  const PlaylistDetailScreen({super.key, required this.playlistId});

  final String playlistId;

  @override
  ConsumerState<PlaylistDetailScreen> createState() =>
      _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends ConsumerState<PlaylistDetailScreen> {
  String _lastCoverKey = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final plAsync = ref.watch(playlistDetailProvider(widget.playlistId));
    final width = MediaQuery.sizeOf(context).width;
    final layout = AppLayoutClass.fromWidth(width);
    final isWide = width >= AppLayoutClass.compactMax;

    return plAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => NetworkErrorView(
        message: e.toString(),
        onRetry: () => ref.invalidate(playlistDetailProvider(widget.playlistId)),
        onBrowseDownloads: () => context.go('/downloads'),
      ),
      data: (pl) {
        final coverId = pl.displayCoverArt;
        if (_lastCoverKey != coverId) {
          _lastCoverKey = coverId;
          syncDetailAmbience(ref, srv, coverId, mounted);
        }
        final count = pl.entries.isNotEmpty ? pl.entries.length : pl.songCount;
        final totalSecs = pl.duration > 0
            ? pl.duration
            : pl.entries.fold<int>(0, (acc, t) => acc + t.duration);
        final durLabel = formatTotalDuration(totalSecs);

        final dlState = ref.watch(downloadsProvider);
        final isPlaylistSaved =
            dlState.playlists.any((p) => p.id == pl.id) ||
            (pl.entries.isNotEmpty &&
                pl.entries.every((t) => dlState.isTrackDownloaded(t.id)));
        final onDownloadPlaylist =
            (DownloadStorage.isSupported && pl.entries.isNotEmpty)
            ? () {
                final dm = ref.read(downloadManagerProvider);
                if (isPlaylistSaved) {
                  unawaited(dm.removeContainerDownload('playlist', pl.id));
                } else {
                  unawaited(dm.enqueuePlaylist(pl, pl.entries));
                }
              }
            : null;

        return ListView(
          padding: EdgeInsets.all(
            isWide ? AppTokens.spaceXl : AppTokens.spaceLg,
          ),
          children: [
            if (layout.isDesktopShell) const _DesktopBackStrip(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                CoverArtView(
                  coverIdOrUrl: coverId,
                  size: isWide ? 160 : 104,
                  radius: AppTokens.radiusLg,
                  fallbackIcon: LucideIcons.listMusic,
                ),
                SizedBox(
                  width: isWide ? AppTokens.spaceXl : AppTokens.spaceMd,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pl.name,
                        style: isWide
                            ? Theme.of(context).textTheme.headlineMedium
                            : Theme.of(context).textTheme.titleLarge,
                      ),
                      if (pl.comment.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          pl.comment,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        [
                          '$count tracks',
                          if (durLabel.isNotEmpty) durLabel,
                        ].join(' · '),
                        style: TextStyle(color: c.faint, fontSize: 11.5),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      ActionPills(
                        onPlay: pl.entries.isNotEmpty
                            ? () => ref
                                .read(playbackControllerProvider)
                                .playTracks(pl.entries, startIndex: 0)
                            : null,
                        onShuffle: pl.entries.isNotEmpty
                            ? () => ref
                                .read(playbackControllerProvider)
                                .playTracks(
                                  pl.entries,
                                  shuffle: true,
                                  pickRandomStart: true,
                                )
                            : null,
                        onDownload: onDownloadPlaylist,
                        isDownloaded: isPlaylistSaved,
                        onShare: pl.entries.isNotEmpty
                            ? () => showCreateShareDialog(
                                  context,
                                  ref,
                                  itemIds: [for (final t in pl.entries) t.id],
                                  itemLabel: pl.name,
                                  kind: ShareKind.playlist,
                                )
                            : null,
                        onEdit: () => showEditPlaylistDialog(context, ref, pl),
                        onDelete: () async {
                          final deleted = await confirmDeletePlaylist(
                            context,
                            ref,
                            pl,
                          );
                          if (deleted && context.mounted) {
                            context.pop();
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.spaceXl),
            const TrackTableHeader(),
            for (var i = 0; i < pl.entries.length; i++)
              buildPlayableTrackRow(
                context: context,
                ref: ref,
                track: pl.entries[i],
                trackList: pl.entries,
                listIndex: i,
                displayIndex: i + 1,
                showCover: true,
                includeAlbumAction: true,
              ),
          ],
        );
      },
    );
  }
}

/// Playlist-like detail view for a daily Quick Pick card.
class QuickPickDetailScreen extends ConsumerStatefulWidget {
  const QuickPickDetailScreen({
    super.key,
    required this.pickId,
    this.initialPick,
  });

  final String pickId;
  final QuickPick? initialPick;

  @override
  ConsumerState<QuickPickDetailScreen> createState() =>
      _QuickPickDetailScreenState();
}

class _QuickPickDetailScreenState extends ConsumerState<QuickPickDetailScreen> {
  String _lastCoverKey = '';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final picksAsync = ref.watch(quickPicksProvider);
    final width = MediaQuery.sizeOf(context).width;
    final layout = AppLayoutClass.fromWidth(width);
    final isWide = width >= AppLayoutClass.compactMax;

    QuickPick? resolved = widget.initialPick;
    final list = picksAsync.asData?.value;
    if (resolved == null && list != null) {
      for (final p in list) {
        if (p.id == widget.pickId) {
          resolved = p;
          break;
        }
      }
    }

    if (resolved == null) {
      if (picksAsync.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      return NetworkErrorView(
        message: 'Quick pick "${widget.pickId}" is not available.',
        onRetry: () => ref.invalidate(quickPicksProvider),
        onBrowseDownloads: () => context.go('/downloads'),
      );
    }

    final pick = resolved;
    final tracks = [
      pick.seedTrack,
      ...dedupeMixTracks(
        pick.heuristicPool,
        excludeIds: {pick.seedTrack.id},
        limit: 40,
      ),
    ];
    final heroCover = pick.collageCoverIds.isNotEmpty
        ? pick.collageCoverIds.first
        : trackCoverId(pick.seedTrack);
    if (_lastCoverKey != heroCover) {
      _lastCoverKey = heroCover;
      syncDetailAmbience(ref, srv, heroCover, mounted);
    }
    final totalSecs = tracks.fold<int>(0, (acc, t) => acc + t.duration);
    final durLabel = formatTotalDuration(totalSecs);

    return ListView(
      padding: EdgeInsets.all(
        isWide ? AppTokens.spaceXl : AppTokens.spaceLg,
      ),
      children: [
        if (layout.isDesktopShell) const _DesktopBackStrip(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _QuickPickDetailCollage(
              coverIds: pick.collageCoverIds,
              size: isWide ? 160 : 104,
            ),
            SizedBox(
              width: isWide ? AppTokens.spaceXl : AppTokens.spaceMd,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'QUICK PICK · INSTANT MIX',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pick.title,
                    style: isWide
                        ? Theme.of(context).textTheme.headlineMedium
                        : Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pick.subtitle,
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      '${tracks.length} tracks',
                      if (durLabel.isNotEmpty) durLabel,
                    ].join(' · '),
                    style: TextStyle(color: c.faint, fontSize: 11.5),
                  ),
                  const SizedBox(height: AppTokens.spaceMd),
                  ActionPills(
                    onPlay: () => ref
                        .read(playbackControllerProvider)
                        .playTracks(tracks, startIndex: 0),
                    onShuffle: () => ref
                        .read(playbackControllerProvider)
                        .playTracks(
                          tracks,
                          shuffle: true,
                          pickRandomStart: true,
                        ),
                    onRadio: () => unawaited(
                      ref.read(playbackControllerProvider).startRadio(
                            pick.seedTrack,
                            fallbackPool: pick.heuristicPool,
                          ),
                    ),
                    onShare: () => showCreateShareDialog(
                      context,
                      ref,
                      itemIds: [for (final t in tracks) t.id],
                      itemLabel: pick.title,
                      kind: ShareKind.playlist,
                    ),
                    onSavePlaylist: () => showSaveAsPlaylistDialog(
                      context,
                      ref,
                      defaultName: pick.title,
                      tracks: tracks,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceXl),
        const TrackTableHeader(),
        for (var i = 0; i < tracks.length; i++)
          buildPlayableTrackRow(
            context: context,
            ref: ref,
            track: tracks[i],
            trackList: tracks,
            listIndex: i,
            displayIndex: i + 1,
            showCover: true,
            includeAlbumAction: true,
          ),
      ],
    );
  }
}

class _QuickPickDetailCollage extends StatelessWidget {
  const _QuickPickDetailCollage({
    required this.coverIds,
    required this.size,
  });

  final List<String> coverIds;
  final double size;

  @override
  Widget build(BuildContext context) {
    final half = size / 2;
    String idAt(int i) =>
        coverIds.isEmpty ? '' : coverIds[i % coverIds.length];
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: SizedBox(
        width: size,
        height: size,
        child: Column(
          children: [
            Row(
              children: [
                CoverArtView(coverIdOrUrl: idAt(0), size: half, radius: 0),
                CoverArtView(coverIdOrUrl: idAt(1), size: half, radius: 0),
              ],
            ),
            Row(
              children: [
                CoverArtView(coverIdOrUrl: idAt(2), size: half, radius: 0),
                CoverArtView(coverIdOrUrl: idAt(3), size: half, radius: 0),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
