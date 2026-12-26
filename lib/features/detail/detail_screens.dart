import 'dart:async';
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show Clipboard, ClipboardData, Uint8List;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

import '../../app/providers.dart';
import '../../app/shell.dart';
import '../../core/api/onzoku_models.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/local_library/local_library_client.dart';
import '../../core/mix/mix_engine.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/utils/formatters.dart';
import '../../l10n/l10n.dart';
import '../../shared/bulk_track_selection.dart';
import '../../shared/widgets/star_rating.dart';
import '../library/tag_editor_dialog.dart';
import '../player/player_widgets.dart';
import '../playlists/playlist_dialogs.dart';
import '../shares/shares_sheet.dart';

String formatTotalDuration(int seconds) =>
    seconds <= 0 ? '' : formatDurationSeconds(seconds);

/// Represents a row inside an album track list: either a disc section header or a track entry.
sealed class AlbumTrackListItem {
  const AlbumTrackListItem();
}

/// Disc header row for multi-disc albums.
final class AlbumDiscHeaderItem extends AlbumTrackListItem {
  const AlbumDiscHeaderItem({required this.discNumber, this.title = ''});

  final int discNumber;
  final String title;

  String get label {
    final trimmed = title.trim();
    return trimmed.isNotEmpty ? 'Disc $discNumber — $trimmed' : 'Disc $discNumber';
  }

  String localizedLabel(BuildContext context) {
    final trimmed = title.trim();
    return trimmed.isNotEmpty
        ? context.l10n.brwDiscTitle(discNumber, trimmed)
        : context.l10n.brwDiscNumber(discNumber);
  }
}

/// Track row pointing to [songIndex] in `album.songs`.
final class AlbumTrackEntryItem extends AlbumTrackListItem {
  const AlbumTrackEntryItem({required this.songIndex});

  final int songIndex;
}

/// Builds the flat display list for an album's tracks, inserting disc headers
/// whenever the album spans multiple discs or contains any track with `discNumber > 1`.
List<AlbumTrackListItem> buildAlbumTrackListItems(
  List<Track> allSongs,
  List<int> visibleIndexes,
  Map<int, String> discTitles,
) {
  if (visibleIndexes.isEmpty) return const [];
  final distinctDiscs = <int>{};
  for (final song in allSongs) {
    distinctDiscs.add(song.discNumber > 0 ? song.discNumber : 1);
  }
  final isMultiDisc =
      distinctDiscs.length > 1 || distinctDiscs.any((d) => d > 1);
  if (!isMultiDisc) {
    return [for (final idx in visibleIndexes) AlbumTrackEntryItem(songIndex: idx)];
  }
  final items = <AlbumTrackListItem>[];
  int? currentDisc;
  for (final idx in visibleIndexes) {
    final raw = allSongs[idx].discNumber;
    final disc = raw > 0 ? raw : 1;
    if (disc != currentDisc) {
      currentDisc = disc;
      items.add(
        AlbumDiscHeaderItem(
          discNumber: disc,
          title: discTitles[disc] ?? '',
        ),
      );
    }
    items.add(AlbumTrackEntryItem(songIndex: idx));
  }
  return items;
}

int _detailAmbienceRequestToken = 0;

void syncDetailAmbience(
  WidgetRef ref,
  ServerConfig? srv,
  String coverIdOrUrl,
  bool Function() isMounted, {
  String? cacheScope,
  BuildContext? context,
}) {
  if (coverIdOrUrl.isEmpty) return;
  final localPath =
      ref.read(downloadsProvider).localCoverPathFor(coverIdOrUrl) ??
      ref.read(localLibraryIndexProvider).localCoverPathFor(coverIdOrUrl);
  final dlProvider = localPath != null
      ? DownloadStorage.localImageProvider(localPath)
      : null;
  final uri = dlProvider == null
      ? buildCoverArtUri(srv, coverIdOrUrl, size: 128)
      : null;
  if (dlProvider == null && uri == null) return;
  final url = uri?.toString();
  final key = '${cacheScope ?? srv?.id ?? 'public'}:$coverIdOrUrl';
  final token = ++_detailAmbienceRequestToken;
  final extractor = ref.read(ambienceExtractorProvider);
  final diskCache = dlProvider == null
      ? ref.read(coverDiskCacheProvider)
      : null;
  unawaited(() async {
    ImageProvider<Object>? provider = dlProvider;
    if (provider == null && diskCache != null && diskCache.isSupported) {
      final cachedPath =
          diskCache.getCachedPathSync(url!, 256) ??
          await diskCache.getOrFetch(uri!, 256);
      if (cachedPath != null) {
        provider = DownloadStorage.localImageProvider(cachedPath);
      }
    }
    if (!isMounted() || token != _detailAmbienceRequestToken) return;
    final palette = await extractor.extract(
      key,
      provider ?? NetworkImage(url!),
      imageUrl: url,
    );
    if (!isMounted() || palette == null) return;
    if (token != _detailAmbienceRequestToken) return;
    if (context != null &&
        (!context.mounted || ModalRoute.of(context)?.isCurrent != true)) {
      return;
    }
    ref.read(ambiencePaletteProvider.notifier).setPalette(palette);
  }());
}

Future<bool> _confirmRemoveContainerDownload(
  BuildContext context, {
  required bool isPlaylist,
  required String title,
}) async {
  final c = context.colors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: c.elevated,
      title: Text(
        isPlaylist
            ? ctx.l10n.brwRemoveDownloadedPlaylistTitle
            : ctx.l10n.brwRemoveDownloadedAlbumTitle,
      ),
      content: Text(ctx.l10n.brwRemoveOfflineDownloadsBody(title)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(ctx.l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: c.err,
            foregroundColor: AppAccent.onAccentFor(c.err),
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(ctx.l10n.commonRemove),
        ),
      ],
    ),
  );
  return confirmed == true;
}

class _DesktopBackStrip extends StatelessWidget {
  const _DesktopBackStrip();

  @override
  Widget build(BuildContext context) {
    if (DesktopTopBarScope.isActive(context) || !GoRouter.of(context).canPop()) {
      return const SizedBox.shrink();
    }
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
                Text(context.l10n.commonBack, style: TextStyle(color: c.dim, fontSize: 12.5)),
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
                  context.l10n.librarySortTitle.toUpperCase(),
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

class _DetailTrackFilterBar extends StatelessWidget {
  const _DetailTrackFilterBar({
    required this.controller,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
    required this.totalCount,
    required this.filteredCount,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final int totalCount;
  final int filteredCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isFiltering = controller.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
      child: Row(
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: SizedBox(
                height: 36,
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  style: TextStyle(fontSize: 12.5, color: c.text),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: hintText,
                    hintStyle: TextStyle(fontSize: 12.5, color: c.faint),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    prefixIcon: Icon(LucideIcons.search, size: 14, color: c.dim),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    suffixIcon: controller.text.isNotEmpty
                        ? IconButton(
                            tooltip: context.l10n.detailClearFilter,
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            onPressed: onClear,
                            icon: Icon(LucideIcons.x, size: 14, color: c.dim),
                          )
                        : null,
                    suffixIconConstraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    filled: true,
                    fillColor: c.elevated.withValues(alpha: 0.72),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      borderSide: BorderSide(color: c.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      borderSide: BorderSide(color: c.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      borderSide: BorderSide(color: c.accentLine),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (isFiltering) ...[
            const SizedBox(width: 10),
            Text(
              context.l10n.brwFilteredOfTotal(filteredCount, totalCount),
              style: TextStyle(color: c.dim, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class ActionPills extends StatelessWidget {
  const ActionPills({
    super.key,
    this.centered = false,
    this.onPlay,
    this.onShuffle,
    this.isStarred = false,
    this.onToggleStar,
    this.onDownload,
    this.isDownloaded = false,
    this.onRadio,
    this.onShare,
    this.onSavePlaylist,
    this.onAddTracks,
    this.onExportM3U8,
    this.onEdit,
    this.onEditTags,
    this.onRemoveDuplicates,
    this.onSortOrder,
    this.onClone,
    this.onDelete,
  });

  final bool centered;
  final VoidCallback? onPlay;
  final VoidCallback? onShuffle;
  final bool isStarred;
  final VoidCallback? onToggleStar;
  final VoidCallback? onDownload;
  final bool isDownloaded;
  final VoidCallback? onRadio;
  final VoidCallback? onShare;
  final VoidCallback? onSavePlaylist;
  final VoidCallback? onAddTracks;
  final VoidCallback? onExportM3U8;
  final VoidCallback? onEdit;
  final VoidCallback? onEditTags;
  final VoidCallback? onRemoveDuplicates;
  final VoidCallback? onSortOrder;
  final VoidCallback? onClone;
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
            label: Text(context.l10n.commonPlay, style: const TextStyle(fontSize: 14)),
          ),
        ),
        SizedBox(
          width: 48,
          height: 42,
          child: Tooltip(
            message: context.l10n.commonShuffle,
            child: OutlinedButton(
              onPressed: _haptic(onShuffle),
              style: secondaryIconStyle,
              child: const Icon(LucideIcons.shuffle, size: 17),
            ),
          ),
        ),
        if (onToggleStar != null)
          SizedBox(
            width: 48,
            height: 42,
            child: Tooltip(
              message: isStarred
                  ? context.l10n.actionUnstarTrack
                  : context.l10n.actionStarTrack,
              child: OutlinedButton(
                onPressed: _haptic(onToggleStar),
                style: secondaryIconStyle,
                child: Icon(
                  isStarred ? Icons.favorite_rounded : LucideIcons.heart,
                  size: isStarred ? 18 : 17,
                  color: isStarred ? context.colors.accent : null,
                ),
              ),
            ),
          ),
        if (onDownload != null)
          SizedBox(
            width: 48,
            height: 42,
            child: Tooltip(
              message: isDownloaded
                  ? context.l10n.brwRemoveDownload
                  : context.l10n.brwDownloadForOffline,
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
            child: Tooltip(
              message: context.l10n.actionStartRadio,
              child: OutlinedButton(
                onPressed: _haptic(onRadio),
                style: secondaryIconStyle,
                child: const Icon(LucideIcons.radio, size: 17),
              ),
            ),
          ),
        if (onShare != null)
          SizedBox(
            width: 48,
            height: 42,
            child: Tooltip(
              message: context.l10n.commonShare,
              child: OutlinedButton(
                onPressed: _haptic(onShare),
                style: secondaryIconStyle,
                child: const Icon(LucideIcons.share2, size: 17),
              ),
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
              label: Text(context.l10n.detailSavePlaylist),
            ),
          ),
        if (onAddTracks != null)
          SizedBox(
            height: 42,
            child: OutlinedButton.icon(
              onPressed: _haptic(onAddTracks),
              style: _secondaryStyle(
                context,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(0, 42),
              ),
              icon: const Icon(LucideIcons.plus, size: 16),
              label: Text(context.l10n.detailAddTracks),
            ),
          ),
        if (onEdit != null)
          SizedBox(
            width: 48,
            height: 42,
            child: Tooltip(
              message: context.l10n.playlistEdit,
              child: OutlinedButton(
                onPressed: _haptic(onEdit),
                style: secondaryIconStyle,
                child: const Icon(LucideIcons.pencil, size: 17),
              ),
            ),
          ),
        if (onExportM3U8 != null)
          SizedBox(
            width: 48,
            height: 42,
            child: Tooltip(
              message: context.l10n.brwExportM3u8,
              child: OutlinedButton(
                onPressed: _haptic(onExportM3U8),
                style: secondaryIconStyle,
                child: const Icon(LucideIcons.fileDown, size: 17),
              ),
            ),
          ),
        if (onEditTags != null)
          SizedBox(
            width: 48,
            height: 42,
            child: Tooltip(
              message: context.l10n.actionEditTags,
              child: OutlinedButton(
                onPressed: _haptic(onEditTags),
                style: secondaryIconStyle,
                child: const Icon(LucideIcons.tags, size: 17),
              ),
            ),
          ),
        if (onRemoveDuplicates != null ||
            onSortOrder != null ||
            onClone != null)
          SizedBox(
            width: 48,
            height: 42,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.elevated.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: context.colors.text.withValues(alpha: 0.16),
                ),
              ),
              child: PopupMenuButton<String>(
                tooltip: context.l10n.detailPlaylistTools,
                padding: EdgeInsets.zero,
                color: context.colors.elevated,
                icon: Icon(
                  LucideIcons.ellipsisVertical,
                  size: 17,
                  color: context.colors.text,
                ),
                onSelected: (value) {
                  AppHaptics.light();
                  switch (value) {
                    case 'dedup':
                      onRemoveDuplicates?.call();
                    case 'sort':
                      onSortOrder?.call();
                    case 'clone':
                      onClone?.call();
                  }
                },
                itemBuilder: (ctx) {
                  final c = ctx.colors;
                  return [
                    if (onRemoveDuplicates != null)
                      PopupMenuItem<String>(
                        value: 'dedup',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.listFilter, size: 16, color: c.dim),
                            Text(ctx.l10n.detailRemoveDuplicates),
                          ],
                        ),
                      ),
                    if (onSortOrder != null)
                      PopupMenuItem<String>(
                        value: 'sort',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.arrowUpDown, size: 16, color: c.dim),
                            Text(ctx.l10n.detailSortAndSaveOrder),
                          ],
                        ),
                      ),
                    if (onClone != null)
                      PopupMenuItem<String>(
                        value: 'clone',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.copy, size: 16, color: c.dim),
                            Text(ctx.l10n.detailClonePlaylist),
                          ],
                        ),
                      ),
                  ];
                },
              ),
            ),
          ),
        if (onDelete != null)
          SizedBox(
            width: 48,
            height: 42,
            child: Tooltip(
              message: context.l10n.actionDeletePlaylist,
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
          ),
      ],
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: c.bg.withValues(alpha: c.isLight ? 0.65 : 0.48),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.line.withValues(alpha: 0.85)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11.5, color: c.dim),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.dim,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-width dark-gradient hero banner used on narrow or portrait screens.
class _DetailHeroBanner extends StatelessWidget {
  const _DetailHeroBanner({
    required this.artwork,
    required this.title,
    this.titleTrailing,
    this.subtitle,
    this.metaPills = const [],
    this.footer,
    required this.actions,
  });

  final Widget artwork;
  final String title;
  final Widget? titleTrailing;
  final Widget? subtitle;
  final List<Widget> metaPills;
  final Widget? footer;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        border: Border.all(color: c.line.withValues(alpha: 0.78)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              c.accent.withValues(alpha: c.isLight ? 0.10 : 0.16),
              c.elevated,
            ),
            c.card.withValues(alpha: 0.94),
            c.bg.withValues(alpha: 0.88),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              artwork,
              const SizedBox(width: AppTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (titleTrailing != null) ...[
                          const SizedBox(width: 6),
                          titleTrailing!,
                        ],
                      ],
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      subtitle!,
                    ],
                    if (metaPills.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: metaPills,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (footer != null) ...[
            const SizedBox(height: AppTokens.spaceMd),
            footer!,
          ],
          const SizedBox(height: AppTokens.spaceMd),
          actions,
        ],
      ),
    );
  }
}

/// Album detail: two-column split on wide landscape screens, full-width hero banner on narrow/portrait screens.
class AlbumDetailScreen extends ConsumerStatefulWidget {
  const AlbumDetailScreen({super.key, required this.albumId});

  final String albumId;

  @override
  ConsumerState<AlbumDetailScreen> createState() => _AlbumDetailScreenState();
}

class _AlbumDetailScreenState extends ConsumerState<AlbumDetailScreen> {
  String _lastCoverKey = '';
  final TextEditingController _filterCtrl = TextEditingController();
  String _filterQuery = '';
  final TrackSelectionController _selectionCtrl = TrackSelectionController();
  bool? _starredOverride;
  int? _ratingOverride;

  @override
  void didUpdateWidget(covariant AlbumDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.albumId != widget.albumId) {
      _filterCtrl.clear();
      _filterQuery = '';
      _selectionCtrl.clear();
      _starredOverride = null;
      _ratingOverride = null;
    }
  }

  @override
  void dispose() {
    _selectionCtrl.dispose();
    _filterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final bundleAsync = ref.watch(albumDetailProvider(widget.albumId));
    final mediaSize = MediaQuery.sizeOf(context);
    final layout = AppLayoutClass.fromWidth(mediaSize.width);

    return bundleAsync.when(
      loading: () => const SkeletonTrackList(),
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
          syncDetailAmbience(
            ref,
            srv,
            coverId,
            () => mounted,
            context: context,
          );
        }

        final count = alb.songs.isNotEmpty ? alb.songs.length : alb.songCount;
        final totalSecs = alb.duration > 0
            ? alb.duration
            : alb.songs.fold<int>(0, (acc, t) => acc + t.duration);
        final durLabel = formatTotalDuration(totalSecs);
        final metaParts = <String>[
          if (alb.displayReleaseDate.isNotEmpty) alb.displayReleaseDate,
          if (alb.genre.isNotEmpty) alb.genre,
          context.l10n.brwTracksCountPlain(count),
          if (durLabel.isNotEmpty) durLabel,
          if (alb.version.isNotEmpty) alb.version,
        ];

        final showFilter = alb.songs.length > 12;
        final q = _filterQuery.trim().toLowerCase();
        final visibleIndexes = <int>[
          for (var i = 0; i < alb.songs.length; i++)
            if (!showFilter ||
                q.isEmpty ||
                alb.songs[i].title.toLowerCase().contains(q) ||
                alb.songs[i].formattedArtist.toLowerCase().contains(q))
              i,
        ];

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
        final isAlbumSaved = ref.watch(
          downloadsProvider.select(
            (dlState) =>
                dlState.albums.any((a) => a.id == alb.id) ||
                (alb.songs.isNotEmpty &&
                    alb.songs.every((t) => dlState.isTrackDownloaded(t.id))),
          ),
        );
        final onDownloadAlbum = (DownloadStorage.isSupported && alb.songs.isNotEmpty)
            ? () async {
                final dm = ref.read(downloadManagerProvider);
                if (isAlbumSaved) {
                  final confirmed = await _confirmRemoveContainerDownload(
                    context,
                    isPlaylist: false,
                    title: alb.name,
                  );
                  if (!confirmed || !mounted) return;
                  await dm.removeContainerDownload('album', alb.id);
                } else {
                  await dm.enqueueAlbum(alb, alb.songs);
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
        final onEditAlbumTags =
            (srv?.isOnzoku == true && !alb.id.startsWith('fed:'))
            ? () => showAlbumTagEditorDialog(
                  context,
                  ref,
                  albumId: alb.id,
                  initialName: alb.name,
                )
            : null;
        final isStarredInCache = ref.watch(
          starredProvider.select(
            (s) => s.asData?.value.albums.any((a) => a.id == alb.id) ?? false,
          ),
        );
        final albumStarred = _starredOverride ?? (alb.isStarred || isStarredInCache);
        final albumRating = _ratingOverride ?? alb.userRating;
        Future<void> onToggleAlbumStar() async {
          final next = !albumStarred;
          setState(() => _starredOverride = next);
          final res = await toggleAlbumStar(
            context,
            ref,
            alb,
            currentStarred: albumStarred,
          );
          if (!mounted) return;
          if (res == null) {
            setState(() => _starredOverride = null);
          } else {
            setState(() => _starredOverride = res);
          }
        }
        Future<void> onRateAlbum(int nextRating) async {
          final prev = _ratingOverride;
          setState(() => _ratingOverride = nextRating);
          final ok = await submitItemRating(
            context,
            ref,
            itemId: alb.id,
            rating: nextRating,
            albumId: alb.id,
            artistId: alb.artistId.isNotEmpty ? alb.artistId : null,
          );
          if (!mounted) return;
          if (!ok) {
            setState(() => _ratingOverride = prev);
          }
        }
        final trackListItems = buildAlbumTrackListItems(
          alb.songs,
          visibleIndexes,
          alb.discTitles,
        );

        Widget buildTrackHeader() => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showFilter || alb.songs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.spaceXs),
                child: Row(
                  children: [
                    if (showFilter)
                      Expanded(
                        child: _DetailTrackFilterBar(
                          controller: _filterCtrl,
                          hintText: context.l10n.detailFilterTracks,
                          onChanged: (v) => setState(() => _filterQuery = v),
                          onClear: () {
                            _filterCtrl.clear();
                            setState(() => _filterQuery = '');
                          },
                          totalCount: alb.songs.length,
                          filteredCount: visibleIndexes.length,
                        ),
                      )
                    else
                      const Spacer(),
                    if (alb.songs.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      BulkSelectToggleButton(
                        controller: _selectionCtrl,
                        compact: true,
                      ),
                    ],
                  ],
                ),
              ),
            const TrackTableHeader(),
          ],
        );

        Widget buildAlbumTrackRow(BuildContext context, int idx) {
          final item = trackListItems[idx];
          if (item is AlbumDiscHeaderItem) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                4,
                idx == 0 ? AppTokens.spaceXs : AppTokens.spaceMd,
                4,
                AppTokens.spaceXs,
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.disc3, size: 14, color: c.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.localizedLabel(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          final i = (item as AlbumTrackEntryItem).songIndex;
          return SelectableTrackRow(
            controller: _selectionCtrl,
            track: alb.songs[i],
            trackList: alb.songs,
            listIndex: i,
            displayIndex:
                alb.songs[i].track > 0 ? alb.songs[i].track : i + 1,
          );
        }

        final noMatchPlaceholder = Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXl),
          child: Center(
            child: Text(
              context.l10n.brwNoTracksMatch(_filterQuery),
              style: TextStyle(color: c.dim),
            ),
          ),
        );

        return Stack(
          children: [
            LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : mediaSize.width;
            final height = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : mediaSize.height;
            final isWide =
                width >= AppLayoutClass.mediumMax && width >= height;

            if (isWide) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.spaceXl,
                  AppTokens.spaceXl,
                  AppTokens.spaceXl,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (layout.isDesktopShell) const _DesktopBackStrip(),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: (width * 0.23).clamp(236.0, 296.0),
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.only(
                                bottom: AppTokens.spaceXl,
                              ),
                              child: Column(
                                children: [
                                  CoverArtView(
                                    coverIdOrUrl: coverId,
                                    size: (width * 0.16).clamp(172.0, 224.0),
                                    radius: AppTokens.radiusLg,
                                  ),
                                  const SizedBox(height: AppTokens.spaceMd),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          alb.name,
                                          textAlign: TextAlign.center,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleLarge,
                                        ),
                                      ),
                                      if (alb.isExplicit) ...[
                                        const SizedBox(width: 6),
                                        const ExplicitBadge(),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  InkWell(
                                    onTap: alb.navigableArtists
                                            .any((a) => a.id.isNotEmpty)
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
                                      style: TextStyle(
                                        color: c.dim,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                  if (alb.recordLabels.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      alb.recordLabels.join(', '),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: c.faint,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: AppTokens.spaceSm),
                                  StarRatingBar(
                                    rating: albumRating,
                                    size: 19,
                                    onChanged: (r) => unawaited(onRateAlbum(r)),
                                  ),
                                  const SizedBox(height: AppTokens.spaceMd),
                                  ActionPills(
                                    centered: true,
                                    onPlay: onPlayAlbum,
                                    onShuffle: onShuffleAlbum,
                                    isStarred: albumStarred,
                                    onToggleStar: () =>
                                        unawaited(onToggleAlbumStar()),
                                    onDownload: onDownloadAlbum,
                                    isDownloaded: isAlbumSaved,
                                    onRadio: onRadioAlbum,
                                    onShare: onShareAlbum,
                                    onEditTags: onEditAlbumTags,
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
                                              style: const TextStyle(
                                                fontSize: 10.5,
                                              ),
                                            ),
                                            backgroundColor: c.elevated,
                                            side: BorderSide(color: c.line),
                                            visualDensity:
                                                VisualDensity.compact,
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
                          ),
                          const SizedBox(width: AppTokens.spaceXl),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                buildTrackHeader(),
                                Expanded(
                                  child: visibleIndexes.isEmpty && q.isNotEmpty
                                      ? noMatchPlaceholder
                                      : ListView.builder(
                                          padding: const EdgeInsets.only(
                                            bottom: 84,
                                          ),
                                          itemCount: trackListItems.length,
                                          itemBuilder: buildAlbumTrackRow,
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            final heroCoverSize = width >= 420 ? 116.0 : 96.0;
            final heroMetaPills = <Widget>[
              if (alb.displayReleaseDate.isNotEmpty)
                _MetaPill(
                  label: alb.displayReleaseDate,
                  icon: LucideIcons.calendar,
                ),
              _MetaPill(
                label: context.l10n.trackCountLabel(count),
                icon: LucideIcons.music,
              ),
              if (durLabel.isNotEmpty)
                _MetaPill(label: durLabel, icon: LucideIcons.clock),
              if (alb.genre.isNotEmpty) _MetaPill(label: alb.genre),
              if (alb.version.isNotEmpty) _MetaPill(label: alb.version),
            ];

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.spaceLg,
                    AppTokens.spaceLg,
                    AppTokens.spaceLg,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (layout.isDesktopShell) const _DesktopBackStrip(),
                        _DetailHeroBanner(
                          artwork: CoverArtView(
                            coverIdOrUrl: coverId,
                            size: heroCoverSize,
                            radius: AppTokens.radiusLg,
                          ),
                          title: alb.name,
                          titleTrailing: alb.isExplicit
                              ? const ExplicitBadge()
                              : null,
                          subtitle: InkWell(
                            onTap: alb.navigableArtists
                                    .any((a) => a.id.isNotEmpty)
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
                          metaPills: heroMetaPills,
                          footer: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StarRatingBar(
                                rating: albumRating,
                                size: 19,
                                onChanged: (r) => unawaited(onRateAlbum(r)),
                              ),
                              if (alb.recordLabels.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  alb.recordLabels.join(', '),
                                  style: TextStyle(
                                    color: c.faint,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                              if (alb.moods.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final mood in alb.moods)
                                      _MetaPill(label: mood),
                                  ],
                                ),
                              ],
                              if (bundle.info.notes.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  bundle.info.notes,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.dim,
                                    fontSize: 12,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          actions: ActionPills(
                            onPlay: onPlayAlbum,
                            onShuffle: onShuffleAlbum,
                            isStarred: albumStarred,
                            onToggleStar: () => unawaited(onToggleAlbumStar()),
                            onDownload: onDownloadAlbum,
                            isDownloaded: isAlbumSaved,
                            onRadio: onRadioAlbum,
                            onShare: onShareAlbum,
                            onEditTags: onEditAlbumTags,
                          ),
                        ),
                        const SizedBox(height: AppTokens.spaceLg),
                        buildTrackHeader(),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.spaceLg,
                    0,
                    AppTokens.spaceLg,
                    84,
                  ),
                  sliver: visibleIndexes.isEmpty && q.isNotEmpty
                      ? SliverToBoxAdapter(child: noMatchPlaceholder)
                      : SliverList.builder(
                          itemCount: trackListItems.length,
                          itemBuilder: buildAlbumTrackRow,
                        ),
                ),
              ],
            );
          },
        ),
        BulkTrackActionBar(
          controller: _selectionCtrl,
          tracks: alb.songs,
        ),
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
  static const int _initialTopSongsCount = 10;

  String _lastCoverKey = '';
  bool _showAllTopSongs = false;
  bool? _starredOverride;
  int? _ratingOverride;

  @override
  void didUpdateWidget(covariant ArtistDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.artistId != widget.artistId) {
      _showAllTopSongs = false;
      _starredOverride = null;
      _ratingOverride = null;
    }
  }

  Future<void> _playAllArtistTracks(
    ArtistDetailBundle bundle, {
    required bool shuffle,
  }) async {
    final tracks = await resolveArtistAllTracks(ref, bundle);
    if (!mounted || tracks.isEmpty) return;
    await ref
        .read(playbackControllerProvider)
        .playTracks(
          tracks,
          startIndex: 0,
          shuffle: shuffle,
          pickRandomStart: shuffle,
        );
  }

  Future<void> _startArtistRadio(ArtistDetailBundle bundle) async {
    final tracks = await resolveArtistAllTracks(ref, bundle);
    if (!mounted || tracks.isEmpty) return;
    await ref
        .read(playbackControllerProvider)
        .startRadio(tracks.first, fallbackPool: tracks);
  }

  Future<void> _downloadArtist(ArtistDetailBundle bundle) async {
    final dm = ref.read(downloadManagerProvider);
    final client = ref.read(subsonicClientProvider);
    var totalTracks = 0;
    final seenIds = <String>{};
    if (client != null && bundle.artist.albums.isNotEmpty) {
      for (final album in bundle.artist.albums) {
        try {
          final full = await client.getAlbum(album.id);
          if (full.songs.isNotEmpty) {
            await dm.enqueueAlbum(full, full.songs);
            for (final t in full.songs) {
              if (seenIds.add(t.id)) totalTracks++;
            }
          }
        } catch (_) {}
      }
    }
    final remainingTop = [
      for (final t in bundle.topSongs)
        if (seenIds.add(t.id)) t,
    ];
    if (remainingTop.isNotEmpty) {
      await dm.enqueueTracks(remainingTop);
      totalTracks += remainingTop.length;
    }
    if (totalTracks == 0) {
      if (!mounted) return;
      final fallbackTracks = await resolveArtistAllTracks(ref, bundle);
      if (fallbackTracks.isNotEmpty) {
        await dm.enqueueTracks(fallbackTracks);
        totalTracks = fallbackTracks.length;
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          totalTracks > 0
              ? context.l10n.brwQueuedArtistTracksOffline(
                  totalTracks,
                  bundle.artist.name,
                )
              : context.l10n.brwNoDownloadableTracksForArtist(
                  bundle.artist.name,
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final bundleAsync = ref.watch(artistDetailProvider(widget.artistId));
    final mediaWidth = MediaQuery.sizeOf(context).width;
    final layout = AppLayoutClass.fromWidth(mediaWidth);

    return bundleAsync.when(
      loading: () => const SkeletonTrackList(),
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
          syncDetailAmbience(ref, srv, img, () => mounted, context: context);
        }

        final releaseCount = art.albums.isNotEmpty
            ? art.albums.length
            : art.albumCount;
        final hasPlayable = bundle.topSongs.isNotEmpty || art.albums.isNotEmpty;
        final hasMoreTopSongs =
            bundle.topSongs.length > _initialTopSongsCount;
        final visibleTopSongs = (_showAllTopSongs || !hasMoreTopSongs)
            ? bundle.topSongs
            : bundle.topSongs.sublist(0, _initialTopSongsCount);
        final isStarredInCache = ref.watch(
          starredProvider.select(
            (s) => s.asData?.value.artists.any((a) => a.id == art.id) ?? false,
          ),
        );
        final artistStarred =
            _starredOverride ?? (art.isStarred || isStarredInCache);
        final artistRating = _ratingOverride ?? (art.userRating ?? 0);
        Future<void> onToggleArtistStar() async {
          final next = !artistStarred;
          setState(() => _starredOverride = next);
          final res = await toggleArtistStar(
            context,
            ref,
            art,
            currentStarred: artistStarred,
          );
          if (!mounted) return;
          if (res == null) {
            setState(() => _starredOverride = null);
          } else {
            setState(() => _starredOverride = res);
          }
        }
        Future<void> onRateArtist(int nextRating) async {
          final prev = _ratingOverride;
          setState(() => _ratingOverride = nextRating);
          final ok = await submitItemRating(
            context,
            ref,
            itemId: art.id,
            rating: nextRating,
            artistId: art.id,
          );
          if (!mounted) return;
          if (!ok) {
            setState(() => _ratingOverride = prev);
          }
        }
        final artistActions = ActionPills(
          onPlay: hasPlayable
              ? () => unawaited(_playAllArtistTracks(bundle, shuffle: false))
              : null,
          onShuffle: hasPlayable
              ? () => unawaited(_playAllArtistTracks(bundle, shuffle: true))
              : null,
          isStarred: artistStarred,
          onToggleStar: () => unawaited(onToggleArtistStar()),
          onDownload: (hasPlayable && DownloadStorage.isSupported)
              ? () => unawaited(_downloadArtist(bundle))
              : null,
          onRadio: hasPlayable
              ? () => unawaited(_startArtistRadio(bundle))
              : null,
          onEditTags:
              (srv?.isOnzoku == true && !art.id.startsWith('fed:'))
              ? () => showArtistTagEditorDialog(
                    context,
                    ref,
                    artistId: art.id,
                    initialName: art.name,
                  )
              : null,
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : mediaWidth;
            final isWide = width >= AppLayoutClass.compactMax;
            final heroCoverSize = width >= 420 ? 116.0 : 96.0;

            return ListView(
              padding: EdgeInsets.all(
                isWide ? AppTokens.spaceXl : AppTokens.spaceLg,
              ),
              children: [
                if (layout.isDesktopShell) const _DesktopBackStrip(),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CoverArtView(
                        coverIdOrUrl: img,
                        size: 160,
                        radius: AppTokens.radiusLg,
                        fallbackIcon: LucideIcons.user,
                      ),
                      const SizedBox(width: AppTokens.spaceXl),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              art.name,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                context.l10n.brwReleasesCount(releaseCount),
                                if (art.disambiguation.isNotEmpty)
                                  art.disambiguation,
                              ].join(' · '),
                              style: TextStyle(color: c.dim, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            StarRatingBar(
                              rating: artistRating,
                              size: 19,
                              onChanged: (r) => unawaited(onRateArtist(r)),
                            ),
                            if (bundle.info.biography.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 520,
                                ),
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
                            artistActions,
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  _DetailHeroBanner(
                    artwork: CoverArtView(
                      coverIdOrUrl: img,
                      size: heroCoverSize,
                      radius: AppTokens.radiusLg,
                      fallbackIcon: LucideIcons.user,
                    ),
                    title: art.name,
                    subtitle: art.disambiguation.isNotEmpty
                        ? Text(
                            art.disambiguation,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c.dim, fontSize: 13),
                          )
                        : null,
                    metaPills: [
                      _MetaPill(
                        label: context.l10n.brwReleaseCountPlural(releaseCount),
                        icon: LucideIcons.disc3,
                      ),
                      if (bundle.topSongs.isNotEmpty)
                        _MetaPill(
                          label: context.l10n.brwTopSongsCount(
                            bundle.topSongs.length,
                          ),
                          icon: LucideIcons.music,
                        ),
                    ],
                    footer: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StarRatingBar(
                          rating: artistRating,
                          size: 19,
                          onChanged: (r) => unawaited(onRateArtist(r)),
                        ),
                        if (bundle.info.biography.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            bundle.info.biography,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.dim,
                              fontSize: 12,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ],
                    ),
                    actions: artistActions,
                  ),
                if (bundle.topSongs.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.spaceXl),
                  SectionHeader(title: context.l10n.detailTopSongs),
                  for (var i = 0; i < visibleTopSongs.length; i++)
                    buildPlayableTrackRow(
                      context: context,
                      ref: ref,
                      track: visibleTopSongs[i],
                      trackList: bundle.topSongs,
                      listIndex: i,
                      displayIndex: i + 1,
                      showCover: true,
                      includeAlbumAction: true,
                    ),
                  if (hasMoreTopSongs)
                    Padding(
                      padding: const EdgeInsets.only(top: AppTokens.spaceSm),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: const ValueKey('artist-top-songs-toggle'),
                          onPressed: () => setState(
                            () => _showAllTopSongs = !_showAllTopSongs,
                          ),
                          icon: Icon(
                            _showAllTopSongs
                                ? LucideIcons.chevronUp
                                : LucideIcons.chevronDown,
                            size: 16,
                          ),
                          label: Text(
                            _showAllTopSongs
                                ? context.l10n.brwShowLess
                                : context.l10n.brwShowAllCount(
                                    bundle.topSongs.length,
                                  ),
                          ),
                        ),
                      ),
                    ),
                ],
                if (albums.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.spaceXl),
                  SectionHeader(
                    title: context.l10n.libraryAlbums,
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
                    title: context.l10n.detailSinglesAndEps,
                    trailing: Text(
                      '${singles.length}',
                      style: TextStyle(color: c.faint, fontSize: 12),
                    ),
                  ),
                  _HorizontalAlbums(albums: singles),
                ],
                if (bundle.info.similarArtists.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.spaceXl),
                  SectionHeader(title: context.l10n.detailSimilarArtists),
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
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                            onTap: sim.id.isNotEmpty
                                ? () => context.push(
                                      '/artist/${Uri.encodeComponent(sim.id)}',
                                    )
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
      },
    );
  }
}

class _HorizontalAlbums extends ConsumerWidget {
  const _HorizontalAlbums({required this.albums});

  final List<Album> albums;

  Future<void> _playAlbum(
    BuildContext context,
    WidgetRef ref,
    Album album,
  ) async {
    var tracks = album.songs;
    if (tracks.isEmpty) {
      try {
        final bundle = await ref.read(albumDetailProvider(album.id).future);
        tracks = bundle.album.songs;
      } catch (_) {
        return;
      }
      if (!context.mounted) return;
    }
    if (tracks.isNotEmpty) {
      await ref
          .read(playbackControllerProvider)
          .playTracks(tracks, startIndex: 0);
    }
  }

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
          onTap: () => context.push(
            '/album/${Uri.encodeComponent(albums[idx].id)}',
          ),
          onPlay: () => unawaited(_playAlbum(context, ref, albums[idx])),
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
  final TextEditingController _filterCtrl = TextEditingController();
  String _filterQuery = '';
  List<Track>? _optimisticEntries;
  bool _removing = false;
  bool _reordering = false;
  String? _loadedSmartPlaylistId;
  SmartPlaylist? _smartPlaylistMeta;
  final TrackSelectionController _selectionCtrl = TrackSelectionController(
    keyBuilder: (track, index) => '${track.id}#$index',
  );

  @override
  void didUpdateWidget(covariant PlaylistDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playlistId != widget.playlistId) {
      _filterCtrl.clear();
      _filterQuery = '';
      _optimisticEntries = null;
      _removing = false;
      _reordering = false;
      _loadedSmartPlaylistId = null;
      _smartPlaylistMeta = null;
      _selectionCtrl.clear();
    }
  }

  Future<void> _ensureSmartPlaylistMetaLoaded(String playlistId) async {
    if (_loadedSmartPlaylistId == playlistId) return;
    _loadedSmartPlaylistId = playlistId;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    try {
      final list = await client.getSmartPlaylists();
      if (!mounted || widget.playlistId != playlistId) return;
      final rawId = playlistId.startsWith('smart:')
          ? playlistId.substring('smart:'.length)
          : playlistId;
      SmartPlaylist? matched;
      for (final sp in list) {
        if (sp.id == rawId || 'smart:${sp.id}' == playlistId) {
          matched = sp;
          break;
        }
      }
      if (matched != null) {
        setState(() => _smartPlaylistMeta = matched);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _selectionCtrl.dispose();
    _filterCtrl.dispose();
    super.dispose();
  }

  Future<void> _bulkRemoveTracks(Playlist pl, List<int> indices) async {
    if (_removing || _reordering || indices.isEmpty) return;
    final current = List<Track>.from(_optimisticEntries ?? pl.entries);
    final sortedDesc = List<int>.from(indices)..sort((a, b) => b.compareTo(a));
    for (final idx in sortedDesc) {
      if (idx >= 0 && idx < current.length) {
        current.removeAt(idx);
      }
    }
    setState(() {
      _removing = true;
      _optimisticEntries = current;
    });
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() {
        _removing = false;
        _optimisticEntries = null;
      });
      return;
    }
    try {
      await client.updatePlaylist(
        playlistId: pl.id,
        songIndexesToRemove: sortedDesc,
      );
      if (!mounted) return;
      _selectionCtrl.clear();
      invalidatePlaylistCaches(ref, playlistId: pl.id);
      try {
        await ref.read(playlistDetailProvider(pl.id).future);
      } catch (_) {}
      if (mounted && widget.playlistId == pl.id) {
        setState(() {
          _optimisticEntries = null;
          _removing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.brwRemovedTracksFromPlaylist(sortedDesc.length),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted || widget.playlistId != pl.id) return;
      setState(() {
        _optimisticEntries = null;
        _removing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwFailedRemoveTracks(e.toString())),
        ),
      );
    }
  }

  Future<void> _undoRemoveTrack(
    Playlist pl,
    List<Track> previous,
    int currentLength,
    Track removed,
  ) async {
    if (!mounted || _removing || _reordering) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    setState(() {
      _reordering = true;
      _optimisticEntries = List<Track>.from(previous);
    });
    try {
      await client.updatePlaylist(
        playlistId: pl.id,
        songIndexesToRemove: List<int>.generate(currentLength, (i) => i),
        songIdsToAdd: [for (final t in previous) t.id],
      );
      if (!mounted) return;
      invalidatePlaylistCaches(ref, playlistId: pl.id);
      try {
        await ref.read(playlistDetailProvider(pl.id).future);
      } catch (_) {}
      if (mounted && widget.playlistId == pl.id) {
        setState(() {
          _optimisticEntries = null;
          _reordering = false;
        });
      }
    } catch (e) {
      if (!mounted || widget.playlistId != pl.id) return;
      setState(() {
        _optimisticEntries = null;
        _reordering = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.brwFailedRestoreTrack(removed.title, e.toString()),
          ),
        ),
      );
    }
  }

  Future<void> _removeTrackAt(Playlist pl, int index) async {
    if (_removing || _reordering) return;
    final current = List<Track>.from(_optimisticEntries ?? pl.entries);
    if (index < 0 || index >= current.length) return;
    final removed = current[index];
    final previous = List<Track>.from(current);
    current.removeAt(index);
    setState(() {
      _removing = true;
      _optimisticEntries = current;
    });

    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() {
        _removing = false;
        _optimisticEntries = null;
      });
      return;
    }

    try {
      await client.updatePlaylist(
        playlistId: pl.id,
        songIndexesToRemove: [index],
      );
      if (!mounted) return;
      invalidatePlaylistCaches(ref, playlistId: pl.id);
      try {
        await ref.read(playlistDetailProvider(pl.id).future);
      } catch (_) {}
      if (mounted && widget.playlistId == pl.id) {
        setState(() {
          _optimisticEntries = null;
          _removing = false;
        });
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.brwRemovedTrackFromPlaylist(removed.title),
            ),
            action: SnackBarAction(
              label: context.l10n.detailUndo,
              onPressed: () => unawaited(
                _undoRemoveTrack(pl, previous, current.length, removed),
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted || widget.playlistId != pl.id) return;
      setState(() {
        _optimisticEntries = null;
        _removing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.brwFailedRemoveTrack(removed.title, e.toString()),
          ),
        ),
      );
    }
  }

  Future<void> _reorderTrack(Playlist pl, int oldIndex, int newIndex) async {
    if (_removing || _reordering) return;
    final current = List<Track>.from(_optimisticEntries ?? pl.entries);
    if (oldIndex < 0 ||
        oldIndex >= current.length ||
        newIndex < 0 ||
        newIndex >= current.length ||
        oldIndex == newIndex) {
      return;
    }
    final prevLen = current.length;
    final moved = current.removeAt(oldIndex);
    current.insert(newIndex, moved);
    setState(() {
      _reordering = true;
      _optimisticEntries = current;
    });

    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() {
        _reordering = false;
        _optimisticEntries = null;
      });
      return;
    }

    try {
      await client.updatePlaylist(
        playlistId: pl.id,
        songIndexesToRemove: List<int>.generate(prevLen, (i) => i),
        songIdsToAdd: [for (final t in current) t.id],
      );
      if (!mounted) return;
      invalidatePlaylistCaches(ref, playlistId: pl.id);
      try {
        await ref.read(playlistDetailProvider(pl.id).future);
      } catch (_) {}
      if (mounted && widget.playlistId == pl.id) {
        setState(() {
          _optimisticEntries = null;
          _reordering = false;
        });
      }
    } catch (e) {
      if (!mounted || widget.playlistId != pl.id) return;
      setState(() {
        _optimisticEntries = null;
        _reordering = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwFailedReorderPlaylist(e.toString())),
        ),
      );
    }
  }

  Future<void> _exportLocalPlaylistM3u8(Playlist pl) async {
    final client = ref.read(subsonicClientProvider);
    if (client is! LocalLibraryClient) return;
    try {
      final m3uText = await client.exportPlaylistAsM3u8(pl.id);
      if (!mounted) return;
      final sanitized = pl.name
          .trim()
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]+'), '_')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final filename = '${sanitized.isEmpty ? 'playlist' : sanitized}.m3u8';
      final bytes = Uint8List.fromList(utf8.encode(m3uText));
      final isDesktop =
          !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.linux ||
              defaultTargetPlatform == TargetPlatform.windows ||
              defaultTargetPlatform == TargetPlatform.macOS);
      final isMobile =
          !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);

      if (isDesktop) {
        final loc = await getSaveLocation(
          suggestedName: filename,
          acceptedTypeGroups: [
            XTypeGroup(
              label: context.l10n.brwM3u8PlaylistsFileType,
              extensions: const ['m3u8', 'm3u'],
            ),
          ],
        );
        if (loc == null) return;
        await XFile.fromData(
          bytes,
          name: filename,
          mimeType: 'audio/x-mpegurl',
        ).saveTo(loc.path);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.l10n.brwExportedFileToPath(filename, loc.path),
              ),
            ),
          );
        }
        return;
      }

      if (isMobile) {
        final tempDir = await getTemporaryDirectory();
        final savePath = '${tempDir.path}/$filename';
        await XFile.fromData(
          bytes,
          name: filename,
          mimeType: 'audio/x-mpegurl',
        ).saveTo(savePath);
        if (!mounted) return;
        Rect? shareOrigin;
        final box = context.findRenderObject() as RenderBox?;
        if (box != null && box.hasSize) {
          shareOrigin = box.localToGlobal(Offset.zero) & box.size;
        }
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(savePath, mimeType: 'audio/x-mpegurl')],
            subject: pl.name,
            sharePositionOrigin: shareOrigin,
          ),
        );
        return;
      }

      await Clipboard.setData(ClipboardData(text: m3uText));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.brwCopiedM3u8ToClipboard(pl.name),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.brwFailedExportM3u8(e.toString()))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final client = ref.watch(subsonicClientProvider);
    final plAsync = ref.watch(playlistDetailProvider(widget.playlistId));
    final mediaSize = MediaQuery.sizeOf(context);
    final layout = AppLayoutClass.fromWidth(mediaSize.width);

    return plAsync.when(
      loading: () => const SkeletonTrackList(),
      error: (e, _) => NetworkErrorView(
        message: e.toString(),
        onRetry: () => ref.invalidate(playlistDetailProvider(widget.playlistId)),
        onBrowseDownloads: () => context.go('/downloads'),
      ),
      data: (pl) {
        final entries = _optimisticEntries ?? pl.entries;
        final coverId = pl.displayCoverArt;
        if (_lastCoverKey != coverId) {
          _lastCoverKey = coverId;
          syncDetailAmbience(
            ref,
            srv,
            coverId,
            () => mounted,
            context: context,
          );
        }
        final fallbackCoverIds = <String>[];
        final seenCovers = <String>{};
        for (final t in entries) {
          final id = trackCoverId(t);
          if (id.isNotEmpty && seenCovers.add(id)) {
            fallbackCoverIds.add(id);
            if (fallbackCoverIds.length >= 4) break;
          }
        }
        final count = _optimisticEntries != null
            ? entries.length
            : (entries.isNotEmpty ? entries.length : pl.songCount);
        final totalSecs = _optimisticEntries != null || pl.duration <= 0
            ? entries.fold<int>(0, (acc, t) => acc + t.duration)
            : pl.duration;
        final durLabel = formatTotalDuration(totalSecs);

        final isPlaylistSaved = ref.watch(
          downloadsProvider.select(
            (dlState) =>
                dlState.playlists.any((p) => p.id == pl.id) ||
                (entries.isNotEmpty &&
                    entries.every((t) => dlState.isTrackDownloaded(t.id))),
          ),
        );
        final onDownloadPlaylist =
            (DownloadStorage.isSupported && entries.isNotEmpty)
            ? () async {
                final dm = ref.read(downloadManagerProvider);
                if (isPlaylistSaved) {
                  final confirmed = await _confirmRemoveContainerDownload(
                    context,
                    isPlaylist: true,
                    title: pl.name,
                  );
                  if (!confirmed || !mounted) return;
                  await dm.removeContainerDownload('playlist', pl.id);
                } else {
                  await dm.enqueuePlaylist(pl, entries);
                }
              }
            : null;

        final q = _filterQuery.trim().toLowerCase();
        final visibleIndexes = <int>[
          for (var i = 0; i < entries.length; i++)
            if (q.isEmpty ||
                entries[i].title.toLowerCase().contains(q) ||
                entries[i].formattedArtist.toLowerCase().contains(q) ||
                entries[i].album.toLowerCase().contains(q))
              i,
        ];
        final isSmartPlaylist = pl.id.startsWith('smart:');
        if (isSmartPlaylist && _loadedSmartPlaylistId != pl.id) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_ensureSmartPlaylistMetaLoaded(pl.id));
          });
        }
        final smartRuleSummary = isSmartPlaylist && _smartPlaylistMeta != null
            ? summarizeSmartPlaylistRules(
                _smartPlaylistMeta!.rules,
                l10n: context.l10n,
              )
            : '';
        final canReorder =
            !isSmartPlaylist &&
            _filterQuery.trim().isEmpty &&
            entries.length >= 2;
        final busy = _removing || _reordering;
        final isTouchLayout = !layout.isDesktopShell;

        final isLocal = srv?.isLocal == true;
        final canExportLocalM3u8 = isLocal && client is LocalLibraryClient;

        Widget buildActionPills({bool centered = false}) => ActionPills(
          centered: centered,
          onPlay: entries.isNotEmpty
              ? () => ref
                  .read(playbackControllerProvider)
                  .playTracks(entries, startIndex: 0)
              : null,
          onShuffle: entries.isNotEmpty
              ? () => ref
                  .read(playbackControllerProvider)
                  .playTracks(
                    entries,
                    shuffle: true,
                    pickRandomStart: true,
                  )
              : null,
          onDownload: isLocal ? null : onDownloadPlaylist,
          isDownloaded: isPlaylistSaved,
          onRadio: entries.isNotEmpty
              ? () => unawaited(
                  ref
                      .read(playbackControllerProvider)
                      .startRadio(
                        entries.first,
                        fallbackPool: entries,
                      ),
                )
              : null,
          onShare: (!isLocal && entries.isNotEmpty)
              ? () => showCreateShareDialog(
                    context,
                    ref,
                    itemIds: [for (final t in entries) t.id],
                    itemLabel: pl.name,
                    kind: ShareKind.playlist,
                  )
              : null,
          onAddTracks: isSmartPlaylist
              ? null
              : () => unawaited(
                  showAddTracksToPlaylistDialog(context, ref, pl),
                ),
          onExportM3U8: srv?.isOnzoku == true
              ? () => unawaited(exportPlaylistM3U8Action(context, ref, pl))
              : (canExportLocalM3u8
                    ? () => unawaited(_exportLocalPlaylistM3u8(pl))
                    : null),
          onEdit: () async {
            await editPlaylistOrSmart(context, ref, pl);
            if (mounted && isSmartPlaylist) {
              setState(() {
                _loadedSmartPlaylistId = null;
              });
              unawaited(_ensureSmartPlaylistMetaLoaded(pl.id));
            }
          },
          onRemoveDuplicates: (!isSmartPlaylist && entries.length >= 2)
              ? () => unawaited(
                  removePlaylistDuplicatesAction(context, ref, pl, entries),
                )
              : null,
          onSortOrder: (!isSmartPlaylist && entries.length >= 2)
              ? () => unawaited(
                  showSortPlaylistDialog(context, ref, pl, entries),
                )
              : null,
          onClone: !isSmartPlaylist
              ? () => unawaited(
                  showClonePlaylistDialog(context, ref, pl, entries),
                )
              : null,
          onDelete: () async {
            final deleted = await deletePlaylistOrSmart(
              context,
              ref,
              pl,
            );
            if (deleted && context.mounted) {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/library?tab=playlists');
              }
            }
          },
        );

        final seenCounts = <String, int>{};
        final rowKeys = canReorder
            ? <Key>[
                for (final track in entries)
                  ValueKey(
                    '${track.id}#${seenCounts.update(track.id, (v) => v + 1, ifAbsent: () => 0)}',
                  ),
              ]
            : const <Key>[];

        Widget buildTracksHeader() => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (entries.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.spaceXs),
                child: Row(
                  children: [
                    Expanded(
                      child: _DetailTrackFilterBar(
                        controller: _filterCtrl,
                        hintText: context.l10n.detailFilterPlaylist,
                        onChanged: (v) => setState(() => _filterQuery = v),
                        onClear: () {
                          _filterCtrl.clear();
                          setState(() => _filterQuery = '');
                        },
                        totalCount: entries.length,
                        filteredCount: visibleIndexes.length,
                      ),
                    ),
                    const SizedBox(width: 8),
                    BulkSelectToggleButton(
                      controller: _selectionCtrl,
                      compact: true,
                    ),
                  ],
                ),
              ),
            if (!isTouchLayout)
              Padding(
                padding: EdgeInsets.only(
                  left: canReorder ? 23 : 0,
                  right: 32,
                ),
                child: const TrackTableHeader(),
              ),
          ],
        );

        Widget buildEmptyState() => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXl),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.l10n.detailPlaylistEmpty,
                  style: TextStyle(color: c.dim),
                ),
                if (!isSmartPlaylist) ...[
                  const SizedBox(height: AppTokens.spaceMd),
                  FilledButton.icon(
                    onPressed: () => unawaited(
                      showAddTracksToPlaylistDialog(context, ref, pl),
                    ),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: Text(context.l10n.detailAddTracks),
                  ),
                ],
              ],
            ),
          ),
        );

        Widget buildNoMatchState() => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXl),
          child: Center(
            child: Text(
              context.l10n.brwNoTracksMatch(_filterQuery),
              style: TextStyle(color: c.dim),
            ),
          ),
        );

        Widget buildReorderableRow(
          BuildContext context,
          int i,
          bool showDurationOnCompact,
        ) {
          final track = entries[i];
          final rowKey = rowKeys[i];
          if (isTouchLayout) {
            return _CompactPlaylistTrackRow(
              key: rowKey,
              track: track,
              trackList: entries,
              listIndex: i,
              busy: busy,
              showDuration: showDurationOnCompact,
              selectionController: _selectionCtrl,
              dragHandle: ReorderableDragStartListener(
                index: i,
                enabled: !busy,
                child: SizedBox(
                  width: 36,
                  height: 48,
                  child: ColoredBox(
                    color: Colors.transparent,
                    child: Center(
                      child: Icon(
                        LucideIcons.gripVertical,
                        size: 18,
                        color: busy
                            ? c.faint.withValues(alpha: 0.4)
                            : c.faint,
                      ),
                    ),
                  ),
                ),
              ),
              onRemove: isSmartPlaylist
                  ? null
                  : () => unawaited(_removeTrackAt(pl, i)),
            );
          }
          return Row(
            key: rowKey,
            children: [
              ReorderableDragStartListener(
                index: i,
                enabled: !busy,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                  child: Icon(
                    LucideIcons.gripVertical,
                    size: 15,
                    color: busy
                        ? c.faint.withValues(alpha: 0.4)
                        : c.faint,
                  ),
                ),
              ),
              Expanded(
                child: SelectableTrackRow(
                  controller: _selectionCtrl,
                  track: track,
                  trackList: entries,
                  listIndex: i,
                  displayIndex: i + 1,
                  showCover: true,
                  includeAlbumAction: true,
                ),
              ),
              IconButton(
                tooltip: context.l10n.actionRemoveFromPlaylist,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 32,
                ),
                onPressed: busy
                    ? null
                    : () => unawaited(_removeTrackAt(pl, i)),
                icon: Icon(
                  LucideIcons.x,
                  size: 15,
                  color: c.faint,
                ),
              ),
            ],
          );
        }

        Widget buildStaticRow(
          BuildContext context,
          int visibleIdx,
          bool showDurationOnCompact,
        ) {
          final i = visibleIndexes[visibleIdx];
          if (isTouchLayout) {
            return _CompactPlaylistTrackRow(
              track: entries[i],
              trackList: entries,
              listIndex: i,
              busy: busy,
              showDuration: showDurationOnCompact,
              selectionController: _selectionCtrl,
              onRemove: isSmartPlaylist
                  ? null
                  : () => unawaited(_removeTrackAt(pl, i)),
            );
          }
          return Row(
            children: [
              Expanded(
                child: SelectableTrackRow(
                  controller: _selectionCtrl,
                  track: entries[i],
                  trackList: entries,
                  listIndex: i,
                  displayIndex: i + 1,
                  showCover: true,
                  includeAlbumAction: true,
                ),
              ),
              if (!isSmartPlaylist)
                IconButton(
                  tooltip: context.l10n.actionRemoveFromPlaylist,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: busy
                      ? null
                      : () => unawaited(_removeTrackAt(pl, i)),
                  icon: Icon(
                    LucideIcons.x,
                    size: 15,
                    color: c.faint,
                  ),
                ),
            ],
          );
        }

        return Stack(
          children: [
            LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : mediaSize.width;
            final height = constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : mediaSize.height;
            final isWide =
                width >= AppLayoutClass.mediumMax && width >= height;
            final showDurationOnCompact = width >= 380;

            if (isWide) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.spaceXl,
                  AppTokens.spaceXl,
                  AppTokens.spaceXl,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (layout.isDesktopShell) const _DesktopBackStrip(),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: (width * 0.23).clamp(236.0, 296.0),
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.only(
                                bottom: AppTokens.spaceXl,
                              ),
                              child: Column(
                                children: [
                                  PlaylistCoverArt(
                                    playlist: pl,
                                    size: (width * 0.16).clamp(172.0, 224.0),
                                    borderRadius: AppTokens.radiusLg,
                                    fallbackCoverIds: fallbackCoverIds,
                                  ),
                                  const SizedBox(height: AppTokens.spaceMd),
                                  Text(
                                    pl.name,
                                    textAlign: TextAlign.center,
                                    style:
                                        Theme.of(context).textTheme.titleLarge,
                                  ),
                                  if (pl.comment.isNotEmpty) ...[
                                    const SizedBox(height: 5),
                                    Text(
                                      pl.comment,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: c.dim,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      if (pl.owner.isNotEmpty)
                                        _MetaPill(
                                          label: context.l10n.brwByOwner(
                                            pl.owner,
                                          ),
                                          icon: LucideIcons.user,
                                        ),
                                      _MetaPill(
                                        label: pl.public
                                            ? context.l10n.brwPublicLabel
                                            : context.l10n.uploadPrivate,
                                        icon: pl.public
                                            ? LucideIcons.globe
                                            : LucideIcons.lock,
                                      ),
                                      if (isSmartPlaylist)
                                        _MetaPill(
                                          label: context.l10n.brwSmartBadge,
                                          icon: LucideIcons.sparkles,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    [
                                      context.l10n.trackCountLabel(count),
                                      if (durLabel.isNotEmpty) durLabel,
                                    ].join(' · '),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: c.faint,
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (smartRuleSummary.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.elevated.withValues(alpha: 0.7),
                                        borderRadius: BorderRadius.circular(
                                          AppTokens.radiusMd,
                                        ),
                                        border: Border.all(color: c.line),
                                      ),
                                      child: Text(
                                        smartRuleSummary,
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: c.dim,
                                          fontSize: 11.5,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: AppTokens.spaceMd),
                                  buildActionPills(centered: true),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: AppTokens.spaceXl),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                buildTracksHeader(),
                                Expanded(
                                  child: entries.isEmpty
                                      ? buildEmptyState()
                                      : (visibleIndexes.isEmpty && q.isNotEmpty)
                                      ? buildNoMatchState()
                                      : canReorder
                                      ? ReorderableListView.builder(
                                          buildDefaultDragHandles: false,
                                          padding: const EdgeInsets.only(
                                            bottom: AppTokens.spaceXl,
                                          ),
                                          itemCount: entries.length,
                                          onReorderStart: (_) =>
                                              AppHaptics.medium(),
                                          onReorderEnd: (_) =>
                                              AppHaptics.light(),
                                          onReorderItem: (oldIndex, newIndex) =>
                                              unawaited(
                                                _reorderTrack(
                                                  pl,
                                                  oldIndex,
                                                  newIndex,
                                                ),
                                              ),
                                          itemBuilder: (context, i) =>
                                              buildReorderableRow(
                                                context,
                                                i,
                                                showDurationOnCompact,
                                              ),
                                        )
                                      : ListView.builder(
                                          padding: const EdgeInsets.only(
                                            bottom: AppTokens.spaceXl,
                                          ),
                                          itemCount: visibleIndexes.length,
                                          itemBuilder: (context, idx) =>
                                              buildStaticRow(
                                                context,
                                                idx,
                                                showDurationOnCompact,
                                              ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            final heroCoverSize = width >= 420 ? 116.0 : 96.0;
            final compactPad =
                width < 380 ? AppTokens.spaceMd : AppTokens.spaceLg;
            final heroMetaPills = <Widget>[
              if (pl.owner.isNotEmpty)
                _MetaPill(
                  label: context.l10n.brwByOwner(pl.owner),
                  icon: LucideIcons.user,
                ),
              _MetaPill(
                label: pl.public
                    ? context.l10n.brwPublicLabel
                    : context.l10n.uploadPrivate,
                icon: pl.public ? LucideIcons.globe : LucideIcons.lock,
              ),
              if (isSmartPlaylist)
                _MetaPill(
                  label: context.l10n.brwSmartBadge,
                  icon: LucideIcons.sparkles,
                ),
              _MetaPill(
                label: context.l10n.trackCountLabel(count),
                icon: LucideIcons.music,
              ),
              if (durLabel.isNotEmpty)
                _MetaPill(label: durLabel, icon: LucideIcons.clock),
            ];

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    compactPad,
                    compactPad,
                    compactPad,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (layout.isDesktopShell) const _DesktopBackStrip(),
                        _DetailHeroBanner(
                          artwork: PlaylistCoverArt(
                            playlist: pl,
                            size: heroCoverSize,
                            borderRadius: AppTokens.radiusLg,
                            fallbackCoverIds: fallbackCoverIds,
                          ),
                          title: pl.name,
                          subtitle: pl.comment.isNotEmpty
                              ? Text(
                                  pl.comment,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: c.dim, fontSize: 12.5),
                                )
                              : null,
                          metaPills: heroMetaPills,
                          footer: smartRuleSummary.isNotEmpty
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.bg.withValues(alpha: 0.42),
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusMd,
                                    ),
                                    border: Border.all(
                                      color: c.line.withValues(alpha: 0.8),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 1),
                                        child: Icon(
                                          LucideIcons.sparkles,
                                          size: 13,
                                          color: c.accent,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          smartRuleSummary,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: c.dim,
                                            fontSize: 11.5,
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : null,
                          actions: buildActionPills(),
                        ),
                        const SizedBox(height: AppTokens.spaceLg),
                        buildTracksHeader(),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    compactPad,
                    0,
                    compactPad,
                    compactPad,
                  ),
                  sliver: entries.isEmpty
                      ? SliverToBoxAdapter(child: buildEmptyState())
                      : (visibleIndexes.isEmpty && q.isNotEmpty)
                      ? SliverToBoxAdapter(child: buildNoMatchState())
                      : canReorder
                      ? SliverReorderableList(
                          itemCount: entries.length,
                          onReorderStart: (_) => AppHaptics.medium(),
                          onReorderEnd: (_) => AppHaptics.light(),
                          onReorderItem: (oldIndex, newIndex) =>
                              unawaited(_reorderTrack(pl, oldIndex, newIndex)),
                          itemBuilder: (context, i) => buildReorderableRow(
                            context,
                            i,
                            showDurationOnCompact,
                          ),
                        )
                      : SliverList.builder(
                          itemCount: visibleIndexes.length,
                          itemBuilder: (context, idx) => buildStaticRow(
                            context,
                            idx,
                            showDurationOnCompact,
                          ),
                        ),
                ),
              ],
            );
          },
        ),
        BulkTrackActionBar(
          controller: _selectionCtrl,
          tracks: entries,
          onRemoveFromPlaylist: isSmartPlaylist
              ? null
              : (_, indices) => _bulkRemoveTracks(pl, indices),
        ),
      ],
    );
      },
    );
  }
}

/// Compact mobile playlist row that omits `displayIndex`, hides duration below
/// 380px, and folds Remove into the overflow menu so titles keep >= 130px even
/// on 320px viewports.
class _CompactPlaylistTrackRow extends ConsumerWidget {
  const _CompactPlaylistTrackRow({
    super.key,
    required this.track,
    required this.trackList,
    required this.listIndex,
    required this.busy,
    required this.showDuration,
    this.onRemove,
    this.selectionController,
    this.dragHandle,
  });

  final Track track;
  final List<Track> trackList;
  final int listIndex;
  final bool busy;
  final bool showDuration;
  final VoidCallback? onRemove;
  final TrackSelectionController? selectionController;
  final Widget? dragHandle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isActive = ref.watch(
      playbackProvider.select((s) => s.currentTrack?.id == track.id),
    );
    final isPlaying = ref.watch(
      playbackProvider.select(
        (s) => s.currentTrack?.id == track.id && s.playing,
      ),
    );
    final ctrl = ref.read(playbackControllerProvider);
    final coverId = trackCoverId(track);
    final subtitle = [
      if (track.formattedArtist.isNotEmpty) track.formattedArtist,
      if (track.album.isNotEmpty) track.album,
    ].join(' · ');

    Future<void> openTrackMenu(Offset globalPos) => showTrackContextMenuAt(
      context: context,
      ref: ref,
      track: track,
      globalPos: globalPos,
      trackList: trackList,
      listIndex: listIndex,
      includeAlbumAction: true,
    );

    Widget buildRow(bool inSelectionMode, bool selected) {
      return GestureDetector(
        onSecondaryTapDown: (d) => openTrackMenu(d.globalPosition),
        onLongPress: selectionController != null
            ? () {
                AppHaptics.medium();
                final mods = readSelectionModifiers();
                selectionController!.handlePrimaryTap(
                  trackList,
                  listIndex,
                  shiftPressed: mods.shift,
                );
              }
            : null,
        onLongPressStart: selectionController == null
            ? (d) => openTrackMenu(d.globalPosition)
            : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          onTap: () {
            final mods = readSelectionModifiers();
            if (selectionController != null &&
                (inSelectionMode || mods.shift || mods.toggle)) {
              AppHaptics.selection();
              selectionController!.handlePrimaryTap(
                trackList,
                listIndex,
                shiftPressed: mods.shift,
              );
              return;
            }
            AppHaptics.light();
            if (isActive) {
              unawaited(ctrl.togglePlayPause());
            } else {
              unawaited(ctrl.playTracks(trackList, startIndex: listIndex));
            }
          },
          child: Container(
            decoration: selected
                ? BoxDecoration(
                    color: c.accent.withValues(alpha: 0.12),
                    border: Border.all(color: c.accent.withValues(alpha: 0.45)),
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  )
                : isActive
                ? BoxDecoration(
                    color: Color.alphaBlend(
                      c.accent.withValues(alpha: 0.14),
                      c.elevated.withValues(alpha: 0.80),
                    ),
                    border: Border.all(color: c.accent.withValues(alpha: 0.35)),
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  )
                : null,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              children: [
                if (inSelectionMode && selectionController != null)
                  Checkbox(
                    value: selected,
                    visualDensity: VisualDensity.compact,
                    onChanged: (_) {
                      final mods = readSelectionModifiers();
                      selectionController!.handlePrimaryTap(
                        trackList,
                        listIndex,
                        shiftPressed: mods.shift,
                      );
                    },
                  )
                else
                  ?dragHandle,
              SizedBox(
                width: 44,
                height: 44,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CoverArtView(
                      coverIdOrUrl: coverId,
                      size: 44,
                      radius: 7,
                    ),
                    if (isActive)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Center(
                          child: PlayingIndicator(
                            isPlaying: isPlaying,
                            color: c.accent,
                            size: 14,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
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
                              fontSize: 14,
                              fontWeight: isActive
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (track.isExplicit) ...[
                          const SizedBox(width: 5),
                          const ExplicitBadge(compact: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text.withValues(alpha: isActive ? 0.78 : 0.68),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (showDuration) ...[
                const SizedBox(width: 6),
                Text(
                  track.formattedDuration,
                  style: TextStyle(
                    color: c.text.withValues(alpha: isActive ? 0.84 : 0.68),
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              Builder(
                builder: (btnCtx) => SizedBox(
                  width: 44,
                  height: 48,
                  child: PopupMenuButton<String>(
                    tooltip: context.l10n.detailTrackOptions,
                    padding: EdgeInsets.zero,
                    color: c.elevated,
                    icon: Icon(
                      LucideIcons.ellipsisVertical,
                      size: 17,
                      color: c.text.withValues(alpha: isActive ? 0.84 : 0.72),
                    ),
                    onSelected: (value) {
                      switch (value) {
                        case 'next':
                          unawaited(ctrl.playNext([track]));
                        case 'queue':
                          unawaited(ctrl.addToQueue([track]));
                        case 'more':
                          final box = btnCtx.findRenderObject() as RenderBox?;
                          final pos = box != null
                              ? box.localToGlobal(box.size.center(Offset.zero))
                              : Offset.zero;
                          unawaited(openTrackMenu(pos));
                        case 'remove':
                          if (!busy) onRemove?.call();
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'next',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.listStart, size: 16, color: c.dim),
                            Text(context.l10n.actionPlayNext),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'queue',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.listPlus, size: 16, color: c.dim),
                            Text(context.l10n.actionAddToQueue),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'more',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: [
                            Icon(LucideIcons.ellipsis, size: 16, color: c.dim),
                            Text(context.l10n.detailMoreOptions),
                          ],
                        ),
                      ),
                      if (onRemove != null)
                        PopupMenuItem(
                          value: 'remove',
                          enabled: !busy,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 10,
                            children: [
                              Icon(LucideIcons.trash2, size: 16, color: c.err),
                              Text(
                                context.l10n.actionRemoveFromPlaylist,
                                style: TextStyle(color: c.err),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    }

    if (selectionController == null) {
      return buildRow(false, false);
    }
    return ListenableBuilder(
      listenable: selectionController!,
      builder: (context, _) => buildRow(
        selectionController!.isActive,
        selectionController!.isSelected(track, listIndex),
      ),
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
    final mediaWidth = MediaQuery.sizeOf(context).width;
    final layout = AppLayoutClass.fromWidth(mediaWidth);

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
        return const SkeletonTrackList();
      }
      return NetworkErrorView(
        message: context.l10n.brwQuickPickNotAvailable(widget.pickId),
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
      syncDetailAmbience(
        ref,
        srv,
        heroCover,
        () => mounted,
        context: context,
      );
    }
    final totalSecs = tracks.fold<int>(0, (acc, t) => acc + t.duration);
    final durLabel = formatTotalDuration(totalSecs);
    final pickActions = ActionPills(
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
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : mediaWidth;
        final isWide = width >= AppLayoutClass.compactMax;
        final heroCoverSize = width >= 420 ? 116.0 : 96.0;

        return ListView(
          padding: EdgeInsets.all(
            isWide ? AppTokens.spaceXl : AppTokens.spaceLg,
          ),
          children: [
            if (layout.isDesktopShell) const _DesktopBackStrip(),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _QuickPickDetailCollage(
                    coverIds: pick.collageCoverIds,
                    size: 160,
                  ),
                  const SizedBox(width: AppTokens.spaceXl),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.brwQuickPickInstantMixBadge,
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
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          pick.subtitle,
                          style: TextStyle(color: c.dim, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            context.l10n.brwTracksCountPlain(tracks.length),
                            if (durLabel.isNotEmpty) durLabel,
                          ].join(' · '),
                          style: TextStyle(color: c.faint, fontSize: 11.5),
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        pickActions,
                      ],
                    ),
                  ),
                ],
              )
            else
              _DetailHeroBanner(
                artwork: _QuickPickDetailCollage(
                  coverIds: pick.collageCoverIds,
                  size: heroCoverSize,
                ),
                title: pick.title,
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.brwQuickPickInstantMixBadge,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: c.accent,
                      ),
                    ),
                    if (pick.subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        pick.subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.dim, fontSize: 12.5),
                      ),
                    ],
                  ],
                ),
                metaPills: [
                  _MetaPill(
                    label: context.l10n.trackCountLabel(tracks.length),
                    icon: LucideIcons.music,
                  ),
                  if (durLabel.isNotEmpty)
                    _MetaPill(label: durLabel, icon: LucideIcons.clock),
                ],
                actions: pickActions,
              ),
            SizedBox(height: isWide ? AppTokens.spaceXl : AppTokens.spaceLg),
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
      },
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
