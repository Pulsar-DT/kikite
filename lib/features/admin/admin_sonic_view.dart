import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

String _formatInt(int value) {
  final neg = value < 0;
  final digits = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final rem = digits.length - i;
    if (i > 0 && rem % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return neg ? '-${buf.toString()}' : buf.toString();
}

/// Dedicated admin tab for Onzoku's Sonic Analyzer: lifecycle, parallel
/// worker configuration, live analysis progress, and library audio stats.
class AdminSonicTab extends StatefulWidget {
  const AdminSonicTab({
    super.key,
    required this.client,
    this.status,
    this.loading = false,
    this.onStatusUpdated,
    this.onRefresh,
  });

  final SubsonicClient client;
  final OnzokuSonicStatus? status;
  final bool loading;
  final ValueChanged<OnzokuSonicStatus>? onStatusUpdated;
  final Future<void> Function()? onRefresh;

  @override
  State<AdminSonicTab> createState() => _AdminSonicTabState();
}

class _AdminSonicTabState extends State<AdminSonicTab> {
  OnzokuSonicStatus? _sonic;
  bool _loading = true;
  bool _busy = false;
  String? _err;
  String? _infoMsg;
  int? _draftWorkers;
  bool _showInstallLog = false;
  Timer? _pollTimer;
  int _reqSeq = 0;
  int _activeOps = 0;
  bool _pollInFlight = false;

  @override
  void initState() {
    super.initState();
    _sonic = widget.status;
    _loading = widget.status == null;
    _syncPoll();
    if (_sonic == null) {
      unawaited(_loadStatus());
    }
  }

  @override
  void didUpdateWidget(covariant AdminSonicTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client) {
      _draftWorkers = null;
      unawaited(_loadStatus());
      return;
    }
    if (widget.status != null && widget.status != oldWidget.status) {
      _sonic = widget.status;
      _loading = false;
      if (!_busy) {
        _draftWorkers = null;
      }
      _syncPoll();
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _syncPoll() {
    final active = _sonic?.installing == true || _sonic?.running == true;
    if (active && _pollTimer == null) {
      _pollTimer = Timer.periodic(
        const Duration(milliseconds: 2500),
        (_) => unawaited(_loadStatus(silent: true)),
      );
    } else if (!active && _pollTimer != null) {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  Future<void> _loadStatus({bool silent = false}) async {
    if (silent && (_pollInFlight || _busy)) return;
    final seq = ++_reqSeq;
    if (silent) _pollInFlight = true;
    if (!silent && mounted) {
      setState(() {
        _loading = _sonic == null;
        _err = null;
      });
    }
    try {
      final next = await widget.client.getSonicStatus();
      if (!mounted || seq != _reqSeq) return;
      setState(() {
        _sonic = next;
        _loading = false;
        _err = null;
        if (!_busy) _draftWorkers = null;
      });
      widget.onStatusUpdated?.call(next);
      _syncPoll();
    } catch (e) {
      if (!mounted || seq != _reqSeq) return;
      setState(() {
        _loading = false;
        if (!silent) _err = '$e';
      });
      _syncPoll();
    } finally {
      if (silent) _pollInFlight = false;
    }
  }

  Future<void> _runOp(
    Future<OnzokuSonicStatus> Function() op, {
    String? okMsg,
  }) async {
    if (!mounted) return;
    final seq = ++_reqSeq;
    _activeOps++;
    setState(() {
      _busy = true;
      _err = null;
      if (okMsg != null) _infoMsg = null;
    });
    try {
      final next = await op();
      if (!mounted || seq != _reqSeq) return;
      setState(() {
        _sonic = next;
        _loading = false;
        _draftWorkers = null;
        if (okMsg != null) _infoMsg = okMsg;
      });
      widget.onStatusUpdated?.call(next);
      _syncPoll();
    } catch (e) {
      if (mounted && seq == _reqSeq) {
        setState(() {
          _err = '$e';
          _draftWorkers = null;
        });
      }
    } finally {
      _activeOps = (_activeOps - 1).clamp(0, 1 << 30);
      if (mounted && _activeOps == 0 && _busy) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _uninstall() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dialogL10n = ctx.l10n;
        return AlertDialog(
          title: Text(dialogL10n.admUninstallSonicTitle),
          content: Text(dialogL10n.admUninstallSonicBody),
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
    await _runOp(
      () => widget.client.uninstallSonicAnalyzer(),
      okMsg: context.l10n.admSonicUninstalled,
    );
  }

  Future<void> _applyWorkers(OnzokuSonicStatus sonic, int workers) async {
    final clamped = workers.clamp(1, math.max(1, sonic.maxWorkers)).toInt();
    setState(() => _draftWorkers = clamped);
    await _runOp(
      () => widget.client.updateSonicConfig(
        enabled: sonic.enabled,
        autoAnalyze: sonic.autoAnalyze,
        workers: clamped,
      ),
      okMsg: context.l10n.admParallelWorkersUpdated(clamped),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final sonic = _sonic;

    if ((_loading || widget.loading) && sonic == null) {
      return const Center(child: CircularProgressIndicator());
    }

    String statusLabel;
    Color statusColor;
    if (sonic == null) {
      statusLabel = l10n.admUnavailable;
      statusColor = c.dim;
    } else if (sonic.installing) {
      statusLabel = l10n.admInstallingEllipsis;
      statusColor = c.warn;
    } else if (sonic.running) {
      statusLabel = l10n.admAnalyzingEllipsis;
      statusColor = c.accent;
    } else if (sonic.installed) {
      statusLabel = l10n.admInstalled;
      statusColor = c.ok;
    } else {
      statusLabel = l10n.admNotInstalled;
      statusColor = c.dim;
    }

    final missingDeps = <String>[
      if (sonic != null && !sonic.pythonAvailable) 'Python 3',
      if (sonic != null && !sonic.ffmpegAvailable) 'FFmpeg',
    ];
    final canInstall =
        sonic != null && sonic.pythonAvailable && sonic.ffmpegAvailable;
    final showProgress = sonic != null && (sonic.running || sonic.total > 0);
    final progressValue = sonic != null && sonic.total > 0
        ? (sonic.analyzed / sonic.total).clamp(0.0, 1.0)
        : null;
    final maxWorkers = math.max(1, sonic?.maxWorkers ?? 1);
    final activeWorkers = (_draftWorkers ?? sonic?.workers ?? 1).clamp(
      1,
      maxWorkers,
    );
    final stats = sonic?.stats;
    final hasStats = stats != null && stats.analyzedCount > 0;

    return RefreshIndicator(
      onRefresh: () async {
        await _loadStatus();
        if (widget.onRefresh != null) {
          await widget.onRefresh!();
        }
      },
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.admSonicAnalyzer,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      l10n.admSonicAnalyzerSubtitle,
                      style: TextStyle(fontSize: 13, color: c.dim),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.admRefreshStatus,
                onPressed: _busy ? null : () => unawaited(_loadStatus()),
                icon: const Icon(LucideIcons.refreshCw, size: 16),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceLg),
          if (_err != null) ...[
            AdminErrorBanner(
              message: _err!,
              onRetry: () => unawaited(_loadStatus()),
            ),
            const SizedBox(height: AppTokens.spaceMd),
          ],
          if (_infoMsg != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.spaceMd,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: c.accentDim,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                border: Border.all(color: c.accentLine),
              ),
              child: Text(
                _infoMsg!,
                style: TextStyle(color: c.accent, fontSize: 13),
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
          ],
          if (sonic != null && sonic.lastError.isNotEmpty) ...[
            AdminErrorBanner(message: sonic.lastError),
            const SizedBox(height: AppTokens.spaceMd),
          ],
          AdminSectionCard(
            title: l10n.admStatusAndActions,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminKvRow(
                  label: l10n.admStatus,
                  value: statusLabel,
                  valueColor: statusColor,
                ),
                if (sonic != null) ...[
                  AdminKvRow(
                    label: 'Python 3',
                    value: sonic.pythonAvailable
                        ? l10n.admAvailable
                        : l10n.admMissing,
                    valueColor: sonic.pythonAvailable ? c.ok : c.err,
                  ),
                  AdminKvRow(
                    label: 'FFmpeg',
                    value: sonic.ffmpegAvailable
                        ? l10n.admAvailable
                        : l10n.admMissing,
                    valueColor: sonic.ffmpegAvailable ? c.ok : c.err,
                  ),
                ],
                if (showProgress) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progressValue,
                      minHeight: 5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        l10n.admTracksAnalyzedProgress(
                          _formatInt(sonic.analyzed),
                          _formatInt(sonic.total),
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.text,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (sonic.total > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${((sonic.analyzed / sonic.total) * 100).round().clamp(0, 100)}%',
                          style: TextStyle(
                            fontSize: 12,
                            color: c.dim,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (sonic.running && sonic.currentTrack.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      sonic.currentTrack,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.dim),
                    ),
                  ],
                ],
                if (sonic != null) ...[
                  const SizedBox(height: 14),
                  if (sonic.installing)
                    Row(
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.admInstallingSonicVenv,
                            style: TextStyle(color: c.dim, fontSize: 13),
                          ),
                        ),
                      ],
                    )
                  else if (!sonic.installed) ...[
                    if (missingDeps.isNotEmpty) ...[
                      Text(
                        l10n.admMissingServerDepsSonic(
                          missingDeps.length,
                          missingDeps.join(', '),
                        ),
                        style: TextStyle(fontSize: 12.5, color: c.err),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: _busy || !canInstall
                            ? null
                            : () => _runOp(
                                () => widget.client.installSonicAnalyzer(),
                                okMsg: l10n.admSonicInstallStarted,
                              ),
                        icon: const Icon(LucideIcons.download, size: 15),
                        label: Text(l10n.admInstallSonicAnalyzer),
                      ),
                    ),
                  ] else
                    Wrap(
                      spacing: AppTokens.spaceSm,
                      runSpacing: AppTokens.spaceXs,
                      children: [
                        if (sonic.running)
                          OutlinedButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _runOp(
                                    () => widget.client.stopSonicAnalysis(),
                                    okMsg: l10n.admSonicAnalysisStopped,
                                  ),
                            icon: const Icon(LucideIcons.square, size: 14),
                            label: Text(l10n.admStop),
                          )
                        else
                          FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _runOp(
                                    () => widget.client.startSonicAnalysis(),
                                    okMsg: l10n.admSonicAnalysisStarted,
                                  ),
                            icon: const Icon(LucideIcons.play, size: 15),
                            label: Text(l10n.admAnalyzeNew),
                          ),
                        OutlinedButton.icon(
                          onPressed: _busy || sonic.running
                              ? null
                              : () => _runOp(
                                  () => widget.client.startSonicAnalysis(
                                    force: true,
                                  ),
                                  okMsg: l10n.admFullSonicReanalysisStarted,
                                ),
                          icon: const Icon(LucideIcons.refreshCw, size: 15),
                          label: Text(l10n.admReanalyzeAll),
                        ),
                        OutlinedButton.icon(
                          onPressed: _busy || sonic.running ? null : _uninstall,
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 15,
                            color: c.err,
                          ),
                          label: Text(
                            l10n.admUninstall,
                            style: TextStyle(color: c.err),
                          ),
                        ),
                      ],
                    ),
                ],
                if (sonic != null && sonic.installLog.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _InstallLogExpander(
                    log: sonic.installLog.trim(),
                    expanded: _showInstallLog,
                    onToggle: () =>
                        setState(() => _showInstallLog = !_showInstallLog),
                  ),
                ],
              ],
            ),
          ),
          if (sonic != null && sonic.installed) ...[
            const SizedBox(height: AppTokens.spaceMd),
            AdminSectionCard(
              title: l10n.admConfiguration,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.admAutoAnalyzeAfterScan),
                    subtitle: Text(
                      l10n.admAutoAnalyzeAfterScanSubtitle,
                      style: TextStyle(fontSize: 12.5, color: c.dim),
                    ),
                    value: sonic.autoAnalyze,
                    onChanged: _busy
                        ? null
                        : (v) => _runOp(
                            () => widget.client.updateSonicConfig(
                              enabled: sonic.enabled,
                              autoAnalyze: v,
                              workers: activeWorkers,
                            ),
                            okMsg: v
                                ? l10n.admAutoAnalyzeEnabled
                                : l10n.admAutoAnalyzeDisabled,
                          ),
                  ),
                  Divider(color: c.line.withValues(alpha: 0.7), height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.admParallelWorkers,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: c.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.admParallelWorkersSubtitle,
                              style: TextStyle(fontSize: 12.5, color: c.dim),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l10n.admWorkersOfCores(maxWorkers, activeWorkers),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  if (maxWorkers > 1) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        IconButton(
                          tooltip: l10n.admDecreaseWorkers,
                          visualDensity: VisualDensity.compact,
                          onPressed: _busy || activeWorkers <= 1
                              ? null
                              : () => unawaited(
                                  _applyWorkers(sonic, activeWorkers - 1),
                                ),
                          icon: const Icon(LucideIcons.minus, size: 15),
                        ),
                        Expanded(
                          child: Slider(
                            value: activeWorkers.toDouble(),
                            min: 1,
                            max: maxWorkers.toDouble(),
                            divisions: maxWorkers - 1,
                            label: '$activeWorkers',
                            onChanged: _busy
                                ? null
                                : (v) =>
                                      setState(() => _draftWorkers = v.round()),
                            onChangeEnd: _busy
                                ? null
                                : (v) =>
                                      unawaited(_applyWorkers(sonic, v.round())),
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.admIncreaseWorkers,
                          visualDensity: VisualDensity.compact,
                          onPressed: _busy || activeWorkers >= maxWorkers
                              ? null
                              : () => unawaited(
                                  _applyWorkers(sonic, activeWorkers + 1),
                                ),
                          icon: const Icon(LucideIcons.plus, size: 15),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTokens.spaceMd),
          AdminSectionCard(
            title: l10n.admPerLibrarySonicStatsTitle,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(LucideIcons.audioWaveform, size: 18, color: c.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    hasStats && stats.totalCount > 0
                        ? l10n.admSonicStatsSummaryWithProgress(
                            _formatInt(stats.analyzedCount),
                            _formatInt(stats.totalCount),
                            ((stats.analyzedCount / stats.totalCount) * 100)
                                .round()
                                .clamp(0, 100),
                          )
                        : l10n.admSonicStatsSummaryDefault,
                    style: TextStyle(color: c.dim, fontSize: 13, height: 1.35),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    final router = GoRouter.maybeOf(context);
                    if (router != null) {
                      unawaited(router.push('/onzoku?tab=sonic'));
                    }
                  },
                  icon: const Icon(LucideIcons.arrowUpRight, size: 14),
                  label: Text(l10n.admOpenSonic),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InstallLogExpander extends StatelessWidget {
  const _InstallLogExpander({
    required this.log,
    required this.expanded,
    required this.onToggle,
  });

  final String log;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  expanded
                      ? LucideIcons.chevronDown
                      : LucideIcons.chevronRight,
                  size: 15,
                  color: c.dim,
                ),
                const SizedBox(width: 6),
                Text(
                  context.l10n.admInstallLog,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.dim,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (expanded) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.shellSurface,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(color: c.line),
            ),
            constraints: const BoxConstraints(maxHeight: 220),
            child: SingleChildScrollView(
              child: SelectableText(
                log,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.4,
                  color: c.dim,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
