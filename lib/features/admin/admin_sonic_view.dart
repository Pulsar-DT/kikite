import 'dart:async';
import 'dart:math' as math;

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

String _capitalizeMood(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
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
    if (!silent && mounted) {
      setState(() {
        _loading = _sonic == null;
        _err = null;
      });
    }
    try {
      final next = await widget.client.getSonicStatus();
      if (!mounted) return;
      setState(() {
        _sonic = next;
        _loading = false;
        _err = null;
        if (!_busy) _draftWorkers = null;
      });
      widget.onStatusUpdated?.call(next);
      _syncPoll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (!silent) _err = '$e';
      });
      _syncPoll();
    }
  }

  Future<void> _runOp(
    Future<OnzokuSonicStatus> Function() op, {
    String? okMsg,
  }) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _err = null;
      if (okMsg != null) _infoMsg = null;
    });
    try {
      final next = await op();
      if (!mounted) return;
      setState(() {
        _sonic = next;
        _loading = false;
        _draftWorkers = null;
        if (okMsg != null) _infoMsg = okMsg;
      });
      widget.onStatusUpdated?.call(next);
      _syncPoll();
    } catch (e) {
      if (mounted) {
        setState(() {
          _err = '$e';
          _draftWorkers = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _uninstall() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Uninstall Sonic Analyzer?'),
        content: const Text(
          'This removes the server-managed Sonic Analyzer virtual environment. Your music library files will not be touched.',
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
    if (confirm != true || !mounted) return;
    await _runOp(
      () => widget.client.uninstallSonicAnalyzer(),
      okMsg: 'Sonic Analyzer uninstalled.',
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
      okMsg: 'Parallel workers updated to $clamped.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sonic = _sonic;

    if ((_loading || widget.loading) && sonic == null) {
      return const Center(child: CircularProgressIndicator());
    }

    String statusLabel;
    Color statusColor;
    if (sonic == null) {
      statusLabel = 'Unavailable';
      statusColor = c.dim;
    } else if (sonic.installing) {
      statusLabel = 'Installing…';
      statusColor = c.warn;
    } else if (sonic.running) {
      statusLabel = 'Analyzing…';
      statusColor = c.accent;
    } else if (sonic.installed) {
      statusLabel = 'Installed';
      statusColor = c.ok;
    } else {
      statusLabel = 'Not installed';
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
                      'Sonic Analyzer',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Extracts tempo, energy, brightness, moods, and acoustic fingerprints across your library.',
                      style: TextStyle(fontSize: 13, color: c.dim),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh status',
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
            title: 'Status & actions',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminKvRow(
                  label: 'Status',
                  value: statusLabel,
                  valueColor: statusColor,
                ),
                if (sonic != null) ...[
                  AdminKvRow(
                    label: 'Python 3',
                    value: sonic.pythonAvailable ? 'Available' : 'Missing',
                    valueColor: sonic.pythonAvailable ? c.ok : c.err,
                  ),
                  AdminKvRow(
                    label: 'FFmpeg',
                    value: sonic.ffmpegAvailable ? 'Available' : 'Missing',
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
                        '${_formatInt(sonic.analyzed)} / ${_formatInt(sonic.total)} tracks analyzed',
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
                            'Installing Sonic Analyzer in server virtual environment…',
                            style: TextStyle(color: c.dim, fontSize: 13),
                          ),
                        ),
                      ],
                    )
                  else if (!sonic.installed) ...[
                    if (missingDeps.isNotEmpty) ...[
                      Text(
                        'Missing server ${missingDeps.length == 1 ? 'dependency' : 'dependencies'}: ${missingDeps.join(', ')}. Install on the server to enable Sonic Analyzer.',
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
                                okMsg: 'Sonic Analyzer installation started.',
                              ),
                        icon: const Icon(LucideIcons.download, size: 15),
                        label: const Text('Install Sonic Analyzer'),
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
                                    okMsg: 'Sonic analysis stopped.',
                                  ),
                            icon: const Icon(LucideIcons.square, size: 14),
                            label: const Text('Stop'),
                          )
                        else
                          FilledButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _runOp(
                                    () => widget.client.startSonicAnalysis(),
                                    okMsg: 'Sonic analysis started.',
                                  ),
                            icon: const Icon(LucideIcons.play, size: 15),
                            label: const Text('Analyze New'),
                          ),
                        OutlinedButton.icon(
                          onPressed: _busy || sonic.running
                              ? null
                              : () => _runOp(
                                  () => widget.client.startSonicAnalysis(
                                    force: true,
                                  ),
                                  okMsg: 'Full sonic re-analysis started.',
                                ),
                          icon: const Icon(LucideIcons.refreshCw, size: 15),
                          label: const Text('Re-analyze All'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _busy || sonic.running ? null : _uninstall,
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 15,
                            color: c.err,
                          ),
                          label: Text(
                            'Uninstall',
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
              title: 'Configuration',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-analyze after scan'),
                    subtitle: Text(
                      'Automatically extract sonic features for new tracks when a library scan finishes.',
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
                                ? 'Auto-analyze after scan enabled.'
                                : 'Auto-analyze after scan disabled.',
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
                              'Parallel workers',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: c.text,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Concurrent analyzer processes used during library runs.',
                              style: TextStyle(fontSize: 12.5, color: c.dim),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '$activeWorkers of $maxWorkers ${maxWorkers == 1 ? 'core' : 'cores'}',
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
                          tooltip: 'Decrease workers',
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
                          tooltip: 'Increase workers',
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
          if (hasStats) ...[
            const SizedBox(height: AppTokens.spaceMd),
            AdminSectionCard(
              title: 'Library Analysis Stats',
              child: _SonicStatsSection(stats: stats),
            ),
          ],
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
                  'Install log',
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

class _SonicStatsSection extends StatelessWidget {
  const _SonicStatsSection({required this.stats});

  final SonicLibraryStats stats;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final coveragePct = stats.totalCount > 0
        ? ((stats.analyzedCount / stats.totalCount) * 100).round().clamp(0, 100)
        : 100;
    final analyzedSummary = stats.totalCount > 0
        ? '${_formatInt(stats.analyzedCount)} / ${_formatInt(stats.totalCount)} · $coveragePct%'
        : _formatInt(stats.analyzedCount);
    final bpmValue = stats.avgBpm > 0 ? '${stats.avgBpm.round()} BPM' : '—';
    final bpmRange = stats.minBpm > 0 && stats.maxBpm > 0
        ? '${stats.minBpm.round()}–${stats.maxBpm.round()} BPM range'
        : null;
    final energyPct = '${(stats.avgEnergy * 100).round().clamp(0, 100)}%';
    final brightnessPct =
        '${(stats.avgBrightness * 100).round().clamp(0, 100)}%';

    final metrics = <_StatMetric>[
      _StatMetric(
        label: 'Analyzed tracks',
        value: analyzedSummary,
        detail: stats.totalCount > 0 ? 'Library coverage' : null,
      ),
      _StatMetric(
        label: 'Avg BPM',
        value: bpmValue,
        detail: bpmRange,
      ),
      _StatMetric(
        label: 'Avg Energy',
        value: energyPct,
        detail: '0–100% scale',
      ),
      _StatMetric(
        label: 'Avg Brightness',
        value: brightnessPct,
        detail: 'Spectral centroid',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 640;
            if (wide) {
              return Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: c.line),
                    bottom: BorderSide(color: c.line),
                  ),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < metrics.length; i++) ...[
                        if (i > 0) VerticalDivider(color: c.line, width: 1),
                        Expanded(child: _StatMetricCell(metric: metrics[i])),
                      ],
                    ],
                  ),
                ),
              );
            }
            return Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: c.line),
                  bottom: BorderSide(color: c.line),
                ),
              ),
              child: Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _StatMetricCell(metric: metrics[0])),
                        VerticalDivider(color: c.line, width: 1),
                        Expanded(child: _StatMetricCell(metric: metrics[1])),
                      ],
                    ),
                  ),
                  Divider(color: c.line, height: 1),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: _StatMetricCell(metric: metrics[2])),
                        VerticalDivider(color: c.line, width: 1),
                        Expanded(child: _StatMetricCell(metric: metrics[3])),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (stats.moodCounts.isNotEmpty) ...[
          const SizedBox(height: AppTokens.spaceLg),
          Text(
            'Mood Distribution',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: c.text,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(height: 10),
          _MoodDistributionList(
            moodCounts: stats.moodCounts,
            analyzedCount: stats.analyzedCount,
          ),
        ],
      ],
    );
  }
}

class _StatMetric {
  const _StatMetric({
    required this.label,
    required this.value,
    this.detail,
  });

  final String label;
  final String value;
  final String? detail;
}

class _StatMetricCell extends StatelessWidget {
  const _StatMetricCell({required this.metric});

  final _StatMetric metric;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            metric.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: c.dim,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            metric.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: c.text,
              letterSpacing: -0.3,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (metric.detail != null) ...[
            const SizedBox(height: 3),
            Text(
              metric.detail!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: c.faint,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MoodDistributionList extends StatelessWidget {
  const _MoodDistributionList({
    required this.moodCounts,
    required this.analyzedCount,
  });

  final List<SonicMoodCount> moodCounts;
  final int analyzedCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final maxCount = moodCounts.fold<int>(
      1,
      (acc, m) => m.count > acc ? m.count : acc,
    );
    final totalMoods = moodCounts.fold<int>(0, (acc, m) => acc + m.count);
    final denom = analyzedCount > 0
        ? analyzedCount
        : (totalMoods > 0 ? totalMoods : 1);

    return Column(
      children: [
        for (var i = 0; i < moodCounts.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _MoodBarRow(
            mood: _capitalizeMood(moodCounts[i].mood),
            count: moodCounts[i].count,
            fraction: (moodCounts[i].count / maxCount).clamp(0.0, 1.0),
            percent: ((moodCounts[i].count / denom) * 100).round().clamp(
              0,
              100,
            ),
            barColor: c.accent,
          ),
        ],
      ],
    );
  }
}

class _MoodBarRow extends StatelessWidget {
  const _MoodBarRow({
    required this.mood,
    required this.count,
    required this.fraction,
    required this.percent,
    required this.barColor,
  });

  final String mood;
  final int count;
  final double fraction;
  final int percent;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        SizedBox(
          width: 108,
          child: Text(
            mood,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: c.text,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: c.line.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(3),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction,
              child: Container(
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 92,
          child: Text(
            '${_formatInt(count)} · $percent%',
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: c.dim,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
