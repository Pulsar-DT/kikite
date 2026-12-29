import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

/// Admin tab for Onzoku's Beets Tagger: server-wide backend status and configuration.
class AdminTaggerTab extends StatefulWidget {
  const AdminTaggerTab({
    super.key,
    required this.client,
    required this.status,
    required this.onRefresh,
    this.onStatusUpdated,
  });

  final SubsonicClient client;
  final TaggerStatus? status;
  final Future<void> Function() onRefresh;
  final ValueChanged<TaggerStatus>? onStatusUpdated;

  @override
  State<AdminTaggerTab> createState() => _AdminTaggerTabState();
}

class _AdminTaggerTabState extends State<AdminTaggerTab> {
  TaggerStatus? _status;
  late TaggerConfig _draft;
  late TextEditingController _pathTemplateCtrl;
  late TextEditingController _singletonTemplateCtrl;
  late TextEditingController _acoustIDKeyCtrl;
  bool _dirty = false;
  bool _saving = false;
  bool _installingAction = false;
  bool _previewing = false;
  bool _installPollInFlight = false;
  bool _installLogExpanded = false;
  bool _obscureAcoustIDKey = true;
  List<String> _previewSamples = const [];
  String? _actionError;
  Timer? _installPollTimer;

  @override
  void initState() {
    super.initState();
    _status = widget.status;
    _draft = _status?.config ?? const TaggerConfig();
    _pathTemplateCtrl = TextEditingController(text: _draft.pathTemplate);
    _singletonTemplateCtrl = TextEditingController(
      text: _draft.singletonTemplate,
    );
    _acoustIDKeyCtrl = TextEditingController(text: _draft.acoustIDKey);
    _syncInstallPoll();
  }

  @override
  void didUpdateWidget(covariant AdminTaggerTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.status != oldWidget.status) {
      _status = widget.status;
    }
    if (!_dirty && _status != null) {
      final nextCfg = _status!.config;
      if (nextCfg.pathTemplate != _draft.pathTemplate) {
        _pathTemplateCtrl.text = nextCfg.pathTemplate;
      }
      if (nextCfg.singletonTemplate != _draft.singletonTemplate) {
        _singletonTemplateCtrl.text = nextCfg.singletonTemplate;
      }
      if (nextCfg.acoustIDKey != _draft.acoustIDKey) {
        _acoustIDKeyCtrl.text = nextCfg.acoustIDKey;
      }
      _draft = nextCfg;
    }
    _syncInstallPoll();
  }

  @override
  void dispose() {
    _installPollTimer?.cancel();
    _pathTemplateCtrl.dispose();
    _singletonTemplateCtrl.dispose();
    _acoustIDKeyCtrl.dispose();
    super.dispose();
  }

  void _syncInstallPoll() {
    final installing = _status?.installing == true;
    if (installing && _installPollTimer == null) {
      _installPollTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => unawaited(_pollTaggerStatus()),
      );
    } else if (!installing && _installPollTimer != null) {
      _installPollTimer?.cancel();
      _installPollTimer = null;
    }
  }

  Future<void> _pollTaggerStatus() async {
    if (_installPollInFlight || !mounted) return;
    _installPollInFlight = true;
    try {
      final next = await widget.client.getTaggerStatus();
      if (!mounted) return;
      setState(() {
        _status = next;
        if (!_dirty) {
          final nextCfg = next.config;
          if (nextCfg.pathTemplate != _draft.pathTemplate) {
            _pathTemplateCtrl.text = nextCfg.pathTemplate;
          }
          if (nextCfg.singletonTemplate != _draft.singletonTemplate) {
            _singletonTemplateCtrl.text = nextCfg.singletonTemplate;
          }
          if (nextCfg.acoustIDKey != _draft.acoustIDKey) {
            _acoustIDKeyCtrl.text = nextCfg.acoustIDKey;
          }
          _draft = nextCfg;
        }
      });
      widget.onStatusUpdated?.call(next);
      _syncInstallPoll();
    } catch (_) {
      // Background poll failure surfaces on manual refresh.
    } finally {
      _installPollInFlight = false;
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
      builder: (ctx) {
        final dialogL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dialogL10n.admUninstallBeetsTitle),
          content: Text(dialogL10n.admUninstallBeetsBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(dialogL10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(dialogL10n.admUninstall),
            ),
          ],
        );
      },
    );
    if (confirm != true || !mounted) return;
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
        singletonTemplate: _singletonTemplateCtrl.text.trim(),
        acoustIDKey: _acoustIDKeyCtrl.text.trim(),
      );
      await widget.client.updateTaggerConfig(toSave);
      _dirty = false;
      await widget.onRefresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.admTaggerSettingsSaved)),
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final status = _status;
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
          title: l10n.admBeetsBackend,
          trailing: IconButton(
            tooltip: l10n.admRefreshTagger,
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
                        ? l10n.admPython3Ready
                        : l10n.admPython3Missing,
                    color: status?.pythonAvailable == true ? c.ok : c.err,
                    icon: LucideIcons.terminal,
                  ),
                  _StatusChip(
                    label: status?.fpcalcAvailable == true
                        ? l10n.admFpcalcReady
                        : l10n.admFpcalcMissing,
                    color: status?.fpcalcAvailable == true ? c.ok : c.warn,
                    icon: LucideIcons.audioWaveform,
                  ),
                  _StatusChip(
                    label: status?.installing == true
                        ? l10n.admInstallingBeetsEllipsis
                        : status?.installed == true
                        ? (status!.beetsVersion.isNotEmpty
                              ? l10n.admBeetsVersion(status.beetsVersion)
                              : l10n.admBeetsInstalled)
                        : l10n.admBeetsNotInstalled,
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
                            ? l10n.admInstallingBeetsVenv
                            : l10n.admWorkingEllipsis,
                        style: TextStyle(color: c.dim, fontSize: 13),
                      ),
                    ),
                  ] else if (status?.installed == true) ...[
                    OutlinedButton.icon(
                      onPressed: _uninstall,
                      icon: Icon(LucideIcons.trash2, size: 15, color: c.err),
                      label: Text(
                        l10n.admUninstallBeets,
                        style: TextStyle(color: c.err),
                      ),
                    ),
                  ] else ...[
                    FilledButton.icon(
                      onPressed: status?.pythonAvailable == true
                          ? _install
                          : null,
                      icon: const Icon(LucideIcons.download, size: 15),
                      label: Text(l10n.admInstallBeets),
                    ),
                  ],
                ],
              ),
              if (status?.installLog.isNotEmpty == true) ...[
                const SizedBox(height: AppTokens.spaceMd),
                InkWell(
                  key: const Key('admin-tagger-install-log-toggle'),
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  onTap: () => setState(
                    () => _installLogExpanded = !_installLogExpanded,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          _installLogExpanded
                              ? LucideIcons.chevronDown
                              : LucideIcons.chevronRight,
                          size: 15,
                          color: c.dim,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Install Log',
                          style: TextStyle(
                            color: c.dim,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_installLogExpanded) ...[
                  const SizedBox(height: 6),
                  Container(
                    key: const Key('admin-tagger-install-log-viewer'),
                    constraints: const BoxConstraints(maxHeight: 220),
                    padding: const EdgeInsets.all(AppTokens.spaceSm),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(color: c.line),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        status!.installLog,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          height: 1.35,
                          color: c.dim,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.spaceLg),
        AdminSectionCard(
          title: l10n.admTaggerSettings,
          trailing: FilledButton.icon(
            onPressed: _saving ? null : _saveConfig,
            icon: _saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.save, size: 15),
            label: Text(l10n.commonSave),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.admAutoTagUploads),
                subtitle: Text(
                  l10n.admAutoTagUploadsSubtitle,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.enabled,
                onChanged: (v) => _updateDraft(_draft.copyWith(enabled: v)),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.admAlwaysReview),
                subtitle: Text(
                  l10n.admAlwaysReviewSubtitle,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.reviewAll,
                onChanged: (v) => _updateDraft(_draft.copyWith(reviewAll: v)),
              ),
              if (_draft.enabled && !_draft.reviewAll) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Auto-Apply Confidence Threshold',
                              style: TextStyle(
                                color: c.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            '${(_draft.autoApplyThreshold.clamp(0.5, 1.0) * 100).round()}%',
                            style: TextStyle(
                              color: c.accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        key: const Key('admin-tagger-auto-apply-slider'),
                        value: _draft.autoApplyThreshold.clamp(0.5, 1.0),
                        min: 0.5,
                        max: 1.0,
                        divisions: 50,
                        label:
                            '${(_draft.autoApplyThreshold.clamp(0.5, 1.0) * 100).round()}%',
                        onChanged: (v) => _updateDraft(
                          _draft.copyWith(
                            autoApplyThreshold:
                                double.parse(v.toStringAsFixed(2)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.admOrganizeFiles),
                subtitle: Text(
                  l10n.admOrganizeFilesSubtitle,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.organizeFiles,
                onChanged: (v) =>
                    _updateDraft(_draft.copyWith(organizeFiles: v)),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.admFetchCoverArt),
                subtitle: Text(
                  l10n.admFetchCoverArtSubtitle,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.fetchArt,
                onChanged: (v) => _updateDraft(_draft.copyWith(fetchArt: v)),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.admAcoustIdFingerprinting),
                subtitle: Text(
                  l10n.admAcoustIdFingerprintingSubtitle,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
                value: _draft.useAcoustID,
                onChanged: (v) => _updateDraft(_draft.copyWith(useAcoustID: v)),
              ),
              if (_draft.useAcoustID) ...[
                const SizedBox(height: AppTokens.spaceSm),
                TextField(
                  key: const Key('admin-tagger-acoustid-key-field'),
                  controller: _acoustIDKeyCtrl,
                  obscureText: _obscureAcoustIDKey,
                  onChanged: (_) => _dirty = true,
                  decoration: InputDecoration(
                    labelText: 'AcoustID API Key (optional)',
                    hintText: 'Leave blank to use default key',
                    suffixIcon: IconButton(
                      tooltip: _obscureAcoustIDKey ? 'Show key' : 'Hide key',
                      onPressed: () => setState(
                        () => _obscureAcoustIDKey = !_obscureAcoustIDKey,
                      ),
                      icon: Icon(
                        _obscureAcoustIDKey
                            ? LucideIcons.eye
                            : LucideIcons.eyeOff,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppTokens.spaceSm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pathTemplateCtrl,
                      onChanged: (_) => _dirty = true,
                      decoration: InputDecoration(
                        labelText: l10n.admPathTemplate,
                        hintText: r'$albumartist/$album ($year)/$track - $title',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _previewing ? null : _previewPath,
                    child: Text(_previewing ? '…' : l10n.admPreview),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceSm),
              TextField(
                key: const Key('admin-tagger-singleton-template-field'),
                controller: _singletonTemplateCtrl,
                onChanged: (_) => _dirty = true,
                decoration: const InputDecoration(
                  labelText: 'Singleton Path Template',
                  hintText: r'$artist/$title',
                ),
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
          title: l10n.admLibraryTaggingReviewQueue,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(LucideIcons.tags, size: 18, color: c.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.admLibraryTaggingReviewQueueBody,
                  style: TextStyle(color: c.dim, fontSize: 13, height: 1.35),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () {
                  final router = GoRouter.maybeOf(context);
                  if (router != null) {
                    unawaited(router.push('/onzoku?tab=tagging'));
                  }
                },
                icon: const Icon(LucideIcons.arrowUpRight, size: 14),
                label: Text(l10n.tagEditorOpenTagging),
              ),
            ],
          ),
        ),
      ],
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
