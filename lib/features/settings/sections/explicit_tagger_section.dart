import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_client.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/theme/tokens.dart';
import '../../library/tag_editor_dialog.dart';
import '../settings_widgets.dart';

/// Admin panel inside Settings -> Tagging for Onzoku's automatic explicit song
/// tagger (Deezer ISRC/search + iTunes fallback, optional audio file writeback,
/// and album explicit rollup).
class ExplicitTaggerSection extends ConsumerStatefulWidget {
  const ExplicitTaggerSection({super.key});

  @override
  ConsumerState<ExplicitTaggerSection> createState() =>
      _ExplicitTaggerSectionState();
}

class _ExplicitTaggerSectionState extends ConsumerState<ExplicitTaggerSection> {
  OnzokuExplicitTaggerStatus? _status;
  List<MusicFolder> _folders = const [];
  int? _selectedLibraryId;
  bool _writeTags = true;
  bool _force = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _infoMsg;
  String? _loadedServerId;
  bool _wasRunning = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadAll());
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _syncPoll() {
    final active = _status?.running == true;
    if (active && _pollTimer == null) {
      _pollTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => unawaited(_loadStatus(silent: true)),
      );
    } else if (!active && _pollTimer != null) {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  Future<void> _loadAll() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    _loadedServerId = srv?.id;
    if (srv == null || !srv.isOnzoku || !srv.canOpenAdmin || client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _status = null;
          _folders = const [];
          _selectedLibraryId = null;
          _error = null;
        });
      }
      _syncPoll();
      return;
    }

    if (mounted) {
      setState(() {
        _loading = _status == null;
        _error = null;
      });
    }

    List<MusicFolder> folders = _folders;
    try {
      folders = await client.getMusicFolders();
    } catch (_) {
      // Optional; defaults to all libraries.
    }

    if (!mounted) return;
    final validSelected =
        _selectedLibraryId != null &&
        folders.any((f) => int.tryParse(f.id) == _selectedLibraryId);
    setState(() {
      _folders = folders;
      if (!validSelected) _selectedLibraryId = null;
    });

    await _loadStatus();
  }

  Future<void> _loadStatus({bool silent = false}) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    if (!silent && mounted) {
      setState(() {
        _loading = _status == null;
        _error = null;
      });
    }
    try {
      final st = await client.getExplicitTaggerStatus(
        libraryId: _selectedLibraryId,
      );
      if (!mounted) return;
      final justFinished = _wasRunning && !st.running;
      _wasRunning = st.running;
      setState(() {
        _status = st;
        _loading = false;
        _error = null;
      });
      _syncPoll();
      if (justFinished && (st.taggedExplicit > 0 || st.taggedClean > 0)) {
        invalidateTagCaches(ref);
      }
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _error = e.message;
      });
      _syncPoll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _error = '$e';
      });
      _syncPoll();
    }
  }

  void _selectLibrary(int? libraryId) {
    if (_selectedLibraryId == libraryId) return;
    setState(() {
      _selectedLibraryId = libraryId;
      _infoMsg = null;
    });
    unawaited(_loadStatus());
  }

  Future<void> _start() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busy) return;
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
      _infoMsg = null;
    });
    try {
      final st = await client.startExplicitTagger(
        libraryId: _selectedLibraryId,
        force: _force,
        writeTags: _writeTags,
      );
      if (!mounted) return;
      _wasRunning = st.running;
      setState(() {
        _status = st;
        _busy = false;
        _infoMsg = l10n.setATagExplicitStarted;
      });
      _syncPoll();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$e';
      });
    }
  }

  Future<void> _cancel() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busy) return;
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final st = await client.cancelExplicitTagger(
        libraryId: _selectedLibraryId,
      );
      if (!mounted) return;
      setState(() {
        _status = st;
        _busy = false;
        _infoMsg = l10n.setATagExplicitCancelled;
      });
      _syncPoll();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$e';
      });
    }
  }

  Future<void> _openTracksSheet({required String initialStatus}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ExplicitTracksSheet(
        initialStatus: initialStatus,
        libraryId: _selectedLibraryId,
        writeTags: _writeTags,
        onStatusUpdated: (updated) {
          if (!mounted) return;
          setState(() => _status = updated);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);

    if (srv == null || !srv.isOnzoku || !srv.canOpenAdmin) {
      return const SizedBox.shrink();
    }

    if (srv.id != _loadedServerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadAll());
      });
    }

    final st = _status;
    final running = st?.running == true;
    final selectableFolders = <(int, String)>[
      for (final f in _folders)
        if (int.tryParse(f.id) case final id?) (id, f.name),
    ];

    final showProgress = st != null && (running || st.total > 0);
    final double? progressValue = st != null && st.total > 0
        ? (st.processed / st.total).clamp(0.0, 1.0)
        : null;

    return SettingsEditorialList(
      key: const Key('settings-explicit-tagger-section'),
      subheading: l10n.setATagExplicitHeading,
      topPadding: 24,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      l10n.setATagExplicitDescription,
                      style: TextStyle(color: c.dim, fontSize: 12.5, height: 1.4),
                    ),
                  ),
                  IconButton(
                    key: const Key('settings-explicit-tagger-refresh'),
                    tooltip: l10n.setAIntRefreshTooltip,
                    visualDensity: VisualDensity.compact,
                    onPressed: _busy ? null : () => unawaited(_loadAll()),
                    icon: _loading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            LucideIcons.refreshCw,
                            size: 15,
                            color: c.dim,
                          ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.err.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.err.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: c.err, fontSize: 12.5),
                  ),
                ),
              ],
              if (_infoMsg != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentDim,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.accentLine),
                  ),
                  child: Text(
                    _infoMsg!,
                    style: TextStyle(color: c.accent, fontSize: 12.5),
                  ),
                ),
              ],
              if (selectableFolders.length > 1) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      l10n.setALibraryScope,
                      style: TextStyle(
                        color: c.dim,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 12),
                    DropdownButton<int?>(
                      key: const Key('settings-explicit-library-picker'),
                      value: _selectedLibraryId,
                      items: [
                        DropdownMenuItem<int?>(
                          value: null,
                          child: Text(l10n.setAAllMyLibraries),
                        ),
                        for (final (id, name) in selectableFolders)
                          DropdownMenuItem<int?>(
                            value: id,
                            child: Text(
                              name.isNotEmpty
                                  ? name
                                  : l10n.setALibraryNumber(id),
                            ),
                          ),
                      ],
                      onChanged: _busy || running ? null : _selectLibrary,
                    ),
                  ],
                ),
              ],
              if (st != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _ExplicitStatChip(
                      key: const Key('settings-explicit-stat-explicit'),
                      label: l10n.setATagExplicitStatExplicit(
                        st.explicitTracks,
                      ),
                      color: c.accent,
                      onTap: () => unawaited(
                        _openTracksSheet(initialStatus: 'explicit'),
                      ),
                    ),
                    _ExplicitStatChip(
                      key: const Key('settings-explicit-stat-clean'),
                      label: l10n.setATagExplicitStatClean(st.cleanTracks),
                      color: c.ok,
                      onTap: () => unawaited(
                        _openTracksSheet(initialStatus: 'clean'),
                      ),
                    ),
                    _ExplicitStatChip(
                      key: const Key('settings-explicit-stat-untagged'),
                      label: l10n.setATagExplicitStatUntagged(
                        st.untaggedTracks,
                      ),
                      color: c.dim,
                      showChevron: true,
                      onTap: () => unawaited(
                        _openTracksSheet(initialStatus: 'untagged'),
                      ),
                    ),
                  ],
                ),
              ],
              if (showProgress) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      running
                          ? l10n.setATagExplicitProgressRunning(
                              st.processed,
                              st.total,
                            )
                          : l10n.setATagExplicitProgressDone(
                              st.processed,
                              st.total,
                            ),
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      l10n.setATagExplicitRunSummary(
                        st.taggedExplicit,
                        st.taggedClean,
                        st.notFound,
                      ),
                      style: TextStyle(
                        color: c.dim,
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    key: const Key('settings-explicit-tagger-progress'),
                    value: progressValue,
                    minHeight: 5,
                  ),
                ),
                if (st.lastError.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    st.lastError,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.warn, fontSize: 11.5),
                  ),
                ],
              ],
              const SizedBox(height: 10),
              SwitchListTile.adaptive(
                key: const Key('settings-explicit-write-tags-switch'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  l10n.setATagExplicitWriteTagsTitle,
                  style: TextStyle(color: c.text, fontSize: 13.5),
                ),
                subtitle: Text(
                  l10n.setATagExplicitWriteTagsSubtitle,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _writeTags,
                onChanged: _busy || running
                    ? null
                    : (v) => setState(() => _writeTags = v),
              ),
              SwitchListTile.adaptive(
                key: const Key('settings-explicit-force-switch'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  l10n.setATagExplicitForceTitle,
                  style: TextStyle(color: c.text, fontSize: 13.5),
                ),
                subtitle: Text(
                  l10n.setATagExplicitForceSubtitle,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _force,
                onChanged: _busy || running
                    ? null
                    : (v) => setState(() => _force = v),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: AppTokens.spaceSm,
                runSpacing: AppTokens.spaceXs,
                children: [
                  FilledButton.icon(
                    key: const Key('settings-explicit-tagger-start'),
                    onPressed: _busy || running ? null : () => unawaited(_start()),
                    icon: const Icon(LucideIcons.shieldAlert, size: 15),
                    label: Text(l10n.setATagExplicitRunButton),
                  ),
                  if (running)
                    OutlinedButton.icon(
                      key: const Key('settings-explicit-tagger-stop'),
                      onPressed: _busy ? null : () => unawaited(_cancel()),
                      icon: Icon(LucideIcons.square, size: 14, color: c.err),
                      label: Text(
                        l10n.setATagExplicitStopButton,
                        style: TextStyle(color: c.err),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExplicitStatChip extends StatelessWidget {
  const _ExplicitStatChip({
    super.key,
    required this.label,
    required this.color,
    this.onTap,
    this.showChevron = false,
  });

  final String label;
  final Color color;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (showChevron) ...[
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronRight, size: 13, color: color),
          ],
        ],
      ),
    );
    if (onTap == null) return child;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: child,
      ),
    );
  }
}

class _ExplicitTracksSheet extends ConsumerStatefulWidget {
  const _ExplicitTracksSheet({
    required this.initialStatus,
    required this.libraryId,
    required this.writeTags,
    required this.onStatusUpdated,
  });

  final String initialStatus;
  final int? libraryId;
  final bool writeTags;
  final ValueChanged<OnzokuExplicitTaggerStatus> onStatusUpdated;

  @override
  ConsumerState<_ExplicitTracksSheet> createState() =>
      _ExplicitTracksSheetState();
}

class _ExplicitTracksSheetState extends ConsumerState<_ExplicitTracksSheet> {
  static const int _pageSize = 80;

  late String _status = widget.initialStatus;
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<OnzokuExplicitTrackItem> _tracks = const [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  final Set<String> _updatingIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load(reset: true));
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({required bool reset}) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final offset = reset ? 0 : _tracks.length;
    setState(() {
      if (reset) {
        _loading = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });
    try {
      final page = await client.listExplicitTaggerTracks(
        status: _status,
        libraryId: widget.libraryId,
        query: _searchCtrl.text.trim(),
        limit: _pageSize,
        offset: offset,
      );
      if (!mounted) return;
      setState(() {
        _tracks = reset ? page.tracks : [..._tracks, ...page.tracks];
        _total = page.total;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _error = '$e';
      });
    }
  }

  Future<void> _setStatus(OnzokuExplicitTrackItem item, String next) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _updatingIds.contains(item.id)) return;
    setState(() => _updatingIds.add(item.id));
    try {
      final updated = await client.setTrackExplicitStatus(
        trackId: item.id,
        explicitStatus: next,
        writeTags: widget.writeTags,
        libraryId: widget.libraryId,
      );
      if (!mounted) return;
      widget.onStatusUpdated(updated);
      invalidateTagCaches(ref);
      setState(() {
        _updatingIds.remove(item.id);
        final matchesFilter =
            (_status == 'untagged' && next.isEmpty) || _status == next;
        if (!matchesFilter) {
          _tracks = _tracks.where((t) => t.id != item.id).toList();
          if (_total > 0) _total--;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _updatingIds.remove(item.id));
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasMore = _tracks.length < _total;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      switch (_status) {
                        'explicit' => 'Explicit tracks ($_total)',
                        'clean' => 'Clean tracks ($_total)',
                        _ => 'Untagged tracks ($_total)',
                      },
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final opt in const [
                    ('untagged', 'Untagged'),
                    ('explicit', 'Explicit'),
                    ('clean', 'Clean'),
                  ])
                    ChoiceChip(
                      label: Text(opt.$2, style: const TextStyle(fontSize: 12)),
                      visualDensity: VisualDensity.compact,
                      selected: _status == opt.$1,
                      onSelected: (sel) {
                        if (!sel || _status == opt.$1) return;
                        setState(() => _status = opt.$1);
                        unawaited(_load(reset: true));
                      },
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(LucideIcons.search, size: 15, color: c.dim),
                  hintText: 'Filter by title, artist, or album…',
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(LucideIcons.x, size: 14),
                          onPressed: () {
                            _searchCtrl.clear();
                            unawaited(_load(reset: true));
                          },
                        )
                      : null,
                ),
                onChanged: (_) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 250), () {
                    if (mounted) unawaited(_load(reset: true));
                  });
                },
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(_error!, style: TextStyle(color: c.err)),
                      ),
                    )
                  : _tracks.isEmpty
                  ? Center(
                      child: Text(
                        'No tracks found',
                        style: TextStyle(color: c.dim, fontSize: 13),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: _tracks.length + (hasMore ? 1 : 0),
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: c.line),
                      itemBuilder: (context, idx) {
                        if (idx >= _tracks.length) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Center(
                              child: _loadingMore
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : OutlinedButton(
                                      onPressed: () =>
                                          unawaited(_load(reset: false)),
                                      child: Text(
                                        'Load more (${_tracks.length} / $_total)',
                                      ),
                                    ),
                            ),
                          );
                        }
                        final item = _tracks[idx];
                        final busy = _updatingIds.contains(item.id);
                        final subtitle = [
                          if (item.artist.isNotEmpty) item.artist,
                          if (item.album.isNotEmpty) item.album,
                        ].join(' · ');
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title.isNotEmpty
                                          ? item.title
                                          : item.path,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.text,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (subtitle.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: c.dim,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (busy)
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              else ...[
                                if (_status != 'explicit')
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () => unawaited(
                                      _setStatus(item, 'explicit'),
                                    ),
                                    child: const Text(
                                      'E',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                if (_status != 'explicit' && _status != 'clean')
                                  const SizedBox(width: 6),
                                if (_status != 'clean')
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    onPressed: () =>
                                        unawaited(_setStatus(item, 'clean')),
                                    child: const Text(
                                      'Clean',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
