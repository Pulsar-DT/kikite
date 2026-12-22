import 'dart:async';
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';

/// Invalidates home, library, and detail caches after a playlist mutation.
void invalidatePlaylistCaches(WidgetRef ref, {String? playlistId}) {
  final srv = ref.read(activeServerProvider);
  if (srv != null) {
    final cache = ref.read(serverCacheProvider);
    cache.invalidate(srv.id, 'playlists');
    cache.invalidate(srv.id, 'homeFeed');
    cache.invalidate(srv.id, 'libraryOverview');
    if (playlistId != null && playlistId.isNotEmpty) {
      cache.invalidate(srv.id, 'playlist::$playlistId');
    }
  }
  unawaited(ref.read(playlistsProvider.notifier).revalidate());
  unawaited(ref.read(homeFeedProvider.notifier).revalidate());
  unawaited(ref.read(libraryOverviewProvider.notifier).revalidate());
  if (playlistId != null && playlistId.isNotEmpty) {
    ref.invalidate(playlistDetailProvider(playlistId));
  }
}

/// Sort fields supported by playlist maintenance "Sort & Save Order".
enum PlaylistSortField {
  title('Title'),
  artist('Artist'),
  album('Album'),
  year('Year'),
  rating('Rating'),
  duration('Duration');

  const PlaylistSortField(this.label);
  final String label;
}

/// Returns the indices of duplicate track IDs in [entries], preserving the first occurrence.
List<int> findDuplicatePlaylistIndices(List<Track> entries) {
  final seen = <String>{};
  final duplicates = <int>[];
  for (var i = 0; i < entries.length; i++) {
    final id = entries[i].id;
    if (id.isEmpty) continue;
    if (!seen.add(id)) {
      duplicates.add(i);
    }
  }
  return duplicates;
}

/// Partitions [incomingIds] against [existingIds] to detect duplicate additions.
({List<String> uniqueNewIds, int duplicateCount}) partitionDuplicateSongIds(
  Iterable<String> existingIds,
  List<String> incomingIds,
) {
  final existingSet = existingIds.toSet();
  final unique = <String>[];
  var duplicates = 0;
  for (final id in incomingIds) {
    if (existingSet.contains(id)) {
      duplicates++;
    } else {
      unique.add(id);
    }
  }
  return (uniqueNewIds: unique, duplicateCount: duplicates);
}

/// Returns a new list of [entries] sorted by [field] in ascending or descending order.
List<Track> sortPlaylistTracks(
  List<Track> entries,
  PlaylistSortField field, {
  required bool ascending,
}) {
  final sorted = List<Track>.from(entries);
  int compareStrings(String a, String b) =>
      a.toLowerCase().compareTo(b.toLowerCase());
  sorted.sort((a, b) {
    final cmp = switch (field) {
      PlaylistSortField.title => compareStrings(a.title, b.title),
      PlaylistSortField.artist => () {
        final c1 = compareStrings(a.formattedArtist, b.formattedArtist);
        if (c1 != 0) return c1;
        return compareStrings(a.title, b.title);
      }(),
      PlaylistSortField.album => () {
        final c1 = compareStrings(a.album, b.album);
        if (c1 != 0) return c1;
        final c2 = a.discNumber.compareTo(b.discNumber);
        if (c2 != 0) return c2;
        final c3 = a.track.compareTo(b.track);
        if (c3 != 0) return c3;
        return compareStrings(a.title, b.title);
      }(),
      PlaylistSortField.year => () {
        final c1 = a.year.compareTo(b.year);
        if (c1 != 0) return c1;
        return compareStrings(a.title, b.title);
      }(),
      PlaylistSortField.rating => () {
        final c1 = (a.userRating ?? 0).compareTo(b.userRating ?? 0);
        if (c1 != 0) return c1;
        return compareStrings(a.title, b.title);
      }(),
      PlaylistSortField.duration => () {
        final c1 = a.duration.compareTo(b.duration);
        if (c1 != 0) return c1;
        return compareStrings(a.title, b.title);
      }(),
    };
    return ascending ? cmp : -cmp;
  });
  return sorted;
}

enum _DuplicateAction { addAnyway, skipDuplicates, cancel }

Future<_DuplicateAction> _showDuplicateTracksDialog(
  BuildContext context, {
  required String playlistName,
  required int duplicateCount,
  required int totalIncoming,
  required bool hasUniqueRemaining,
}) async {
  final c = context.colors;
  final l10n = context.l10n;
  final message = duplicateCount == totalIncoming
      ? (duplicateCount == 1
            ? l10n.brwTrackAlreadyInPlaylist(playlistName)
            : l10n.brwAllTracksAlreadyInPlaylist(duplicateCount, playlistName))
      : l10n.brwSomeTracksAlreadyInPlaylist(
          duplicateCount,
          totalIncoming,
          playlistName,
        );
  final choice = await showDialog<_DuplicateAction>(
    context: context,
    builder: (dlgCtx) => AlertDialog(
      backgroundColor: c.elevated,
      title: Text(dlgCtx.l10n.playlistDuplicateTracks),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dlgCtx).pop(_DuplicateAction.cancel),
          child: Text(dlgCtx.l10n.commonCancel),
        ),
        if (hasUniqueRemaining)
          OutlinedButton(
            onPressed: () =>
                Navigator.of(dlgCtx).pop(_DuplicateAction.skipDuplicates),
            child: Text(dlgCtx.l10n.brwSkipDuplicates),
          ),
        FilledButton(
          onPressed: () => Navigator.of(dlgCtx).pop(_DuplicateAction.addAnyway),
          child: Text(dlgCtx.l10n.playlistAddAnyway),
        ),
      ],
    ),
  );
  return choice ?? _DuplicateAction.cancel;
}

/// Removes duplicate tracks from [playlist], preserving the first occurrence.
Future<bool> removePlaylistDuplicatesAction(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
  List<Track> entries,
) async {
  final duplicateIndexes = findDuplicatePlaylistIndices(entries);
  if (duplicateIndexes.isEmpty) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.playlistNoDuplicates)),
      );
    }
    return false;
  }
  final client = ref.read(subsonicClientProvider);
  if (client == null) return false;
  try {
    final sortedDesc = List<int>.from(duplicateIndexes)
      ..sort((a, b) => b.compareTo(a));
    await client.updatePlaylist(
      playlistId: playlist.id,
      songIndexesToRemove: sortedDesc,
    );
    if (!context.mounted) return true;
    invalidatePlaylistCaches(ref, playlistId: playlist.id);
    final n = duplicateIndexes.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.brwRemovedDuplicateTracks(n, playlist.name)),
      ),
    );
    return true;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwFailedRemoveDuplicates(e.message)),
        ),
      );
    }
    return false;
  }
}

/// Prompts for a sort field/direction and saves the reordered track list to the server.
Future<bool> showSortPlaylistDialog(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
  List<Track> entries,
) async {
  if (entries.length < 2) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwNeedAtLeastTwoTracksToSort)),
      );
    }
    return false;
  }
  final picked = await showDialog<({PlaylistSortField field, bool ascending})>(
    context: context,
    builder: (_) => const _SortPlaylistDialog(),
  );
  if (picked == null || !context.mounted) return false;

  final client = ref.read(subsonicClientProvider);
  if (client == null) return false;
  final sorted = sortPlaylistTracks(
    entries,
    picked.field,
    ascending: picked.ascending,
  );
  try {
    await client.updatePlaylist(
      playlistId: playlist.id,
      songIndexesToRemove: List<int>.generate(entries.length, (i) => i),
      songIdsToAdd: [for (final t in sorted) t.id],
    );
    if (!context.mounted) return true;
    invalidatePlaylistCaches(ref, playlistId: playlist.id);
    final l10n = context.l10n;
    final fieldLabel = _playlistSortFieldLabel(l10n, picked.field);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.brwSortedPlaylistBy(
            playlist.name,
            fieldLabel,
            picked.ascending
                ? l10n.brwOrderAscendingHint
                : l10n.brwOrderDescendingHint,
          ),
        ),
      ),
    );
    return true;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwFailedSortPlaylist(e.message))),
      );
    }
    return false;
  }
}

String _playlistSortFieldLabel(
  AppLocalizations l10n,
  PlaylistSortField field,
) => switch (field) {
  PlaylistSortField.title => l10n.librarySortTitle,
  PlaylistSortField.artist => l10n.librarySortArtist,
  PlaylistSortField.album => l10n.librarySortAlbum,
  PlaylistSortField.year => l10n.librarySortYear,
  PlaylistSortField.rating => l10n.brwSortFieldRating,
  PlaylistSortField.duration => l10n.trackInfoDuration,
};

class _SortPlaylistDialog extends StatefulWidget {
  const _SortPlaylistDialog();

  @override
  State<_SortPlaylistDialog> createState() => _SortPlaylistDialogState();
}

class _SortPlaylistDialogState extends State<_SortPlaylistDialog> {
  PlaylistSortField _field = PlaylistSortField.title;
  bool _ascending = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(l10n.brwSortAndSaveOrderTitle),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<PlaylistSortField>(
              initialValue: _field,
              decoration: InputDecoration(labelText: l10n.librarySortBy),
              items: [
                for (final f in PlaylistSortField.values)
                  DropdownMenuItem(
                    value: f,
                    child: Text(_playlistSortFieldLabel(l10n, f)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _field = v);
              },
            ),
            const SizedBox(height: AppTokens.spaceMd),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(l10n.playlistAscending),
                  selected: _ascending,
                  onSelected: (_) => setState(() => _ascending = true),
                ),
                ChoiceChip(
                  label: Text(l10n.playlistDescending),
                  selected: !_ascending,
                  onSelected: (_) => setState(() => _ascending = false),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            (field: _field, ascending: _ascending),
          ),
          child: Text(l10n.brwSortAndSave),
        ),
      ],
    );
  }
}

/// Clones [playlist] and all [entries] into a new server playlist.
Future<Playlist?> showClonePlaylistDialog(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
  List<Track> entries,
) async {
  final result = await showDialog<({String name, String comment, bool isPublic})>(
    context: context,
    builder: (dlgCtx) => _PlaylistFormDialog(
      title: dlgCtx.l10n.playlistClone,
      confirmLabel: dlgCtx.l10n.brwClone,
      initialName: dlgCtx.l10n.brwPlaylistCopyName(playlist.name),
      initialComment: playlist.comment,
      initialPublic: playlist.public,
      showDescription: true,
      subtitle: dlgCtx.l10n.brwCopiesTrackCount(entries.length),
    ),
  );
  if (result == null || result.name.isEmpty || !context.mounted) return null;
  final client = ref.read(subsonicClientProvider);
  if (client == null) return null;
  try {
    final created = await client.createPlaylist(
      name: result.name,
      songIds: [for (final t in entries) t.id],
    );
    if (created != null &&
        (result.isPublic || result.comment.trim().isNotEmpty)) {
      await client.updatePlaylist(
        playlistId: created.id,
        comment: result.comment.trim().isNotEmpty ? result.comment : null,
        isPublic: result.isPublic,
      );
    }
    if (!context.mounted) return created;
    invalidatePlaylistCaches(ref);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.brwClonedPlaylistAs(result.name))),
    );
    return created;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwFailedClonePlaylist(e.message)),
        ),
      );
    }
    return null;
  }
}

/// Prompts for a playlist name and creates it on the active server.
Future<Playlist?> showCreatePlaylistDialog(
  BuildContext context,
  WidgetRef ref, {
  List<String> initialSongIds = const [],
}) async {
  final srv = ref.read(activeServerProvider);
  if (srv == null) return null;

  final result = await showDialog<({String name, String comment, bool isPublic})>(
    context: context,
    builder: (dlgCtx) => _PlaylistFormDialog(
      title: dlgCtx.l10n.actionCreatePlaylist,
      confirmLabel: dlgCtx.l10n.commonCreate,
      subtitle: initialSongIds.isNotEmpty
          ? dlgCtx.l10n.brwAddsTrackCount(initialSongIds.length)
          : null,
    ),
  );
  if (result == null || result.name.isEmpty || !context.mounted) return null;

  try {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return null;
    final created = await client.createPlaylist(
      name: result.name,
      songIds: initialSongIds,
    );
    if (created != null &&
        (result.isPublic || result.comment.trim().isNotEmpty)) {
      await client.updatePlaylist(
        playlistId: created.id,
        comment: result.comment.trim().isNotEmpty ? result.comment : null,
        isPublic: result.isPublic,
      );
    }
    if (!context.mounted) return created;
    invalidatePlaylistCaches(ref);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.brwCreatedPlaylist(result.name))),
    );
    return created;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwFailedCreatePlaylist(e.message)),
        ),
      );
    }
    return null;
  }
}

/// Opens a playlist picker to append [songIds] to an existing or newly created playlist.
Future<void> showAddToPlaylistDialog(
  BuildContext context,
  WidgetRef ref, {
  required List<String> songIds,
  required String itemLabel,
}) async {
  if (songIds.isEmpty) return;
  final c = context.colors;
  final srv = ref.read(activeServerProvider);
  if (srv == null) return;
  final List<Playlist> playlists;
  try {
    playlists = (await ref.read(libraryOverviewProvider.future))
        .playlists
        .where((pl) => !pl.id.startsWith('smart:'))
        .toList();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwFailedLoadPlaylists('$e'))),
      );
    }
    return;
  }
  if (!context.mounted) return;

  final isCompact =
      MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax;

  Future<void> addTo(Playlist pl) async {
    if (!context.mounted) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    var idsToSend = songIds;
    try {
      List<Track> existingEntries = pl.entries;
      if (existingEntries.isEmpty && pl.songCount > 0) {
        try {
          existingEntries = (await client.getPlaylist(pl.id)).entries;
        } catch (_) {}
      }
      if (existingEntries.isNotEmpty && context.mounted) {
        final part = partitionDuplicateSongIds(
          existingEntries.map((t) => t.id),
          songIds,
        );
        if (part.duplicateCount > 0) {
          final action = await _showDuplicateTracksDialog(
            context,
            playlistName: pl.name,
            duplicateCount: part.duplicateCount,
            totalIncoming: songIds.length,
            hasUniqueRemaining: part.uniqueNewIds.isNotEmpty,
          );
          if (!context.mounted || action == _DuplicateAction.cancel) return;
          if (action == _DuplicateAction.skipDuplicates) {
            idsToSend = part.uniqueNewIds;
          }
        }
      }
      if (idsToSend.isEmpty) return;
      await client.updatePlaylist(playlistId: pl.id, songIdsToAdd: idsToSend);
      if (!context.mounted) return;
      invalidatePlaylistCaches(ref, playlistId: pl.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.brwAddedItemToPlaylist(itemLabel, pl.name),
          ),
        ),
      );
    } on SubsonicException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.brwFailedAddToPlaylist(e.message)),
          ),
        );
      }
    }
  }

  Future<void> createNew(BuildContext sheetCtx) async {
    Navigator.of(sheetCtx).pop();
    await showCreatePlaylistDialog(context, ref, initialSongIds: songIds);
  }

  Widget buildContent(BuildContext sheetCtx) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.spaceLg,
          AppTokens.spaceMd,
          AppTokens.spaceSm,
          AppTokens.spaceXs,
        ),
        child: Row(
          children: [
            Icon(LucideIcons.listPlus, size: 18, color: c.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                sheetCtx.l10n.actionAddToPlaylist,
                style: Theme.of(sheetCtx).textTheme.titleMedium,
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              icon: const Icon(LucideIcons.x, size: 18),
            ),
          ],
        ),
      ),
      ListTile(
        leading: Icon(LucideIcons.plus, size: 18, color: c.accent),
        title: Text(sheetCtx.l10n.brwNewPlaylistEllipsis),
        onTap: () => unawaited(createNew(sheetCtx)),
      ),
      if (playlists.isNotEmpty) const Divider(height: 1),
      Flexible(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: playlists.length,
          itemBuilder: (_, idx) {
            final pl = playlists[idx];
            return ListTile(
              leading: const Icon(LucideIcons.listMusic, size: 18),
              title: Text(pl.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                sheetCtx.l10n.trackCountLabel(pl.songCount),
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
              onTap: () {
                Navigator.of(sheetCtx).pop();
                unawaited(addTo(pl));
              },
            );
          },
        ),
      ),
    ],
  );

  if (isCompact) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.65,
          ),
          child: buildContent(sheetCtx),
        ),
      ),
    );
  } else {
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => Dialog(
        backgroundColor: c.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 480),
          child: buildContent(dlgCtx),
        ),
      ),
    );
  }
}

/// Renames / edits metadata of an existing playlist.
Future<void> showEditPlaylistDialog(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
) async {
  final saved =
      await showDialog<({String name, String comment, bool isPublic})>(
        context: context,
        builder: (dlgCtx) => _PlaylistFormDialog(
          title: dlgCtx.l10n.playlistEdit,
          confirmLabel: dlgCtx.l10n.commonSave,
          initialName: playlist.name,
          initialComment: playlist.comment,
          initialPublic: playlist.public,
          showDescription: true,
        ),
      );
  if (saved == null || !context.mounted) return;

  try {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    await client.updatePlaylist(
      playlistId: playlist.id,
      name: saved.name,
      comment: saved.comment,
      isPublic: saved.isPublic,
    );
    if (!context.mounted) return;
    invalidatePlaylistCaches(ref, playlistId: playlist.id);
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwFailedUpdatePlaylist(e.message)),
        ),
      );
    }
  }
}

class _PlaylistFormDialog extends StatefulWidget {
  const _PlaylistFormDialog({
    required this.title,
    required this.confirmLabel,
    this.initialName = '',
    this.initialComment = '',
    this.initialPublic = false,
    this.showDescription = false,
    this.subtitle,
  });

  final String title;
  final String confirmLabel;
  final String initialName;
  final String initialComment;
  final bool initialPublic;
  final bool showDescription;
  final String? subtitle;

  @override
  State<_PlaylistFormDialog> createState() => _PlaylistFormDialogState();
}

class _PlaylistFormDialogState extends State<_PlaylistFormDialog> {
  late final TextEditingController _nameCtrl = TextEditingController(
    text: widget.initialName,
  );
  late final TextEditingController _commentCtrl = TextEditingController(
    text: widget.initialComment,
  );
  late bool _isPublic = widget.initialPublic;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop((
      name: name,
      comment: _commentCtrl.text,
      isPublic: _isPublic,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(widget.title),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              textInputAction: widget.showDescription
                  ? TextInputAction.next
                  : TextInputAction.done,
              decoration: InputDecoration(
                labelText: l10n.playlistNameHint,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: widget.showDescription ? null : (_) => _submit(),
            ),
            if (widget.showDescription) ...[
              const SizedBox(height: AppTokens.spaceSm),
              TextField(
                controller: _commentCtrl,
                decoration: InputDecoration(
                  labelText: l10n.playlistDescription,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: AppTokens.spaceSm),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.playlistPublic),
              subtitle: Text(
                _isPublic
                    ? l10n.brwVisibleToOtherUsers
                    : l10n.brwOnlyVisibleToYou,
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
              value: _isPublic,
              onChanged: (v) => setState(() => _isPublic = v),
            ),
            if (widget.subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                widget.subtitle!,
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Confirms and deletes [playlist] from the server.
Future<bool> confirmDeletePlaylist(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
) async {
  final c = context.colors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dlgCtx) => AlertDialog(
      backgroundColor: c.elevated,
      title: Text(dlgCtx.l10n.playlistDeleteConfirm),
      content: Text(dlgCtx.l10n.brwDeletePlaylistFromServer(playlist.name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dlgCtx).pop(false),
          child: Text(dlgCtx.l10n.commonCancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: c.err),
          onPressed: () => Navigator.of(dlgCtx).pop(true),
          child: Text(dlgCtx.l10n.commonDelete),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return false;

  try {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return false;
    await client.deletePlaylist(playlist.id);
    if (context.mounted) {
      invalidatePlaylistCaches(ref, playlistId: playlist.id);
    }
    return true;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwFailedDeletePlaylist(e.message)),
        ),
      );
    }
    return false;
  }
}

/// Opens a track search dialog/sheet to add tracks to [playlist] via `search3` + `updatePlaylist`.
Future<bool> showAddTracksToPlaylistDialog(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
) async {
  final srv = ref.read(activeServerProvider);
  if (srv == null) return false;
  final c = context.colors;
  final isCompact =
      MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax;

  bool? added;
  if (isCompact) {
    added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.78,
            ),
            child: _AddTracksToPlaylistSheet(playlist: playlist),
          ),
        ),
      ),
    );
  } else {
    added = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: c.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 560),
          child: _AddTracksToPlaylistSheet(playlist: playlist),
        ),
      ),
    );
  }
  return added == true;
}

class _AddTracksToPlaylistSheet extends ConsumerStatefulWidget {
  const _AddTracksToPlaylistSheet({required this.playlist});

  final Playlist playlist;

  @override
  ConsumerState<_AddTracksToPlaylistSheet> createState() =>
      _AddTracksToPlaylistSheetState();
}

class _AddTracksToPlaylistSheetState
    extends ConsumerState<_AddTracksToPlaylistSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  int _searchEpoch = 0;
  bool _searching = false;
  bool _submitting = false;
  String? _error;
  List<Track> _results = const [];
  final Set<String> _selectedIds = <String>{};
  late final Set<String> _existingIds = {
    for (final t in widget.playlist.entries) t.id,
  };

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String raw) {
    setState(() {});
    _debounce?.cancel();
    final q = raw.trim();
    if (q.isEmpty) {
      _searchEpoch++;
      setState(() {
        _searching = false;
        _error = null;
        _results = const [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 280), () {
      unawaited(_runSearch(q));
    });
  }

  Future<void> _runSearch(String query) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final epoch = ++_searchEpoch;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final res = await client.search3(
        query,
        artistCount: 0,
        albumCount: 0,
        songCount: 30,
      );
      if (!mounted || epoch != _searchEpoch) return;
      setState(() {
        _results = res.songs;
        _searching = false;
      });
    } on SubsonicException catch (e) {
      if (!mounted || epoch != _searchEpoch) return;
      setState(() {
        _error = e.message;
        _searching = false;
      });
    } catch (e) {
      if (!mounted || epoch != _searchEpoch) return;
      setState(() {
        _error = e.toString();
        _searching = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_selectedIds.isEmpty || _submitting) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    var ids = _selectedIds.toList(growable: false);
    final part = partitionDuplicateSongIds(_existingIds, ids);
    if (part.duplicateCount > 0 && mounted) {
      final action = await _showDuplicateTracksDialog(
        context,
        playlistName: widget.playlist.name,
        duplicateCount: part.duplicateCount,
        totalIncoming: ids.length,
        hasUniqueRemaining: part.uniqueNewIds.isNotEmpty,
      );
      if (!mounted || action == _DuplicateAction.cancel) return;
      if (action == _DuplicateAction.skipDuplicates) {
        ids = part.uniqueNewIds;
      }
    }
    if (ids.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await client.updatePlaylist(
        playlistId: widget.playlist.id,
        songIdsToAdd: ids,
      );
      if (!mounted) return;
      invalidatePlaylistCaches(ref, playlistId: widget.playlist.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.brwAddedTracksToPlaylist(
              ids.length,
              widget.playlist.name,
            ),
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwFailedAddTracks(e.message))),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwFailedAddTracks('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceMd,
            AppTokens.spaceSm,
            AppTokens.spaceSm,
          ),
          child: Row(
            children: [
              Icon(LucideIcons.listPlus, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.brwAddTracksToPlaylist(widget.playlist.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: l10n.commonClose,
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            0,
            AppTokens.spaceLg,
            AppTokens.spaceSm,
          ),
          child: TextField(
            controller: _searchCtrl,
            autofocus: true,
            onChanged: _onQueryChanged,
            decoration: InputDecoration(
              isDense: true,
              hintText: l10n.brwSearchSongsToAddHint,
              prefixIcon: Icon(LucideIcons.search, size: 16, color: c.dim),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: l10n.brwClearSearch,
                      onPressed: () {
                        _debounce?.cancel();
                        _searchCtrl.clear();
                        _onQueryChanged('');
                      },
                      icon: Icon(LucideIcons.x, size: 15, color: c.dim),
                    )
                  : null,
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _searching
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppTokens.spaceLg),
                    child: Text(
                      _error!,
                      style: TextStyle(color: c.err, fontSize: 12.5),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : _searchCtrl.text.trim().isEmpty
              ? Center(
                  child: Text(
                    l10n.brwTypeToSearchTracks,
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                )
              : _results.isEmpty
              ? Center(
                  child: Text(
                    l10n.brwNoTracksFoundForQuery(_searchCtrl.text.trim()),
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                )
              : ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (_, idx) {
                    final track = _results[idx];
                    final selected = _selectedIds.contains(track.id);
                    final alreadyIn = _existingIds.contains(track.id);
                    final coverId = track.coverArt.isNotEmpty
                        ? track.coverArt
                        : (track.albumId.isNotEmpty ? 'al-${track.albumId}' : '');
                    return ListTile(
                      dense: true,
                      leading: CoverArtView(
                        coverIdOrUrl: coverId,
                        size: 40,
                        radius: 6,
                        fallbackIcon: LucideIcons.music,
                      ),
                      title: Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        track.album.isNotEmpty
                            ? '${track.formattedArtist} · ${track.album}'
                            : track.formattedArtist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (alreadyIn)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Text(
                                l10n.playlistInPlaylist,
                                style: TextStyle(color: c.faint, fontSize: 11),
                              ),
                            ),
                          Icon(
                            selected
                                ? LucideIcons.circleCheck
                                : LucideIcons.plus,
                            size: 19,
                            color: selected ? c.accent : c.dim,
                          ),
                        ],
                      ),
                      onTap: () {
                        setState(() {
                          if (selected) {
                            _selectedIds.remove(track.id);
                          } else {
                            _selectedIds.add(track.id);
                          }
                        });
                      },
                    );
                  },
                ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceSm,
            AppTokens.spaceLg,
            AppTokens.spaceMd,
          ),
          child: Row(
            children: [
              Text(
                _selectedIds.isEmpty
                    ? l10n.brwSelectTracksToAdd
                    : l10n.brwSelectedCount(_selectedIds.length),
                style: TextStyle(color: c.dim, fontSize: 12.5),
              ),
              const Spacer(),
              TextButton(
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: Text(l10n.commonCancel),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _selectedIds.isEmpty || _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        _selectedIds.isEmpty
                            ? l10n.commonAdd
                            : '${l10n.commonAdd} (${_selectedIds.length})',
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _sanitizeM3U8Filename(String raw) {
  final cleaned = raw.trim().replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
  final base = cleaned.isEmpty ? 'playlist' : cleaned;
  return '$base.m3u8';
}

/// Exports [playlist] as M3U8 via `/rest/onzoku/playlist/export.m3u8` and
/// saves or shares the file (with clipboard fallback).
Future<void> exportPlaylistM3U8Action(
  BuildContext context,
  WidgetRef ref,
  Playlist playlist,
) async {
  final client = ref.read(subsonicClientProvider);
  if (client == null) return;
  try {
    final m3uText = await client.exportPlaylistM3U8(playlist.id);
    if (!context.mounted) return;
    final filename = _sanitizeM3U8Filename(playlist.name);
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
      if (context.mounted) {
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
      if (!context.mounted) return;
      Rect? shareOrigin;
      final box = context.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        shareOrigin = box.localToGlobal(Offset.zero) & box.size;
      }
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(savePath, mimeType: 'audio/x-mpegurl')],
          subject: playlist.name,
          sharePositionOrigin: shareOrigin,
        ),
      );
      return;
    }

    await Clipboard.setData(ClipboardData(text: m3uText));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwCopiedM3u8ToClipboard(playlist.name)),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwFailedExportM3u8('$e'))),
      );
    }
  }
}

/// Opens a dialog to import an `.m3u8`/`.m3u` file or pasted playlist text.
Future<M3UImportResult?> showImportM3U8Dialog(
  BuildContext context,
  WidgetRef ref, {
  Playlist? targetPlaylist,
}) async {
  final client = ref.read(subsonicClientProvider);
  if (client == null) return null;

  final draft = await showDialog<
    ({String name, String content, String mode, bool? isPublic})
  >(
    context: context,
    builder: (_) => _ImportM3U8Dialog(targetPlaylist: targetPlaylist),
  );
  if (draft == null || !context.mounted) return null;

  try {
    final result = await client.importPlaylistM3U8(
      name: draft.name,
      playlistId: targetPlaylist?.id,
      public: draft.isPublic,
      mode: draft.mode,
      content: draft.content,
    );
    if (!context.mounted) return result;
    invalidatePlaylistCaches(ref, playlistId: result.playlist?.id);
    final plName =
        result.playlist?.name ??
        (draft.name.isNotEmpty
            ? draft.name
            : context.l10n.brwImportedPlaylistDefault);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.unmatchedCount > 0
              ? context.l10n.brwImportedPlaylistMatchedUnmatched(
                  plName,
                  result.matchedCount,
                  result.totalEntries,
                  result.unmatchedCount,
                )
              : context.l10n.brwImportedPlaylistMatched(
                  plName,
                  result.matchedCount,
                  result.totalEntries,
                ),
        ),
      ),
    );
    return result;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwFailedImportM3u8('$e'))),
      );
    }
    return null;
  }
}

class _ImportM3U8Dialog extends StatefulWidget {
  const _ImportM3U8Dialog({this.targetPlaylist});

  final Playlist? targetPlaylist;

  @override
  State<_ImportM3U8Dialog> createState() => _ImportM3U8DialogState();
}

class _ImportM3U8DialogState extends State<_ImportM3U8Dialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _contentCtrl;
  String _mode = 'replace';
  bool _isPublic = false;
  String? _fileName;
  String? _err;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.targetPlaylist?.name ?? '');
    _contentCtrl = TextEditingController();
    _isPublic = widget.targetPlaylist?.public ?? false;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          XTypeGroup(
            label: context.l10n.brwM3uPlaylistsFileType,
            extensions: const ['m3u8', 'm3u', 'txt'],
          ),
        ],
      );
      if (file == null || !mounted) return;
      final text = await file.readAsString();
      if (!mounted) return;
      setState(() {
        _fileName = file.name;
        _contentCtrl.text = text;
        _err = null;
        if (_nameCtrl.text.trim().isEmpty) {
          final dot = file.name.lastIndexOf('.');
          _nameCtrl.text = dot > 0 ? file.name.substring(0, dot) : file.name;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => _err = context.l10n.brwCouldNotReadFile('$e'));
      }
    }
  }

  void _submit() {
    final content = _contentCtrl.text.trim();
    if (content.isEmpty) {
      setState(() => _err = context.l10n.brwChooseM3u8OrPaste);
      return;
    }
    Navigator.of(context).pop((
      name: _nameCtrl.text.trim(),
      content: _contentCtrl.text,
      mode: _mode,
      isPublic: widget.targetPlaylist == null ? _isPublic : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      title: Row(
        children: [
          Icon(LucideIcons.fileUp, size: 19, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.targetPlaylist == null
                  ? l10n.brwImportM3u8Title
                  : l10n.brwImportM3u8IntoTitle(widget.targetPlaylist!.name),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickFile,
                    icon: const Icon(LucideIcons.folderOpen, size: 15),
                    label: Text(l10n.brwChooseM3u8File),
                  ),
                  if (_fileName != null)
                    Text(
                      _fileName!,
                      style: TextStyle(fontSize: 12, color: c.dim),
                    ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceMd),
              if (widget.targetPlaylist == null) ...[
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.brwPlaylistNameOptionalInFile,
                    hintText: l10n.brwImportedPlaylistDefault,
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
              ] else ...[
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(l10n.playlistReplaceTracks),
                      selected: _mode == 'replace',
                      onSelected: (_) => setState(() => _mode = 'replace'),
                    ),
                    ChoiceChip(
                      label: Text(l10n.playlistAppendTracks),
                      selected: _mode == 'append',
                      onSelected: (_) => setState(() => _mode = 'append'),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceSm),
              ],
              TextField(
                controller: _contentCtrl,
                minLines: 5,
                maxLines: 10,
                decoration: InputDecoration(
                  labelText: l10n.brwM3u8ContentLabel,
                  hintText:
                      '#EXTM3U\n#EXTINF:240,Artist - Title\n/music/track.flac',
                  alignLabelWithHint: true,
                ),
              ),
              if (widget.targetPlaylist == null) ...[
                const SizedBox(height: AppTokens.spaceXs),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.playlistPublic),
                  value: _isPublic,
                  onChanged: (v) => setState(() => _isPublic = v),
                ),
              ],
              if (_err != null) ...[
                const SizedBox(height: AppTokens.spaceSm),
                Text(_err!, style: TextStyle(color: c.err, fontSize: 12.5)),
              ],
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
          child: Text(l10n.playlistImport),
        ),
      ],
    );
  }
}
