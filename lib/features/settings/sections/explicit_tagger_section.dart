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
                      label: l10n.setATagExplicitStatExplicit(
                        st.explicitTracks,
                      ),
                      color: c.accent,
                    ),
                    _ExplicitStatChip(
                      label: l10n.setATagExplicitStatClean(st.cleanTracks),
                      color: c.ok,
                    ),
                    _ExplicitStatChip(
                      label: l10n.setATagExplicitStatUntagged(
                        st.untaggedTracks,
                      ),
                      color: c.dim,
                    ),
                  ],
                ),
              ],
              if (showProgress) ...[
                const SizedBox(height: 12),
                Row(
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
                    const Spacer(),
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
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
