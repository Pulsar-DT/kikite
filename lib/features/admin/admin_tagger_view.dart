import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

/// Admin tab for Onzoku's Beets Tagger: backend status, settings, and visual review queue.
class AdminTaggerTab extends StatefulWidget {
  const AdminTaggerTab({
    super.key,
    required this.client,
    required this.status,
    required this.queue,
    required this.onRefresh,
  });

  final SubsonicClient client;
  final TaggerStatus? status;
  final List<TaggerQueueItem> queue;
  final Future<void> Function() onRefresh;

  @override
  State<AdminTaggerTab> createState() => _AdminTaggerTabState();
}

class _AdminTaggerTabState extends State<AdminTaggerTab> {
  late TaggerConfig _draft;
  late TextEditingController _pathTemplateCtrl;
  bool _dirty = false;
  bool _saving = false;
  bool _installingAction = false;
  bool _previewing = false;
  List<String> _previewSamples = const [];
  final Set<String> _busyItems = <String>{};
  final Map<String, String> _selectedCandidates = <String, String>{};
  String? _actionError;
  Timer? _installPollTimer;

  @override
  void initState() {
    super.initState();
    _draft = widget.status?.config ?? const TaggerConfig();
    _pathTemplateCtrl = TextEditingController(text: _draft.pathTemplate);
    _syncInstallPoll();
  }

  @override
  void didUpdateWidget(covariant AdminTaggerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dirty && widget.status != null) {
      final nextCfg = widget.status!.config;
      if (nextCfg.pathTemplate != _draft.pathTemplate) {
        _pathTemplateCtrl.text = nextCfg.pathTemplate;
      }
      _draft = nextCfg;
    }
    _syncInstallPoll();
  }

  @override
  void dispose() {
    _installPollTimer?.cancel();
    _pathTemplateCtrl.dispose();
    super.dispose();
  }

  void _syncInstallPoll() {
    final installing = widget.status?.installing == true;
    if (installing && _installPollTimer == null) {
      _installPollTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => unawaited(widget.onRefresh()),
      );
    } else if (!installing && _installPollTimer != null) {
      _installPollTimer?.cancel();
      _installPollTimer = null;
    }
  }

  void _updateDraft(TaggerConfig next) {
    setState(() {
      _draft = next;
      _dirty = true;
    });
  }

  Future<void> _install() async {
    setState(() {
      _installingAction = true;
      _actionError = null;
    });
    try {
      await widget.client.installTagger();
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _installingAction = false);
    }
  }

  Future<void> _uninstall() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Uninstall Beets Tagger?'),
        content: const Text(
          'This removes the server-managed Beets virtual environment. Your music library files will not be touched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Uninstall'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() {
      _installingAction = true;
      _actionError = null;
    });
    try {
      await widget.client.uninstallTagger();
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _installingAction = false);
    }
  }

  Future<void> _saveConfig() async {
    setState(() {
      _saving = true;
      _actionError = null;
    });
    try {
      final toSave = _draft.copyWith(
        pathTemplate: _pathTemplateCtrl.text.trim(),
      );
      await widget.client.updateTaggerConfig(toSave);
      _dirty = false;
      await widget.onRefresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tagger settings saved')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _previewPath() async {
    setState(() {
      _previewing = true;
      _actionError = null;
    });
    try {
      final preview = await widget.client.previewTaggerPath(
        _pathTemplateCtrl.text.trim(),
      );
      if (mounted) {
        setState(() => _previewSamples = preview.samples);
      }
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  Future<void> _applyItem(TaggerQueueItem item, TaggerCandidate? cand) async {
    setState(() {
      _busyItems.add(item.id);
      _actionError = null;
    });
    try {
      await widget.client.applyTagger(
        queueId: item.id,
        candidateId: cand?.id,
      );
      await widget.onRefresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tags applied successfully')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyItems.remove(item.id));
    }
  }

  Future<void> _skipItem(TaggerQueueItem item) async {
    setState(() {
      _busyItems.add(item.id);
      _actionError = null;
    });
    try {
      await widget.client.skipTagger(item.id);
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyItems.remove(item.id));
    }
  }

  Future<void> _deleteItem(TaggerQueueItem item) async {
    setState(() {
      _busyItems.add(item.id);
      _actionError = null;
    });
    try {
      await widget.client.deleteTaggerQueueItem(item.id);
      await widget.onRefresh();
    } catch (e) {
      if (mounted) setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyItems.remove(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final status = widget.status;
    final presets = status?.presets ?? const <TaggerTemplatePreset>[];

    return ListView(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      children: [
        if (_actionError != null) ...[
          AdminErrorBanner(
            message: _actionError!,
            onRetry: () => setState(() => _actionError = null),
          ),
          const SizedBox(height: AppTokens.spaceMd),
        ],
        AdminSectionCard(
          title: 'Beets Backend',
          trailing: IconButton(
            tooltip: 'Refresh tagger',
            onPressed: () => unawaited(widget.onRefresh()),
            icon: const Icon(LucideIcons.refreshCw, size: 16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusChip(
                    label: status?.pythonAvailable == true
                        ? 'Python 3 Ready'
                        : 'Python 3 Missing',
                    color: status?.pythonAvailable == true ? c.ok : c.err,
                    icon: LucideIcons.terminal,
                  ),
                  _StatusChip(
                    label: status?.fpcalcAvailable == true
                        ? 'fpcalc Ready'
                        : 'fpcalc Missing',
                    color: status?.fpcalcAvailable == true ? c.ok : c.warn,
                    icon: LucideIcons.audioWaveform,
                  ),
                  _StatusChip(
                    label: status?.installing == true
                        ? 'Installing Beets…'
                        : status?.installed == true
                        ? (status!.beetsVersion.isNotEmpty
                              ? 'Beets ${status.beetsVersion}'
                              : 'Beets Installed')
                        : 'Beets Not Installed',
                    color: status?.installing == true
                        ? c.warn
                        : status?.installed == true
                        ? c.ok
                        : c.dim,
                    icon: LucideIcons.tags,
                  ),
                ],
              ),
              if (status?.lastError.isNotEmpty == true) ...[
                const SizedBox(height: AppTokens.spaceMd),
                AdminErrorBanner(message: status!.lastError),
              ],
              const SizedBox(height: AppTokens.spaceMd),
              Row(
                children: [
                  if (status?.installing == true || _installingAction) ...[
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        status?.installing == true
                            ? 'Installing Beets in server virtual environment…'
                            : 'Working…',
                        style: TextStyle(color: c.dim, fontSize: 13),
                      ),
                    ),
                  ] else if (status?.installed == true) ...[
                    OutlinedButton.icon(
                      onPressed: _uninstall,
                      icon: Icon(LucideIcons.trash2, size: 15, color: c.err),
                      label: Text(
                        'Uninstall Beets',
                        style: TextStyle(color: c.err),
                      ),
                    ),
                  ] else ...[
                    FilledButton.icon(
                      onPressed: status?.pythonAvailable == true
                          ? _install
                          : null,
                      icon: const Icon(LucideIcons.download, size: 15),
                      label: const Text('Install Beets'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceLg),
        AdminSectionCard(
          title: 'Tagger Settings',
          trailing: FilledButton.icon(
            onPressed: _saving ? null : _saveConfig,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.save, size: 15),
            label: const Text('Save'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-tag uploads'),
                subtitle: Text(
                  'Automatically identify newly uploaded tracks with Beets',
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.enabled,
                onChanged: (v) => _updateDraft(_draft.copyWith(enabled: v)),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Always review'),
                subtitle: Text(
                  'Hold all matches in the review queue before writing tags',
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.reviewAll,
                onChanged: (v) => _updateDraft(_draft.copyWith(reviewAll: v)),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Organize files'),
                subtitle: Text(
                  'Rename and move files using the path template on apply',
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.organizeFiles,
                onChanged: (v) =>
                    _updateDraft(_draft.copyWith(organizeFiles: v)),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fetch cover art'),
                subtitle: Text(
                  'Download and embed album artwork when available',
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.fetchArt,
                onChanged: (v) => _updateDraft(_draft.copyWith(fetchArt: v)),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('AcoustID fingerprinting'),
                subtitle: Text(
                  'Use fpcalc acoustic fingerprints for untagged audio',
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.useAcoustID,
                onChanged: (v) => _updateDraft(_draft.copyWith(useAcoustID: v)),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pathTemplateCtrl,
                      onChanged: (_) => _dirty = true,
                      decoration: const InputDecoration(
                        labelText: 'Path template',
                        hintText: r'$albumartist/$album ($year)/$track - $title',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _previewing ? null : _previewPath,
                    child: Text(_previewing ? '…' : 'Preview'),
                  ),
                ],
              ),
              if (presets.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in presets)
                      ActionChip(
                        label: Text(preset.name),
                        onPressed: () {
                          _pathTemplateCtrl.text = preset.template;
                          _updateDraft(
                            _draft.copyWith(pathTemplate: preset.template),
                          );
                        },
                      ),
                  ],
                ),
              ],
              if (_previewSamples.isNotEmpty) ...[
                const SizedBox(height: AppTokens.spaceSm),
                Container(
                  padding: const EdgeInsets.all(AppTokens.spaceSm),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final sample in _previewSamples)
                        Text(
                          sample,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: c.dim,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceLg),
        AdminSectionCard(
          title: 'Review Queue (${widget.queue.length})',
          trailing: TextButton.icon(
            onPressed: () => unawaited(widget.onRefresh()),
            icon: const Icon(LucideIcons.refreshCw, size: 14),
            label: const Text('Refresh'),
          ),
          child: widget.queue.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text(
                      'No items in the tagger queue.',
                      style: TextStyle(color: c.dim, fontSize: 13),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < widget.queue.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppTokens.spaceMd),
                      _buildQueueCard(context, widget.queue[i]),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildQueueCard(BuildContext context, TaggerQueueItem item) {
    final c = context.colors;
    final busy = _busyItems.contains(item.id);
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

    final titleLabel = item.sourceDir.isNotEmpty
        ? item.sourceDir.split('/').where((s) => s.isNotEmpty).lastOrNull ??
              item.sourceDir
        : (item.files.isNotEmpty
              ? item.files.first.split('/').last
              : item.id);

    return Container(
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
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titleLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.files.length} ${item.files.length == 1 ? 'file' : 'files'}',
                      style: TextStyle(color: c.dim, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusBadge(
                label: item.status.replaceAll('_', ' ').toUpperCase(),
                color: statusColor,
              ),
            ],
          ),
          if (item.error.isNotEmpty) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Text(
              item.error,
              style: TextStyle(color: c.err, fontSize: 12),
            ),
          ],
          if (item.candidates.length > 1) ...[
            const SizedBox(height: AppTokens.spaceSm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var idx = 0; idx < item.candidates.length; idx++) ...[
                    if (idx > 0) const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text(
                        '${item.candidates[idx].album.isNotEmpty ? item.candidates[idx].album : 'Match ${idx + 1}'} (${item.candidates[idx].confidencePercent}%)',
                      ),
                      selected: activeCandidate?.id == item.candidates[idx].id,
                      onSelected: (_) => setState(
                        () => _selectedCandidates[item.id] =
                            item.candidates[idx].id,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (activeCandidate != null) ...[
            const SizedBox(height: AppTokens.spaceMd),
            _CandidateSummaryCard(candidate: activeCandidate),
          ],
          const SizedBox(height: AppTokens.spaceMd),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            children: [
              TextButton.icon(
                onPressed: busy ? null : () => _deleteItem(item),
                icon: Icon(LucideIcons.trash2, size: 14, color: c.err),
                label: Text('Delete', style: TextStyle(color: c.err)),
              ),
              if (item.status == 'pending_review') ...[
                OutlinedButton.icon(
                  onPressed: busy ? null : () => _skipItem(item),
                  icon: const Icon(LucideIcons.skipForward, size: 14),
                  label: const Text('Skip'),
                ),
                FilledButton.icon(
                  onPressed: busy || activeCandidate == null
                      ? null
                      : () => _applyItem(item, activeCandidate),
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
            ],
          ),
        ],
      ),
    );
  }
}

class _CandidateSummaryCard extends StatelessWidget {
  const _CandidateSummaryCard({required this.candidate});

  final TaggerCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pct = candidate.confidencePercent;
    final confColor = pct >= 90
        ? c.ok
        : (pct >= 70 ? c.warn : c.err);

    final metaParts = <String>[
      if (candidate.year > 0) '${candidate.year}',
      if (candidate.country.isNotEmpty) candidate.country,
      if (candidate.media.isNotEmpty) candidate.media,
      if (candidate.dataSource.isNotEmpty) candidate.dataSource,
    ];

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceSm),
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: candidate.coverUrl.isNotEmpty
                      ? Image.network(
                          candidate.coverUrl,
                          fit: BoxFit.cover,
                          cacheWidth:
                              (56 * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          cacheHeight:
                              (56 * MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => _ArtPlaceholder(),
                        )
                      : const _ArtPlaceholder(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      candidate.album.isNotEmpty
                          ? candidate.album
                          : 'Untitled Release',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      candidate.artist.isNotEmpty
                          ? candidate.artist
                          : 'Unknown Artist',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                    if (metaParts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        metaParts.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.faint, fontSize: 11.5),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _StatusBadge(label: '$pct%', color: confColor),
            ],
          ),
          if (candidate.tracks.isNotEmpty) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Divider(height: 1, color: c.line),
            const SizedBox(height: 6),
            for (final tm in candidate.tracks.take(6)) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tm.before.title.isNotEmpty
                            ? tm.before.title
                            : (tm.before.filename.isNotEmpty
                                  ? tm.before.filename
                                  : tm.sourcePath.split('/').last),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        LucideIcons.arrowRight,
                        size: 12,
                        color: c.faint,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        tm.after.track > 0
                            ? '${tm.after.track.toString().padLeft(2, '0')} · ${tm.after.title}'
                            : tm.after.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (candidate.tracks.length > 6)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '+ ${candidate.tracks.length - 6} more tracks',
                  style: TextStyle(color: c.dim, fontSize: 11.5),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ArtPlaceholder extends StatelessWidget {
  const _ArtPlaceholder();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      color: c.bg,
      alignment: Alignment.center,
      child: Icon(LucideIcons.disc3, size: 22, color: c.dim),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
