import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../player/player_widgets.dart';
import '../stats/listening_history_screen.dart' show formatRelativeTimestamp;

/// Formats a millisecond bookmark position as `MM:SS` (or `H:MM:SS` if >= 1h).
String formatBookmarkPosition(int positionMs) {
  final clampedSec = positionMs < 0 ? 0 : (positionMs ~/ 1000);
  final h = clampedSec ~/ 3600;
  final m = (clampedSec % 3600) ~/ 60;
  final s = clampedSec % 60;
  final mm = m < 10 && h > 0 ? '0$m' : '$m';
  final ss = s < 10 ? '0$s' : '$s';
  if (h > 0) return '$h:$mm:$ss';
  return '$mm:$ss';
}

/// Prompts the user for an optional note and saves a Subsonic bookmark for
/// [track] at [position] via `createBookmark.view`.
Future<bool> showSaveBookmarkDialog(
  BuildContext context,
  WidgetRef ref, {
  required Track track,
  required Duration position,
}) async {
  final client = ref.read(subsonicClientProvider);
  if (client == null || track.id.isEmpty || track.id.startsWith('radio:')) {
    return false;
  }

  final posMs = position.inMilliseconds < 0 ? 0 : position.inMilliseconds;
  final posBadge = formatBookmarkPosition(posMs);

  final comment = await showDialog<String>(
    context: context,
    builder: (_) => _SaveBookmarkDialog(track: track, posBadge: posBadge),
  );
  if (comment == null) return false;

  try {
    await client.createBookmark(
      track.id,
      posMs,
      comment: comment.isNotEmpty ? comment : null,
    );
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscBookmarkSavedAt(posBadge))),
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscCouldNotSaveBookmark('$e'))),
      );
    }
    return false;
  }
}

/// Bookmarks screen (`/bookmarks`) backed by `getBookmarks.view`.
class BookmarksScreen extends ConsumerStatefulWidget {
  const BookmarksScreen({super.key});

  @override
  ConsumerState<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends ConsumerState<BookmarksScreen> {
  List<Bookmark> _bookmarks = const [];
  bool _loading = true;
  String? _error;
  bool _noActiveServer = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = null;
          _noActiveServer = true;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _noActiveServer = false;
    });
    try {
      final list = await client.getBookmarks();
      if (!mounted) return;
      setState(() {
        _bookmarks = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _playBookmark(Bookmark bookmark) async {
    final playback = ref.read(playbackControllerProvider);
    await playback.playTrack(bookmark.entry);
    if (bookmark.position > 0) {
      await playback.seek(Duration(milliseconds: bookmark.position));
    }
  }

  Future<void> _deleteBookmark(Bookmark bookmark) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    try {
      await client.deleteBookmark(bookmark.entry.id);
      if (!mounted) return;
      setState(() {
        _bookmarks = _bookmarks
            .where((b) => b.entry.id != bookmark.entry.id)
            .toList(growable: false);
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.miscRemovedBookmarkFor(bookmark.entry.title),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.l10n.miscCouldNotDeleteBookmark('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final effectiveError =
        _error ?? (_noActiveServer ? l10n.miscNoActiveServerConnected : null);
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final hPad = isWide ? AppTokens.spaceXl : AppTokens.spaceMd;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.symmetric(
          horizontal: hPad,
          vertical: AppTokens.spaceLg,
        ),
        children: [
          Row(
            children: [
              if (GoRouter.maybeOf(context)?.canPop() ?? false) ...[
                IconButton(
                  tooltip: l10n.commonBack,
                  onPressed: () => context.pop(),
                  icon: const Icon(LucideIcons.chevronLeft, size: 22),
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.paletteBookmarks,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.miscBookmarksSubtitle,
                      style: TextStyle(color: c.dim, fontSize: 13),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.miscRefreshBookmarks,
                onPressed: _loading ? null : () => unawaited(_load()),
                icon: const Icon(LucideIcons.refreshCw, size: 18),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (effectiveError != null)
            NetworkErrorView(
              message: effectiveError,
              onRetry: () => unawaited(_load()),
              onBrowseDownloads: () => context.go('/downloads'),
            )
          else if (_bookmarks.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppTokens.spaceXl),
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: c.line),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.bookmark, size: 36, color: c.dim),
                  const SizedBox(height: AppTokens.spaceMd),
                  Text(
                    l10n.miscNoBookmarksYet,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.miscNoBookmarksHint,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                ],
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: c.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < _bookmarks.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: c.line),
                    _BookmarkTile(
                      bookmark: _bookmarks[i],
                      onTap: () => unawaited(_playBookmark(_bookmarks[i])),
                      onDelete: () => unawaited(_deleteBookmark(_bookmarks[i])),
                      onContextMenu: (pos) => unawaited(
                        showTrackContextMenuAt(
                          context: context,
                          ref: ref,
                          track: _bookmarks[i].entry,
                          globalPos: pos,
                          trackList: [for (final b in _bookmarks) b.entry],
                          listIndex: i,
                          includeAlbumAction: true,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: AppTokens.space2xl),
        ],
      ),
    );
  }
}

class _BookmarkTile extends StatelessWidget {
  const _BookmarkTile({
    required this.bookmark,
    required this.onTap,
    required this.onDelete,
    required this.onContextMenu,
  });

  final Bookmark bookmark;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final ValueChanged<Offset> onContextMenu;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final track = bookmark.entry;
    final coverArt = track.coverArt.isNotEmpty ? track.coverArt : track.id;
    final posLabel = formatBookmarkPosition(bookmark.position);
    final updatedLabel = formatRelativeTimestamp(
      bookmark.changed ?? bookmark.created,
      l10n: l10n,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onSecondaryTapDown: (d) => onContextMenu(d.globalPosition),
      onLongPressStart: (d) => onContextMenu(d.globalPosition),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: 12,
          ),
          child: Row(
            children: [
              CoverArtView(
                coverIdOrUrl: coverArt,
                size: CoverSizes.row + 4,
                radius: AppTokens.radiusSm,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.title.isNotEmpty ? track.title : track.id,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.album.isNotEmpty
                          ? '${track.formattedArtist} · ${track.album}'
                          : track.formattedArtist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                    if (bookmark.comment.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        bookmark.comment,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.text.withValues(alpha: 0.78),
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.accentDim,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.accentLine),
                    ),
                    child: Text(
                      posLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (updatedLabel.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      updatedLabel,
                      style: TextStyle(color: c.dim, fontSize: 11),
                    ),
                  ],
                ],
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: l10n.miscDeleteBookmark,
                onPressed: onDelete,
                icon: Icon(LucideIcons.trash2, size: 16, color: c.dim),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SaveBookmarkDialog extends StatefulWidget {
  const _SaveBookmarkDialog({
    required this.track,
    required this.posBadge,
  });

  final Track track;
  final String posBadge;

  @override
  State<_SaveBookmarkDialog> createState() => _SaveBookmarkDialogState();
}

class _SaveBookmarkDialogState extends State<_SaveBookmarkDialog> {
  final TextEditingController _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_noteCtrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(l10n.miscSaveBookmarkTitle),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.accentDim,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.accentLine),
                    ),
                    child: Text(
                      widget.posBadge,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.track.formattedArtist.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  widget.track.formattedArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.dim, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: AppTokens.spaceMd),
              TextField(
                controller: _noteCtrl,
                autofocus: true,
                maxLines: 2,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.miscNoteOptional,
                  hintText: l10n.miscBookmarkNoteHint,
                ),
                onSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
