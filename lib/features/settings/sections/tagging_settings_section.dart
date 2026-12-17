import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_client.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/theme/tokens.dart';
import '../../library/tag_editor_dialog.dart';
import '../../upload/upload_sheet.dart';
import '../settings_widgets.dart';

enum _LibraryTagFilter {
  songs('Songs'),
  albums('Albums'),
  artists('Artists');

  const _LibraryTagFilter(this.label);

  final String label;
}

/// Settings section for Onzoku tagging workflows:
/// - Import Tagging & Uploads (upload dialog + Beets tagging review queue)
/// - Existing Library Tagging (search songs, albums, or artists to edit or auto-tag)
/// - Server Tagger Settings shortcut for admins
class TaggingSettingsSection extends ConsumerStatefulWidget {
  const TaggingSettingsSection({super.key});

  @override
  ConsumerState<TaggingSettingsSection> createState() =>
      _TaggingSettingsSectionState();
}

class _TaggingSettingsSectionState
    extends ConsumerState<TaggingSettingsSection> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _searchDebounce;

  TaggerStatus? _status;
  List<TaggerQueueItem> _queue = const [];
  bool _loadingTagger = true;
  String? _taggerError;
  String? _actionError;
  String? _loadedServerId;
  final Set<String> _busyQueueItems = <String>{};
  final Map<String, String> _selectedCandidates = <String, String>{};
  final Map<String, bool> _expandedDiffItems = <String, bool>{};
  final Set<String> _showUnchangedTagItems = <String>{};

  _LibraryTagFilter _filter = _LibraryTagFilter.songs;
  String _searchQuery = '';
  bool _searching = false;
  String? _searchError;
  SearchResult? _searchResult;
  final Set<String> _enqueuingKeys = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadTagger());
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _beetsReady =>
      _status?.installed == true && _status?.installing != true;

  Future<void> _loadTagger() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    _loadedServerId = srv?.id;
    if (srv == null || !srv.isOnzoku || client == null) {
      if (mounted) {
        setState(() {
          _loadingTagger = false;
          _status = null;
          _queue = const [];
          _taggerError = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _loadingTagger = true;
        _taggerError = null;
      });
    }

    try {
      final results = await Future.wait<Object>([
        client.getTaggerStatus(),
        client.getTaggerQueue(),
      ]);
      if (!mounted) return;
      setState(() {
        _status = results[0] as TaggerStatus;
        _queue = results[1] as List<TaggerQueueItem>;
        _loadingTagger = false;
        _taggerError = null;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingTagger = false;
        _taggerError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingTagger = false;
        _taggerError = '$e';
      });
    }
  }

  Future<void> _openUploadDialog() async {
    await showUploadDialog(context, ref);
    if (mounted) {
      await _loadTagger();
    }
  }

  Future<void> _applyQueueItem(
    TaggerQueueItem item,
    TaggerCandidate? candidate,
  ) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyQueueItems.contains(item.id)) return;
    setState(() {
      _busyQueueItems.add(item.id);
      _actionError = null;
    });
    try {
      await client.applyTagger(
        queueId: item.id,
        candidateId: candidate?.id,
      );
      if (!mounted) return;
      invalidateTagCaches(ref);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Tags applied successfully')),
      );
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _actionError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyQueueItems.remove(item.id));
    }
  }

  Future<void> _skipQueueItem(TaggerQueueItem item) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyQueueItems.contains(item.id)) return;
    setState(() {
      _busyQueueItems.add(item.id);
      _actionError = null;
    });
    try {
      await client.skipTagger(item.id);
      if (!mounted) return;
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _actionError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyQueueItems.remove(item.id));
    }
  }

  Future<void> _deleteQueueItem(TaggerQueueItem item) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyQueueItems.contains(item.id)) return;
    setState(() {
      _busyQueueItems.add(item.id);
      _actionError = null;
    });
    try {
      await client.deleteTaggerQueueItem(item.id);
      if (!mounted) return;
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _actionError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyQueueItems.remove(item.id));
    }
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    setState(() {
      _searchQuery = raw;
      if (raw.trim().isEmpty) {
        _searching = false;
        _searchError = null;
        _searchResult = null;
      }
    });
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(_runSearch(trimmed)),
    );
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (mounted) {
        setState(() {
          _searching = false;
          _searchError = null;
          _searchResult = null;
        });
      }
      return;
    }

    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    if (mounted) {
      setState(() {
        _searching = true;
        _searchError = null;
      });
    }
    try {
      final result = await client.search3(
        trimmed,
        songCount: 10,
        albumCount: 8,
        artistCount: 8,
      );
      if (!mounted || _searchCtrl.text.trim() != trimmed) return;
      setState(() {
        _searchResult = result;
        _searching = false;
        _searchError = null;
      });
    } on SubsonicException catch (e) {
      if (!mounted || _searchCtrl.text.trim() != trimmed) return;
      setState(() {
        _searching = false;
        _searchError = e.message;
      });
    } catch (e) {
      if (!mounted || _searchCtrl.text.trim() != trimmed) return;
      setState(() {
        _searching = false;
        _searchError = '$e';
      });
    }
  }

  Future<void> _enqueueLibraryItem({
    required String key,
    required String label,
    List<String>? songIds,
    String? albumId,
    String? artistId,
  }) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _enqueuingKeys.contains(key)) return;
    setState(() {
      _enqueuingKeys.add(key);
      _actionError = null;
    });
    try {
      final res = await client.enqueueLibraryForTagger(
        songIds: songIds,
        albumId: albumId,
        artistId: artistId,
      );
      if (!mounted) return;
      final count = res.count > 0 ? res.count : 1;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Queued "$label" ($count ${count == 1 ? 'item' : 'items'}) for Beets auto-tagging',
          ),
        ),
      );
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Auto-tag failed: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Auto-tag failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _enqueuingKeys.remove(key));
    }
  }

  (String, Color) _beetsStatusBadge(BuildContext context) {
    final c = context.colors;
    if (_loadingTagger && _status == null) {
      return ('Checking…', c.dim);
    }
    final status = _status;
    if (status == null) {
      return ('Not installed', c.dim);
    }
    if (status.installing) {
      return ('Installing…', c.warn);
    }
    if (!status.installed) {
      return ('Not installed', c.dim);
    }
    if (!status.config.enabled) {
      return ('Disabled', c.warn);
    }
    return ('Ready', c.ok);
  }

  String _queueItemTitle(TaggerQueueItem item) {
    if (item.label.trim().isNotEmpty) return item.label.trim();
    if (item.sourceDir.isNotEmpty) {
      final segments = item.sourceDir
          .split('/')
          .where((s) => s.isNotEmpty)
          .toList();
      if (segments.isNotEmpty) return segments.last;
    }
    if (item.currentTags.isNotEmpty) {
      final first = item.currentTags.first;
      if (first.album.isNotEmpty) return first.album;
      if (first.title.isNotEmpty) return first.title;
    }
    if (item.files.isNotEmpty) {
      return item.files.first.split('/').last;
    }
    return item.id;
  }

  String _queueItemSubtitle(TaggerQueueItem item) {
    final parts = <String>[
      '${item.files.length} ${item.files.length == 1 ? 'file' : 'files'}',
    ];
    if (item.currentTags.isNotEmpty) {
      final first = item.currentTags.first;
      final meta = [
        if (first.artist.isNotEmpty) first.artist,
        if (first.album.isNotEmpty) first.album,
        if (first.year > 0) '${first.year}',
      ].join(' · ');
      if (meta.isNotEmpty) {
        parts.add(meta);
      } else if (first.title.isNotEmpty) {
        parts.add(first.title);
      }
    } else if (item.files.isNotEmpty) {
      parts.add(item.files.first.split('/').last);
    }
    return parts.join(' · ');
  }

  Widget _buildPill({
    required String label,
    required Color color,
    Key? key,
    bool showDot = false,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueItemCard(BuildContext context, TaggerQueueItem item) {
    final c = context.colors;
    final busy = _busyQueueItems.contains(item.id);
    final selectedId =
        _selectedCandidates[item.id] ?? item.bestCandidate?.id ?? '';
    TaggerCandidate? activeCandidate;
    for (final cand in item.candidates) {
      if (cand.id == selectedId) {
        activeCandidate = cand;
        break;
      }
    }
    activeCandidate ??= item.bestCandidate;

    final statusColor = switch (item.status) {
      'applied' => c.ok,
      'pending_review' => c.warn,
      'error' => c.err,
      _ => c.dim,
    };

    return Container(
      key: Key('tagging-queue-item-${item.id}'),
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _queueItemTitle(item),
                          style: TextStyle(
                            color: c.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        _buildPill(
                          label: item.isLibraryItem ? 'Library' : 'Import',
                          color: item.isLibraryItem ? c.accent : c.ok,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _queueItemSubtitle(item),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildPill(
                label: item.status.replaceAll('_', ' ').toUpperCase(),
                color: statusColor,
              ),
            ],
          ),
          if (item.error.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              item.error,
              style: TextStyle(color: c.err, fontSize: 12),
            ),
          ],
          if (item.candidates.isNotEmpty) ...[
            const SizedBox(height: 10),
            if (item.candidates.length > 1) ...[
              DropdownButtonFormField<String>(
                key: ValueKey('candidate-select-${item.id}-${activeCandidate?.id}'),
                initialValue: activeCandidate?.id,
                isExpanded: true,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Beets match candidate',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                items: [
                  for (var i = 0; i < item.candidates.length; i++)
                    DropdownMenuItem(
                      value: item.candidates[i].id,
                      child: Text(
                        '${item.candidates[i].album.isNotEmpty ? item.candidates[i].album : 'Match ${i + 1}'}'
                        '${item.candidates[i].artist.isNotEmpty ? ' — ${item.candidates[i].artist}' : ''}'
                        ' (${item.candidates[i].confidencePercent}%)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (v) {
                        if (v != null) {
                          setState(() => _selectedCandidates[item.id] = v);
                        }
                      },
              ),
              const SizedBox(height: 8),
            ],
            if (activeCandidate != null)
              _buildCandidatePreview(context, item, activeCandidate),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!item.isLibraryItem)
                TextButton.icon(
                  onPressed: busy ? null : () => unawaited(_deleteQueueItem(item)),
                  icon: Icon(LucideIcons.trash2, size: 14, color: c.err),
                  label: Text('Delete', style: TextStyle(color: c.err)),
                ),
              if (item.status == 'pending_review' || item.isLibraryItem)
                OutlinedButton.icon(
                  onPressed: busy ? null : () => unawaited(_skipQueueItem(item)),
                  icon: const Icon(LucideIcons.skipForward, size: 14),
                  label: const Text('Skip'),
                ),
              if (item.status == 'pending_review')
                FilledButton.icon(
                  onPressed: busy || activeCandidate == null
                      ? null
                      : () => unawaited(_applyQueueItem(item, activeCandidate)),
                  icon: busy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.check, size: 15),
                  label: const Text('Apply'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static List<({String field, String before, String after, bool changed})>
  _computeTrackTagDiffs(TaggerTrackMatch match) {
    final b = match.before;
    final a = match.after;

    String fmtNumPair(int val, int total) {
      if (val <= 0 && total <= 0) return '';
      if (total > 0) return '$val/$total';
      return '$val';
    }

    String fmtYear(int y) => y > 0 ? '$y' : '';

    String shortId(String id) =>
        id.length > 13 ? '${id.substring(0, 8)}…${id.substring(id.length - 4)}' : id;

    final entries = <(String, String, String)>[
      ('Title', b.title.trim(), a.title.trim()),
      ('Artist', b.artist.trim(), a.artist.trim()),
      ('Album', b.album.trim(), a.album.trim()),
      ('Album Artist', b.albumArtist.trim(), a.albumArtist.trim()),
      ('Year', fmtYear(b.year), fmtYear(a.year)),
      ('Track', fmtNumPair(b.track, b.trackTotal), fmtNumPair(a.track, a.trackTotal)),
      ('Disc', fmtNumPair(b.disc, b.discTotal), fmtNumPair(a.disc, a.discTotal)),
      ('Genre', b.genre.trim(), a.genre.trim()),
      (
        'MB Track ID',
        shortId(b.mbRecordingId.trim()),
        shortId(a.mbRecordingId.trim()),
      ),
      (
        'MB Release ID',
        shortId(b.mbReleaseId.trim()),
        shortId(a.mbReleaseId.trim()),
      ),
    ];

    return [
      for (final (field, before, after) in entries)
        if (before.isNotEmpty || after.isNotEmpty)
          (
            field: field,
            before: before,
            after: after,
            changed: before != after,
          ),
    ];
  }

  Widget _buildCandidatePreview(
    BuildContext context,
    TaggerQueueItem item,
    TaggerCandidate candidate,
  ) {
    final c = context.colors;
    final tracks = candidate.tracks;
    final trackDiffs = [
      for (final t in tracks) _computeTrackTagDiffs(t),
    ];
    var totalChangedFields = 0;
    var tracksWithChanges = 0;
    for (var i = 0; i < tracks.length; i++) {
      final changedCount = trackDiffs[i].where((d) => d.changed).length;
      final pathChanged =
          tracks[i].destPath.isNotEmpty &&
          tracks[i].sourcePath.isNotEmpty &&
          !tracks[i].sourcePath.endsWith(tracks[i].destPath);
      if (changedCount > 0 || pathChanged) {
        tracksWithChanges++;
      }
      totalChangedFields += changedCount;
    }

    final isExpanded =
        _expandedDiffItems[item.id] ??
        (item.status == 'pending_review' && tracks.isNotEmpty);
    final showAllFields = _showUnchangedTagItems.contains(item.id);

    final metaDetails = <String>[
      '${candidate.confidencePercent}% match',
      if (candidate.dataSource.isNotEmpty) candidate.dataSource,
      if (candidate.trackCount > 0) '${candidate.trackCount} tracks',
      if (candidate.country.isNotEmpty) candidate.country,
      if (candidate.media.isNotEmpty) candidate.media,
      if (candidate.label.isNotEmpty) candidate.label,
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.elevated.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.line.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        if (candidate.album.isNotEmpty) candidate.album,
                        if (candidate.artist.isNotEmpty) candidate.artist,
                        if (candidate.year > 0) '${candidate.year}',
                      ].join(' · '),
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaDetails.join(' · '),
                      style: TextStyle(color: c.dim, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (tracks.isNotEmpty) ...[
                const SizedBox(width: 8),
                _buildPill(
                  label: totalChangedFields > 0
                      ? '$totalChangedFields ${totalChangedFields == 1 ? 'change' : 'changes'} ($tracksWithChanges/${tracks.length})'
                      : 'No tag changes',
                  color: totalChangedFields > 0 ? c.accent : c.ok,
                ),
              ],
            ],
          ),
          if (tracks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  onTap: () => setState(() {
                    _expandedDiffItems[item.id] = !isExpanded;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isExpanded
                              ? LucideIcons.chevronDown
                              : LucideIcons.chevronRight,
                          size: 14,
                          color: c.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isExpanded
                              ? 'Hide track changes (${tracks.length})'
                              : 'Show track changes (${tracks.length})',
                          style: TextStyle(
                            color: c.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (isExpanded)
                  InkWell(
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    onTap: () => setState(() {
                      if (showAllFields) {
                        _showUnchangedTagItems.remove(item.id);
                      } else {
                        _showUnchangedTagItems.add(item.id);
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        showAllFields ? 'Changes only' : 'Show all tags',
                        style: TextStyle(
                          color: c.dim,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (isExpanded) ...[
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 360),
                decoration: BoxDecoration(
                  color: c.bg.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(color: c.line.withValues(alpha: 0.65)),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  primary: false,
                  padding: const EdgeInsets.all(8),
                  itemCount: tracks.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 12,
                    color: c.line.withValues(alpha: 0.45),
                  ),
                  itemBuilder: (context, idx) => _buildTrackDiffEntry(
                    context,
                    tracks[idx],
                    trackDiffs[idx],
                    showAllFields: showAllFields,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTrackDiffEntry(
    BuildContext context,
    TaggerTrackMatch match,
    List<({String field, String before, String after, bool changed})> diffs, {
    required bool showAllFields,
  }) {
    final c = context.colors;
    final changedDiffs = diffs.where((d) => d.changed).toList(growable: false);
    final visibleDiffs = showAllFields ? diffs : changedDiffs;
    final fileName = match.before.filename.isNotEmpty
        ? match.before.filename
        : match.sourcePath.split('/').last;
    final trackNum = match.after.track > 0
        ? match.after.track
        : match.before.track;
    final discNum = match.after.disc > 0 ? match.after.disc : match.before.disc;
    final trackPrefix = discNum > 1 && trackNum > 0
        ? 'D$discNum·${trackNum.toString().padLeft(2, '0')}'
        : trackNum > 0
        ? trackNum.toString().padLeft(2, '0')
        : '—';
    final displayTitle = match.after.title.isNotEmpty
        ? match.after.title
        : (match.before.title.isNotEmpty ? match.before.title : fileName);
    final trackMatchPct = ((1.0 - match.distance) * 100).round().clamp(0, 100);
    final showMove =
        match.destPath.isNotEmpty &&
        match.sourcePath.isNotEmpty &&
        !match.sourcePath.endsWith(match.destPath);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                trackPrefix,
                style: TextStyle(
                  color: c.dim,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              changedDiffs.isEmpty
                  ? 'Unchanged · $trackMatchPct%'
                  : '${changedDiffs.length} ${changedDiffs.length == 1 ? 'tag' : 'tags'} · $trackMatchPct%',
              style: TextStyle(
                color: changedDiffs.isEmpty ? c.dim : c.warn,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        if (fileName.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            showMove ? '$fileName → ${match.destPath}' : fileName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: showMove ? c.accent.withValues(alpha: 0.9) : c.faint,
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
        ],
        if (visibleDiffs.isNotEmpty) ...[
          const SizedBox(height: 6),
          for (final d in visibleDiffs)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      d.field,
                      style: TextStyle(
                        color: d.changed ? c.dim : c.faint,
                        fontSize: 11,
                        fontWeight: d.changed
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  Expanded(
                    child: d.changed
                        ? Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: d.before.isEmpty
                                      ? '(empty)'
                                      : d.before,
                                  style: TextStyle(
                                    color: d.before.isEmpty
                                        ? c.faint
                                        : c.err.withValues(alpha: 0.88),
                                    fontSize: 11.5,
                                    decoration: d.before.isEmpty
                                        ? null
                                        : TextDecoration.lineThrough,
                                    decorationColor: c.err.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                                TextSpan(
                                  text: '  →  ',
                                  style: TextStyle(
                                    color: c.faint,
                                    fontSize: 11,
                                  ),
                                ),
                                TextSpan(
                                  text: d.after.isEmpty ? '(clear)' : d.after,
                                  style: TextStyle(
                                    color: d.after.isEmpty ? c.warn : c.ok,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Text(
                            d.after,
                            style: TextStyle(
                              color: c.dim,
                              fontSize: 11.5,
                            ),
                          ),
                  ),
                ],
              ),
            ),
        ] else if (changedDiffs.isEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'All existing tags already match this release.',
            style: TextStyle(color: c.faint, fontSize: 11),
          ),
        ],
      ],
    );
  }

  Widget _buildLibraryResultRow({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required String enqueueKey,
    required VoidCallback onEditTags,
    required VoidCallback onAutoTag,
  }) {
    final c = context.colors;
    final enqueuing = _enqueuingKeys.contains(enqueueKey);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: c.dim),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.dim, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: onEditTags,
                icon: const Icon(LucideIcons.tags, size: 14),
                label: const Text('Edit tags'),
              ),
              FilledButton.tonalIcon(
                onPressed: (_beetsReady && !enqueuing) ? onAutoTag : null,
                icon: enqueuing
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.sparkles, size: 14),
                label: const Text('Auto-tag'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(BuildContext context) {
    final c = context.colors;
    if (_searching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (_searchError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          _searchError!,
          style: TextStyle(color: c.err, fontSize: 12.5),
        ),
      );
    }
    if (_searchQuery.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Search for a song, album, or artist to edit tags or send to Beets.',
          style: TextStyle(color: c.dim, fontSize: 12.5),
        ),
      );
    }

    final result = _searchResult;
    if (result == null) return const SizedBox.shrink();

    final rows = <Widget>[];
    switch (_filter) {
      case _LibraryTagFilter.songs:
        for (final track in result.songs) {
          final subtitle = [
            if (track.formattedArtist.isNotEmpty) track.formattedArtist,
            if (track.album.isNotEmpty) track.album,
            if (track.year > 0) '${track.year}',
          ].join(' · ');
          rows.add(
            _buildLibraryResultRow(
              context: context,
              icon: LucideIcons.music,
              title: track.title,
              subtitle: subtitle,
              enqueueKey: 'song:${track.id}',
              onEditTags: () async {
                final saved = await showSongTagEditorDialog(
                  context,
                  ref,
                  songId: track.id,
                  initialTitle: track.title,
                  albumId: track.albumId,
                  artistId: track.artistId,
                );
                if (saved && mounted) {
                  await _runSearch(_searchCtrl.text.trim());
                }
              },
              onAutoTag: () => unawaited(
                _enqueueLibraryItem(
                  key: 'song:${track.id}',
                  label: track.title,
                  songIds: [track.id],
                ),
              ),
            ),
          );
        }
      case _LibraryTagFilter.albums:
        for (final album in result.albums) {
          final subtitle = [
            if (album.formattedArtist.isNotEmpty) album.formattedArtist,
            if (album.year > 0) '${album.year}',
            if (album.songCount > 0)
              '${album.songCount} ${album.songCount == 1 ? 'track' : 'tracks'}',
          ].join(' · ');
          rows.add(
            _buildLibraryResultRow(
              context: context,
              icon: LucideIcons.disc3,
              title: album.name,
              subtitle: subtitle,
              enqueueKey: 'album:${album.id}',
              onEditTags: () async {
                final saved = await showAlbumTagEditorDialog(
                  context,
                  ref,
                  albumId: album.id,
                  initialName: album.name,
                );
                if (saved && mounted) {
                  await _runSearch(_searchCtrl.text.trim());
                }
              },
              onAutoTag: () => unawaited(
                _enqueueLibraryItem(
                  key: 'album:${album.id}',
                  label: album.name,
                  albumId: album.id,
                ),
              ),
            ),
          );
        }
      case _LibraryTagFilter.artists:
        for (final artist in result.artists) {
          final subtitle =
              '${artist.albumCount} ${artist.albumCount == 1 ? 'album' : 'albums'}';
          rows.add(
            _buildLibraryResultRow(
              context: context,
              icon: LucideIcons.user,
              title: artist.name,
              subtitle: subtitle,
              enqueueKey: 'artist:${artist.id}',
              onEditTags: () async {
                final saved = await showArtistTagEditorDialog(
                  context,
                  ref,
                  artistId: artist.id,
                  initialName: artist.name,
                );
                if (saved && mounted) {
                  await _runSearch(_searchCtrl.text.trim());
                }
              },
              onAutoTag: () => unawaited(
                _enqueueLibraryItem(
                  key: 'artist:${artist.id}',
                  label: artist.name,
                  artistId: artist.id,
                ),
              ),
            ),
          );
        }
    }

    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          'No matching ${_filter.label.toLowerCase()} found for "${_searchQuery.trim()}".',
          style: TextStyle(color: c.dim, fontSize: 12.5),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SettingsHairline(),
          rows[i],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);
    final uploadSupported =
        ref.watch(uploadSupportedProvider).asData?.value ?? false;

    if (srv != null && srv.id != _loadedServerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadTagger());
      });
    }

    final (statusLabel, statusColor) = _beetsStatusBadge(context);
    final notInstalled =
        !_loadingTagger &&
        _status != null &&
        !_status!.installed &&
        !_status!.installing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          subheading: 'Import Tagging & Uploads',
          topPadding: 12,
          children: [
            if (uploadSupported)
              SettingsActionRow(
                icon: LucideIcons.upload,
                title: 'Upload music',
                subtitle: 'Send audio files or archives to import and tag',
                onTap: () => unawaited(_openUploadDialog()),
              ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Beets Tagging Queue',
                              style: TextStyle(
                                color: c.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            _buildPill(
                              key: const Key('tagging-beets-status-badge'),
                              label: statusLabel,
                              color: statusColor,
                              showDot: true,
                            ),
                            Text(
                              '${_queue.length} ${_queue.length == 1 ? 'item' : 'items'}',
                              style: TextStyle(color: c.dim, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        key: const Key('tagging-queue-refresh-button'),
                        tooltip: 'Refresh tagging queue',
                        visualDensity: VisualDensity.compact,
                        onPressed: _loadingTagger
                            ? null
                            : () => unawaited(_loadTagger()),
                        icon: _loadingTagger
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                LucideIcons.refreshCw,
                                size: 15,
                                color: c.dim,
                              ),
                      ),
                    ],
                  ),
                  if (_taggerError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.err.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(
                          color: c.err.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _taggerError!,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
                    ),
                  ],
                  if (_actionError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.err.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(
                          color: c.err.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _actionError!,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
                    ),
                  ],
                  if (notInstalled) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Beets is not installed on this server yet. '
                            'You can still edit tags manually below, or install Beets for automatic matching.',
                            style: TextStyle(
                              color: c.dim,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                          if (srv?.canOpenAdmin == true) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: () => context.push('/admin'),
                              icon: const Icon(LucideIcons.shield, size: 14),
                              label: const Text('Open Server Admin'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (_loadingTagger && _queue.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_queue.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No items in the tagging queue.',
                        style: TextStyle(color: c.dim, fontSize: 12.5),
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _queue.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _buildQueueItemCard(context, _queue[i]),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        SettingsEditorialList(
          subheading: 'Existing Library Tagging',
          topPadding: 24,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('tagging-library-search-field'),
                    controller: _searchCtrl,
                    onChanged: _onSearchChanged,
                    onSubmitted: (v) => unawaited(_runSearch(v.trim())),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search songs, albums, or artists…',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 16,
                        color: c.dim,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchCtrl.clear();
                                _onSearchChanged('');
                              },
                              icon: Icon(
                                LucideIcons.x,
                                size: 15,
                                color: c.dim,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<_LibraryTagFilter>(
                    segments: [
                      for (final f in _LibraryTagFilter.values)
                        ButtonSegment<_LibraryTagFilter>(
                          value: f,
                          label: Text(_filterLabel(f)),
                        ),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (selection) {
                      if (selection.isNotEmpty) {
                        setState(() => _filter = selection.first);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  _buildSearchResults(context),
                ],
              ),
            ),
          ],
        ),
        if (srv?.canOpenAdmin == true)
          SettingsEditorialList(
            subheading: 'Server Tagger Settings',
            topPadding: 24,
            children: [
              SettingsActionRow(
                icon: LucideIcons.shield,
                iconColor: c.accent,
                title: 'Beets setup & path templates',
                subtitle:
                    'Manage Beets installation, auto-tag config, and path templates',
                onTap: () => context.push('/admin'),
              ),
            ],
          ),
      ],
    );
  }

  String _filterLabel(_LibraryTagFilter f) {
    final res = _searchResult;
    if (res == null) return f.label;
    final count = switch (f) {
      _LibraryTagFilter.songs => res.songs.length,
      _LibraryTagFilter.albums => res.albums.length,
      _LibraryTagFilter.artists => res.artists.length,
    };
    return '${f.label} ($count)';
  }
}
