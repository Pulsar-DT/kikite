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
  if (result == null || result.name.isEmpty || !context.mounted) return null;

  try {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return null;
    final created = await client.createPlaylist(
      name: result.name,
      songIds: initialSongIds,
    );
    if (!context.mounted) return created;
    invalidatePlaylistCaches(ref);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Created playlist "${result.name}"')),
    );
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
  final List<Playlist> playlists;
  try {
    playlists = (await ref.read(libraryOverviewProvider.future))
        .playlists
        .where((pl) => !pl.id.startsWith('smart:'))
        .toList();
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load playlists: $e')),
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
    try {
      await client.updatePlaylist(playlistId: pl.id, songIdsToAdd: songIds);
      if (!context.mounted) return;
      invalidatePlaylistCaches(ref, playlistId: pl.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added "$itemLabel" to ${pl.name}')),
      );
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
  if (saved == null || !context.mounted) return;

  try {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    await client.updatePlaylist(
      playlistId: playlist.id,
      name: saved.name,
      comment: saved.comment,
    );
    if (!context.mounted) return;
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
        SnackBar(content: Text('Failed to delete playlist: ${e.message}')),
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
    setState(() => _submitting = true);
    try {
      final ids = _selectedIds.toList(growable: false);
      await client.updatePlaylist(
        playlistId: widget.playlist.id,
        songIdsToAdd: ids,
      );
      if (!mounted) return;
      invalidatePlaylistCaches(ref, playlistId: widget.playlist.id);
      final label = ids.length == 1 ? '1 track' : '${ids.length} tracks';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added $label to "${widget.playlist.name}"')),
      );
      Navigator.of(context).pop(true);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add tracks: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add tracks: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
                  'Add tracks to ${widget.playlist.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Close',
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
              hintText: 'Search songs to add…',
              prefixIcon: Icon(LucideIcons.search, size: 16, color: c.dim),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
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
                    'Type to search your library for tracks',
                    style: TextStyle(color: c.dim, fontSize: 13),
                  ),
                )
              : _results.isEmpty
              ? Center(
                  child: Text(
                    'No tracks found for "${_searchCtrl.text.trim()}"',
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
                                'In playlist',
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
                    ? 'Select tracks to add'
                    : '${_selectedIds.length} selected',
                style: TextStyle(color: c.dim, fontSize: 12.5),
              ),
              const Spacer(),
              TextButton(
                onPressed: _submitting
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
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
                            ? 'Add'
                            : 'Add (${_selectedIds.length})',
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
        acceptedTypeGroups: const [
          XTypeGroup(label: 'M3U8 Playlists', extensions: ['m3u8', 'm3u']),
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
          SnackBar(content: Text('Exported "$filename" to ${loc.path}')),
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
          content: Text('Copied M3U8 export for "${playlist.name}" to clipboard'),
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to export M3U8: $e')),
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
    final plName = result.playlist?.name ?? (draft.name.isNotEmpty ? draft.name : 'Imported Playlist');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Imported "$plName": ${result.matchedCount}/${result.totalEntries} tracks matched'
          '${result.unmatchedCount > 0 ? ' (${result.unmatchedCount} unmatched)' : ''}',
        ),
      ),
    );
    return result;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to import M3U8: $e')),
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
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'M3U / M3U8 Playlists',
            extensions: ['m3u8', 'm3u', 'txt'],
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
      if (mounted) setState(() => _err = 'Could not read file: $e');
    }
  }

  void _submit() {
    final content = _contentCtrl.text.trim();
    if (content.isEmpty) {
      setState(() => _err = 'Choose an M3U8 file or paste playlist entries.');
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
    return AlertDialog(
      title: Row(
        children: [
          Icon(LucideIcons.fileUp, size: 19, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.targetPlaylist == null
                  ? 'Import M3U8 Playlist'
                  : 'Import M3U8 into "${widget.targetPlaylist!.name}"',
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
                    label: const Text('Choose .m3u8 / .m3u file…'),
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
                  decoration: const InputDecoration(
                    labelText: 'Playlist name (optional if set in file)',
                    hintText: 'Imported Playlist',
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
              ] else ...[
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Replace tracks'),
                      selected: _mode == 'replace',
                      onSelected: (_) => setState(() => _mode = 'replace'),
                    ),
                    ChoiceChip(
                      label: const Text('Append tracks'),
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
                decoration: const InputDecoration(
                  labelText: 'M3U8 / M3U content',
                  hintText: '#EXTM3U\n#EXTINF:240,Artist - Title\n/music/track.flac',
                  alignLabelWithHint: true,
                ),
              ),
              if (widget.targetPlaylist == null) ...[
                const SizedBox(height: AppTokens.spaceXs),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Public playlist'),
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
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Import'),
        ),
      ],
    );
  }
}
