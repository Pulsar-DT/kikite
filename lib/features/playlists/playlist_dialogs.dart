import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';

/// Invalidates home, library, and detail caches after a playlist mutation.
void invalidatePlaylistCaches(WidgetRef ref, {String? playlistId}) {
  final srv = ref.read(activeServerProvider);
  if (srv != null) {
    final cache = ref.read(serverCacheProvider);
    cache.invalidate(srv.id, 'homeFeed');
    cache.invalidate(srv.id, 'libraryOverview');
    if (playlistId != null && playlistId.isNotEmpty) {
      cache.invalidate(srv.id, 'playlist::$playlistId');
    }
  }
  ref.invalidate(homeFeedProvider);
  ref.invalidate(libraryOverviewProvider);
  if (playlistId != null && playlistId.isNotEmpty) {
    ref.invalidate(playlistDetailProvider(playlistId));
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

  final result = await showDialog<({String name, String comment})>(
    context: context,
    builder: (_) => _PlaylistFormDialog(
      title: 'New playlist',
      confirmLabel: 'Create',
      subtitle: initialSongIds.isNotEmpty
          ? 'Adds ${initialSongIds.length} ${initialSongIds.length == 1 ? 'track' : 'tracks'}'
          : null,
    ),
  );
  if (result == null || result.name.isEmpty) return null;

  try {
    final created = await ref
        .read(subsonicClientProvider)!
        .createPlaylist(name: result.name, songIds: initialSongIds);
    invalidatePlaylistCaches(ref);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Created playlist "${result.name}"')),
      );
    }
    return created;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to create playlist: ${e.message}')),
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
  final playlists =
      (await ref.read(libraryOverviewProvider.future)).playlists;
  if (!context.mounted) return;

  final isCompact =
      MediaQuery.sizeOf(context).width < AppLayoutClass.compactMax;

  Future<void> addTo(Playlist pl) async {
    try {
      await ref
          .read(subsonicClientProvider)!
          .updatePlaylist(playlistId: pl.id, songIdsToAdd: songIds);
      invalidatePlaylistCaches(ref, playlistId: pl.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Added "$itemLabel" to ${pl.name}')),
        );
      }
    } on SubsonicException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add to playlist: ${e.message}')),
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
                'Add to playlist',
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
        title: const Text('New playlist…'),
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
                '${pl.songCount} tracks',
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
  final saved = await showDialog<({String name, String comment})>(
    context: context,
    builder: (_) => _PlaylistFormDialog(
      title: 'Edit playlist',
      confirmLabel: 'Save',
      initialName: playlist.name,
      initialComment: playlist.comment,
      showDescription: true,
    ),
  );
  if (saved == null) return;

  try {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    await client.updatePlaylist(
      playlistId: playlist.id,
      name: saved.name,
      comment: saved.comment,
    );
    invalidatePlaylistCaches(ref, playlistId: playlist.id);
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update playlist: ${e.message}')),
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
    this.showDescription = false,
    this.subtitle,
  });

  final String title;
  final String confirmLabel;
  final String initialName;
  final String initialComment;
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

  @override
  void dispose() {
    _nameCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    Navigator.of(context).pop((name: name, comment: _commentCtrl.text));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
              decoration: const InputDecoration(
                labelText: 'Playlist name',
                border: OutlineInputBorder(),
              ),
              onSubmitted: widget.showDescription ? null : (_) => _submit(),
            ),
            if (widget.showDescription) ...[
              const SizedBox(height: AppTokens.spaceSm),
              TextField(
                controller: _commentCtrl,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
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
          child: const Text('Cancel'),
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
      title: const Text('Delete playlist?'),
      content: Text('Delete "${playlist.name}" from the server?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dlgCtx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: c.err),
          onPressed: () => Navigator.of(dlgCtx).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  try {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return false;
    await client.deletePlaylist(playlist.id);
    invalidatePlaylistCaches(ref, playlistId: playlist.id);
    return true;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete playlist: ${e.message}')),
      );
    }
    return false;
  }
}
