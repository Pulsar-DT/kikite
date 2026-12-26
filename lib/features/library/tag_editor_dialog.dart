import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import 'library_providers.dart';

/// Invalidates library, home, search, and detail caches after a tag mutation.
void invalidateTagCaches(
  WidgetRef ref, {
  String? albumId,
  String? artistId,
}) {
  final srv = ref.read(activeServerProvider);
  if (srv != null) {
    final cache = ref.read(serverCacheProvider);
    cache.invalidate(srv.id, 'homeFeed');
    cache.invalidate(srv.id, 'libraryOverview');
    cache.invalidate(srv.id, 'starred');
    cache.invalidate(srv.id, 'genres');
    cache.invalidatePrefix(srv.id, 'album::');
    cache.invalidatePrefix(srv.id, 'artist::');
    cache.invalidatePrefix(srv.id, 'playlist::');
  }
  if (albumId != null && albumId.isNotEmpty) {
    ref.invalidate(albumDetailProvider(albumId));
  }
  if (artistId != null && artistId.isNotEmpty) {
    ref.invalidate(artistDetailProvider(artistId));
  }
  ref.invalidate(albumDetailProvider);
  ref.invalidate(artistDetailProvider);
  ref.invalidate(playlistDetailProvider);
  ref.invalidate(homeFeedProvider);
  ref.invalidate(libraryOverviewProvider);
  ref.invalidate(starredProvider);
  ref.invalidate(libraryGenresProvider);
  ref.invalidate(searchResultsProvider);
}

/// Opens the Onzoku admin tag editor dialog for a single song.
/// Returns `true` if tags were saved.
Future<bool> showSongTagEditorDialog(
  BuildContext context,
  WidgetRef ref, {
  required String songId,
  String? initialTitle,
  String? albumId,
  String? artistId,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _SongTagEditorDialog(
      songId: songId,
      initialTitle: initialTitle,
      albumId: albumId,
      artistId: artistId,
    ),
  );
  return saved == true;
}

/// Opens the Onzoku admin batch tag editor dialog for an album.
/// Returns `true` if tags were saved.
Future<bool> showAlbumTagEditorDialog(
  BuildContext context,
  WidgetRef ref, {
  required String albumId,
  String? initialName,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _AlbumTagEditorDialog(
      albumId: albumId,
      initialName: initialName,
    ),
  );
  return saved == true;
}

/// Opens the Onzoku admin artist rename / tag editor dialog.
/// Returns `true` if the artist was renamed.
Future<bool> showArtistTagEditorDialog(
  BuildContext context,
  WidgetRef ref, {
  required String artistId,
  String? initialName,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _ArtistTagEditorDialog(
      artistId: artistId,
      initialName: initialName,
    ),
  );
  return saved == true;
}

void _showBeetsQueuedSnackBar(BuildContext context, int count) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final router = GoRouter.maybeOf(context);
  messenger.showSnackBar(
    SnackBar(
      content: Text(context.l10n.brwBeetsQueuedSnackBar(count)),
      action: router != null
          ? SnackBarAction(
              label: context.l10n.tagEditorOpenTagging,
              onPressed: () => unawaited(router.push('/onzoku?tab=tagging')),
            )
          : null,
    ),
  );
}

void _showTagSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(content: Text(message)),
  );
}

int? _parseOptionalInt(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return 0;
  return int.tryParse(trimmed);
}

String _normalizeExplicitChoice(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'explicit':
      return 'explicit';
    case 'clean':
      return 'clean';
    default:
      return '';
  }
}

class _ExplicitStatusField extends StatelessWidget {
  const _ExplicitStatusField({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.tagEditorExplicitStatus,
          style: TextStyle(
            color: c.dim,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        SegmentedButton<String>(
          key: const Key('tag-editor-explicit-selector'),
          segments: [
            ButtonSegment<String>(
              value: '',
              label: Text(l10n.tagEditorExplicitUnset),
            ),
            ButtonSegment<String>(
              value: 'explicit',
              label: Text(l10n.tagEditorExplicitExplicit),
            ),
            ButtonSegment<String>(
              value: 'clean',
              label: Text(l10n.tagEditorExplicitClean),
            ),
          ],
          selected: {value},
          onSelectionChanged: enabled
              ? (sel) {
                  if (sel.isNotEmpty) onChanged(sel.first);
                }
              : null,
        ),
      ],
    );
  }
}

// =============================================================================
// Song Tag Editor Dialog
// =============================================================================

class _SongTagEditorDialog extends ConsumerStatefulWidget {
  const _SongTagEditorDialog({
    required this.songId,
    this.initialTitle,
    this.albumId,
    this.artistId,
  });

  final String songId;
  final String? initialTitle;
  final String? albumId;
  final String? artistId;

  @override
  ConsumerState<_SongTagEditorDialog> createState() =>
      _SongTagEditorDialogState();
}

class _SongTagEditorDialogState extends ConsumerState<_SongTagEditorDialog> {
  final _titleCtrl = TextEditingController();
  final _artistCtrl = TextEditingController();
  final _albumCtrl = TextEditingController();
  final _albumArtistCtrl = TextEditingController();
  final _genreCtrl = TextEditingController();
  final _yearCtrl = TextEditingController();
  final _trackCtrl = TextEditingController();
  final _trackTotalCtrl = TextEditingController();
  final _discCtrl = TextEditingController();
  final _discTotalCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();
  final _commentCtrl = TextEditingController();

  EditableSongTags? _tags;
  String _explicitStatus = '';
  bool _loading = true;
  bool _saving = false;
  bool _enqueueing = false;
  String? _loadError;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    _albumCtrl.dispose();
    _albumArtistCtrl.dispose();
    _genreCtrl.dispose();
    _yearCtrl.dispose();
    _trackCtrl.dispose();
    _trackTotalCtrl.dispose();
    _discCtrl.dispose();
    _discTotalCtrl.dispose();
    _labelCtrl.dispose();
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() {
        _loading = false;
        _loadError = context.l10n.brwNoActiveServerConnection;
      });
      return;
    }
    try {
      final tags = await client.getSongTags(widget.songId);
      if (!mounted) return;
      _tags = tags;
      _titleCtrl.text = tags.title;
      _artistCtrl.text = tags.artist.isNotEmpty
          ? tags.artist
          : tags.artists.join('; ');
      _albumCtrl.text = tags.album;
      _albumArtistCtrl.text = tags.albumArtist.isNotEmpty
          ? tags.albumArtist
          : tags.albumArtists.join('; ');
      _genreCtrl.text = tags.genre;
      _yearCtrl.text = tags.year > 0 ? '${tags.year}' : '';
      _trackCtrl.text = tags.track > 0 ? '${tags.track}' : '';
      _trackTotalCtrl.text = tags.trackTotal > 0 ? '${tags.trackTotal}' : '';
      _discCtrl.text = tags.disc > 0 ? '${tags.disc}' : '';
      _discTotalCtrl.text = tags.discTotal > 0 ? '${tags.discTotal}' : '';
      _labelCtrl.text = tags.label;
      _commentCtrl.text = tags.comment;
      _explicitStatus = _normalizeExplicitChoice(tags.explicitStatus);
      setState(() => _loading = false);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString();
      });
    }
  }

  Future<void> _save() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final year = _parseOptionalInt(_yearCtrl.text);
    final track = _parseOptionalInt(_trackCtrl.text);
    final trackTotal = _parseOptionalInt(_trackTotalCtrl.text);
    final disc = _parseOptionalInt(_discCtrl.text);
    final discTotal = _parseOptionalInt(_discTotalCtrl.text);
    if (year == null ||
        track == null ||
        trackTotal == null ||
        disc == null ||
        discTotal == null) {
      setState(() {
        _submitError = context.l10n.brwTagEditorInvalidNumbers;
      });
      return;
    }

    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      await client.updateSongTags(
        widget.songId,
        title: _titleCtrl.text.trim(),
        artist: _artistCtrl.text.trim(),
        album: _albumCtrl.text.trim(),
        albumArtist: _albumArtistCtrl.text.trim(),
        genre: _genreCtrl.text.trim(),
        year: year,
        track: track,
        trackTotal: trackTotal,
        disc: disc,
        discTotal: discTotal,
        label: _labelCtrl.text.trim(),
        comment: _commentCtrl.text.trim(),
        explicitStatus: _explicitStatus,
      );
      if (!mounted) return;
      invalidateTagCaches(
        ref,
        albumId: widget.albumId,
        artistId: widget.artistId,
      );
      _showTagSnackBar(context, context.l10n.brwUpdatedSongTags);
      Navigator.of(context).pop(true);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = e.toString();
      });
    }
  }

  Future<void> _enqueueBeets() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    setState(() {
      _enqueueing = true;
      _submitError = null;
    });
    try {
      final res = await client.enqueueLibraryForTagger(
        songIds: [widget.songId],
      );
      if (!mounted) return;
      setState(() => _enqueueing = false);
      _showBeetsQueuedSnackBar(context, res.count > 0 ? res.count : 1);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _enqueueing = false;
        _submitError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enqueueing = false;
        _submitError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final busy = _saving || _enqueueing;
    final heading = (widget.initialTitle?.isNotEmpty == true)
        ? '${context.l10n.actionEditTags} — ${widget.initialTitle}'
        : context.l10n.brwEditSongTags;

    return AlertDialog(
      backgroundColor: c.elevated,
      title: Row(
        children: [
          Icon(LucideIcons.tags, size: 18, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              heading,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            : _loadError != null
            ? _DialogLoadError(message: _loadError!, onRetry: _load)
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_tags != null && _tags!.path.isNotEmpty) ...[
                      Text(
                        _tags!.path,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.faint, fontSize: 11.5),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                    ],
                    if (_submitError != null) ...[
                      _InlineErrorBanner(message: _submitError!),
                      const SizedBox(height: AppTokens.spaceMd),
                    ],
                    TextField(
                      controller: _titleCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.librarySortTitle,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    TextField(
                      controller: _artistCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.tagEditorArtists,
                        helperText: context.l10n.brwSeparateArtistsHint,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    TextField(
                      controller: _albumCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.librarySortAlbum,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    TextField(
                      controller: _albumArtistCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.tagEditorAlbumArtists,
                        helperText: context.l10n.brwSeparateArtistsHint,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _genreCtrl,
                            enabled: !busy,
                            decoration: InputDecoration(
                              labelText: context.l10n.tagEditorGenre,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: TextField(
                            controller: _yearCtrl,
                            enabled: !busy,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: context.l10n.trackInfoYear,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _trackCtrl,
                            enabled: !busy,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: context.l10n.tagEditorTrack,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: TextField(
                            controller: _trackTotalCtrl,
                            enabled: !busy,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: context.l10n.tagEditorTrackTotal,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: TextField(
                            controller: _discCtrl,
                            enabled: !busy,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: context.l10n.tagEditorDisc,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: TextField(
                            controller: _discTotalCtrl,
                            enabled: !busy,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: context.l10n.tagEditorDiscTotal,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    TextField(
                      controller: _labelCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.tagEditorLabel,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    _ExplicitStatusField(
                      value: _explicitStatus,
                      enabled: !busy,
                      onChanged: (v) => setState(() => _explicitStatus = v),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    TextField(
                      controller: _commentCtrl,
                      enabled: !busy,
                      minLines: 2,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: context.l10n.trackInfoComment,
                      ),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        if (!_loading && _loadError == null)
          OutlinedButton.icon(
            onPressed: busy ? null : _enqueueBeets,
            icon: _enqueueing
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.sparkles, size: 15),
            label: Text(context.l10n.tagEditorAutoTagBeets),
          ),
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: (_loading || _loadError != null || busy) ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.l10n.commonSave),
        ),
      ],
    );
  }
}

// =============================================================================
// Album Tag Editor Dialog
// =============================================================================

class _AlbumTagEditorDialog extends ConsumerStatefulWidget {
  const _AlbumTagEditorDialog({
    required this.albumId,
    this.initialName,
  });

  final String albumId;
  final String? initialName;

  @override
  ConsumerState<_AlbumTagEditorDialog> createState() =>
      _AlbumTagEditorDialogState();
}

class _AlbumTagEditorDialogState extends ConsumerState<_AlbumTagEditorDialog> {
  final _albumCtrl = TextEditingController();
  final _albumArtistCtrl = TextEditingController();
  final _trackArtistCtrl = TextEditingController();
  final _genreCtrl = TextEditingController();
  final _yearCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();

  EditableAlbumTags? _initial;
  String _initialAlbum = '';
  String _initialAlbumArtist = '';
  String _initialGenre = '';
  String _initialYear = '';
  String _initialLabel = '';
  String _initialExplicitStatus = '';
  String _explicitStatus = '';

  bool _loading = true;
  bool _saving = false;
  bool _enqueueing = false;
  String? _loadError;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _albumCtrl.dispose();
    _albumArtistCtrl.dispose();
    _trackArtistCtrl.dispose();
    _genreCtrl.dispose();
    _yearCtrl.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() {
        _loading = false;
        _loadError = context.l10n.brwNoActiveServerConnection;
      });
      return;
    }
    try {
      final tags = await client.getAlbumTags(widget.albumId);
      if (!mounted) return;
      _initial = tags;
      _initialAlbum = tags.name;
      _initialAlbumArtist = tags.albumArtist.isNotEmpty
          ? tags.albumArtist
          : tags.albumArtists.join('; ');
      _initialGenre = tags.genre;
      _initialYear = tags.year > 0 ? '${tags.year}' : '';
      _initialLabel = tags.label;
      _initialExplicitStatus = _normalizeExplicitChoice(tags.explicitStatus);
      _explicitStatus = _initialExplicitStatus;

      _albumCtrl.text = _initialAlbum;
      _albumArtistCtrl.text = _initialAlbumArtist;
      _trackArtistCtrl.text = '';
      _genreCtrl.text = _initialGenre;
      _yearCtrl.text = _initialYear;
      _labelCtrl.text = _initialLabel;
      setState(() => _loading = false);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString();
      });
    }
  }

  Future<void> _save() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    final albumVal = _albumCtrl.text.trim();
    final albumArtistVal = _albumArtistCtrl.text.trim();
    final trackArtistVal = _trackArtistCtrl.text.trim();
    final genreVal = _genreCtrl.text.trim();
    final yearText = _yearCtrl.text.trim();
    final labelVal = _labelCtrl.text.trim();

    final String? albumDiff = albumVal != _initialAlbum ? albumVal : null;
    final String? albumArtistDiff = albumArtistVal != _initialAlbumArtist
        ? albumArtistVal
        : null;
    final String? artistDiff = trackArtistVal.isNotEmpty
        ? trackArtistVal
        : null;
    final String? genreDiff = genreVal != _initialGenre ? genreVal : null;
    final String? labelDiff = labelVal != _initialLabel ? labelVal : null;
    final String? explicitStatusDiff =
        _explicitStatus != _initialExplicitStatus ? _explicitStatus : null;

    int? yearDiff;
    if (yearText != _initialYear) {
      final parsed = _parseOptionalInt(yearText);
      if (parsed == null) {
        setState(() => _submitError = context.l10n.brwYearMustBeWholeNumber);
        return;
      }
      yearDiff = parsed;
    }

    if (albumDiff == null &&
        albumArtistDiff == null &&
        artistDiff == null &&
        genreDiff == null &&
        yearDiff == null &&
        labelDiff == null &&
        explicitStatusDiff == null) {
      setState(() => _submitError = context.l10n.brwNoFieldsModified);
      return;
    }

    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      final result = await client.updateAlbumTags(
        widget.albumId,
        album: albumDiff,
        albumArtist: albumArtistDiff,
        artist: artistDiff,
        genre: genreDiff,
        year: yearDiff,
        label: labelDiff,
        explicitStatus: explicitStatusDiff,
      );
      if (!mounted) return;
      invalidateTagCaches(ref, albumId: widget.albumId);
      final msg = result.failed > 0
          ? context.l10n.brwUpdatedTracksFailed(result.updated, result.failed)
          : context.l10n.brwUpdatedTagsOnTracks(result.updated);
      _showTagSnackBar(context, msg);
      Navigator.of(context).pop(true);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = e.toString();
      });
    }
  }

  Future<void> _enqueueBeets() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    setState(() {
      _enqueueing = true;
      _submitError = null;
    });
    try {
      final res = await client.enqueueLibraryForTagger(albumId: widget.albumId);
      if (!mounted) return;
      setState(() => _enqueueing = false);
      _showBeetsQueuedSnackBar(context, res.count > 0 ? res.count : 1);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _enqueueing = false;
        _submitError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enqueueing = false;
        _submitError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final busy = _saving || _enqueueing;
    final heading = (widget.initialName?.isNotEmpty == true)
        ? context.l10n.brwEditAlbumTagsNamed(widget.initialName!)
        : context.l10n.brwEditAlbumTags;
    final trackCount = _initial?.trackCount ?? 0;

    return AlertDialog(
      backgroundColor: c.elevated,
      title: Row(
        children: [
          Icon(LucideIcons.tags, size: 18, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              heading,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            : _loadError != null
            ? _DialogLoadError(message: _loadError!, onRetry: _load)
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${context.l10n.trackCountLabel(trackCount)} · '
                      '${context.l10n.brwOnlyModifiedFieldsWritten}',
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    if (_submitError != null) ...[
                      _InlineErrorBanner(message: _submitError!),
                      const SizedBox(height: AppTokens.spaceMd),
                    ],
                    TextField(
                      controller: _albumCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.tagEditorAlbumTitle,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    TextField(
                      controller: _albumArtistCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.tagEditorAlbumArtists,
                        helperText: context.l10n.brwSeparateArtistsHint,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    TextField(
                      controller: _trackArtistCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.brwTrackArtistsBatchOverride,
                        helperText: context.l10n.brwLeaveBlankKeepTrackArtists,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _genreCtrl,
                            enabled: !busy,
                            decoration: InputDecoration(
                              labelText: context.l10n.tagEditorGenre,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceSm),
                        Expanded(
                          child: TextField(
                            controller: _yearCtrl,
                            enabled: !busy,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              labelText: context.l10n.trackInfoYear,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    TextField(
                      controller: _labelCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.tagEditorLabel,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    _ExplicitStatusField(
                      value: _explicitStatus,
                      enabled: !busy,
                      onChanged: (v) => setState(() => _explicitStatus = v),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        if (!_loading && _loadError == null)
          OutlinedButton.icon(
            onPressed: busy ? null : _enqueueBeets,
            icon: _enqueueing
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.sparkles, size: 15),
            label: Text(context.l10n.tagEditorAutoTagAlbumBeets),
          ),
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: (_loading || _loadError != null || busy) ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.l10n.commonSave),
        ),
      ],
    );
  }
}

// =============================================================================
// Artist Tag Editor Dialog
// =============================================================================

class _ArtistTagEditorDialog extends ConsumerStatefulWidget {
  const _ArtistTagEditorDialog({
    required this.artistId,
    this.initialName,
  });

  final String artistId;
  final String? initialName;

  @override
  ConsumerState<_ArtistTagEditorDialog> createState() =>
      _ArtistTagEditorDialogState();
}

class _ArtistTagEditorDialogState
    extends ConsumerState<_ArtistTagEditorDialog> {
  final _nameCtrl = TextEditingController();

  EditableArtistTags? _tags;
  bool _updateTrackArtists = true;
  bool _updateAlbumArtists = true;
  bool _loading = true;
  bool _saving = false;
  bool _enqueueing = false;
  String? _loadError;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() {
        _loading = false;
        _loadError = context.l10n.brwNoActiveServerConnection;
      });
      return;
    }
    try {
      final tags = await client.getArtistTags(widget.artistId);
      if (!mounted) return;
      _tags = tags;
      _nameCtrl.text = tags.name;
      setState(() => _loading = false);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.toString();
      });
    }
  }

  Future<void> _save() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final newName = _nameCtrl.text.trim();
    if (newName.isEmpty) {
      setState(() => _submitError = context.l10n.brwArtistNameEmpty);
      return;
    }
    if (!_updateTrackArtists && !_updateAlbumArtists) {
      setState(
        () => _submitError = context.l10n.brwSelectAtLeastOneTagField,
      );
      return;
    }

    setState(() {
      _saving = true;
      _submitError = null;
    });
    try {
      final result = await client.renameArtistTags(
        widget.artistId,
        newName: newName,
        updateTrackArtists: _updateTrackArtists,
        updateAlbumArtists: _updateAlbumArtists,
      );
      if (!mounted) return;
      invalidateTagCaches(ref, artistId: widget.artistId);
      final msg = result.failed > 0
          ? context.l10n.brwUpdatedTracksFailed(result.updated, result.failed)
          : context.l10n.brwRenamedArtistAcrossTracks(result.updated);
      _showTagSnackBar(context, msg);
      Navigator.of(context).pop(true);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _submitError = e.toString();
      });
    }
  }

  Future<void> _enqueueBeets() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    setState(() {
      _enqueueing = true;
      _submitError = null;
    });
    try {
      final res = await client.enqueueLibraryForTagger(
        artistId: widget.artistId,
      );
      if (!mounted) return;
      setState(() => _enqueueing = false);
      _showBeetsQueuedSnackBar(context, res.count > 0 ? res.count : 1);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _enqueueing = false;
        _submitError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enqueueing = false;
        _submitError = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final busy = _saving || _enqueueing;
    final heading = (widget.initialName?.isNotEmpty == true)
        ? context.l10n.brwEditArtistTagsNamed(widget.initialName!)
        : context.l10n.brwEditArtistTags;
    final albumCount = _tags?.albumCount ?? 0;
    final songCount = _tags?.songCount ?? 0;

    return AlertDialog(
      backgroundColor: c.elevated,
      title: Row(
        children: [
          Icon(LucideIcons.tags, size: 18, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              heading,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            : _loadError != null
            ? _DialogLoadError(message: _loadError!, onRetry: _load)
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${context.l10n.albumCountLabel(albumCount)} · '
                      '${context.l10n.trackCountLabel(songCount)}',
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    if (_submitError != null) ...[
                      _InlineErrorBanner(message: _submitError!),
                      const SizedBox(height: AppTokens.spaceMd),
                    ],
                    TextField(
                      controller: _nameCtrl,
                      enabled: !busy,
                      decoration: InputDecoration(
                        labelText: context.l10n.tagEditorNewArtistName,
                      ),
                    ),
                    const SizedBox(height: AppTokens.spaceSm),
                    CheckboxListTile(
                      value: _updateTrackArtists,
                      enabled: !busy,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(context.l10n.brwUpdateTrackArtists),
                      onChanged: (v) =>
                          setState(() => _updateTrackArtists = v ?? false),
                    ),
                    CheckboxListTile(
                      value: _updateAlbumArtists,
                      enabled: !busy,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(context.l10n.brwUpdateAlbumArtists),
                      onChanged: (v) =>
                          setState(() => _updateAlbumArtists = v ?? false),
                    ),
                    const SizedBox(height: AppTokens.spaceXs),
                    Text(
                      context.l10n.brwCoArtistsPreserved,
                      style: TextStyle(color: c.dim, fontSize: 12),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        if (!_loading && _loadError == null)
          OutlinedButton.icon(
            onPressed: busy ? null : _enqueueBeets,
            icon: _enqueueing
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.sparkles, size: 15),
            label: Text(context.l10n.tagEditorAutoTagArtistBeets),
          ),
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(false),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: (_loading || _loadError != null || busy) ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.l10n.commonSave),
        ),
      ],
    );
  }
}

class _DialogLoadError extends StatelessWidget {
  const _DialogLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.circleAlert, size: 28, color: c.err),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: c.dim, fontSize: 13),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 15),
            label: Text(context.l10n.commonRetry),
          ),
        ],
      ),
    );
  }
}

class _InlineErrorBanner extends StatelessWidget {
  const _InlineErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.err.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.err.withValues(alpha: 0.35)),
      ),
      child: Text(
        message,
        style: TextStyle(color: c.err, fontSize: 12.5),
      ),
    );
  }
}
