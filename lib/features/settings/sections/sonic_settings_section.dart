import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_client.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/theme/tokens.dart';
import '../settings_widgets.dart';

String _formatSonicInt(int value) {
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

/// Per-library Sonic Analyzer stats and analysis triggers for Onzoku users.
class SonicSettingsSection extends ConsumerStatefulWidget {
  const SonicSettingsSection({super.key});

  @override
  ConsumerState<SonicSettingsSection> createState() =>
      _SonicSettingsSectionState();
}

class _SonicSettingsSectionState extends ConsumerState<SonicSettingsSection> {
  OnzokuSonicStatus? _sonic;
  List<MusicFolder> _folders = const [];
  int? _selectedLibraryId;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _infoMsg;
  String? _loadedServerId;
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

  Future<void> _loadAll() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    _loadedServerId = srv?.id;
    if (srv == null || !srv.isOnzoku || client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _sonic = null;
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
        _loading = _sonic == null;
        _error = null;
      });
    }

    List<MusicFolder> folders = _folders;
    try {
      folders = await client.getMusicFolders();
    } catch (_) {
      // Folder list is optional; default to all libraries.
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
        _loading = _sonic == null;
        _error = null;
      });
    }
    try {
      final next = await client.getSonicStatus(libraryId: _selectedLibraryId);
      if (!mounted) return;
      setState(() {
        _sonic = next;
        _loading = false;
        _error = null;
      });
      _syncPoll();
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

  Future<void> _startAnalysis({bool force = false}) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busy) return;
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
      _infoMsg = null;
    });
    try {
      final next = await client.startSonicAnalysis(
        force: force,
        libraryId: _selectedLibraryId,
      );
      if (!mounted) return;
      setState(() {
        _sonic = next;
        _busy = false;
        _infoMsg = force
            ? l10n.setASonicReanalysisStarted
            : l10n.setASonicAnalysisStarted;
      });
      _syncPoll();
    } on SubsonicException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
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

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);

    if (srv != null && srv.id != _loadedServerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadAll());
      });
    }

    final sonic = _sonic;
    final String statusLabel;
    final Color statusColor;
    if (sonic == null) {
      statusLabel = _loading ? l10n.commonLoading : l10n.setAStatusUnavailable;
      statusColor = c.dim;
    } else if (sonic.installing) {
      statusLabel = l10n.setAStatusInstalling;
      statusColor = c.warn;
    } else if (sonic.running) {
      statusLabel = l10n.setASonicStatusAnalyzing;
      statusColor = c.accent;
    } else if (!sonic.installed) {
      statusLabel = l10n.setAStatusNotInstalled;
      statusColor = c.dim;
    } else if (!sonic.enabled) {
      statusLabel = l10n.setAStatusDisabled;
      statusColor = c.warn;
    } else {
      statusLabel = l10n.setAStatusReady;
      statusColor = c.ok;
    }

    final selectableFolders = <(int, String)>[
      for (final f in _folders)
        if (int.tryParse(f.id) case final id?) (id, f.name),
    ];

    final showProgress = sonic != null && (sonic.running || sonic.total > 0);
    final progressValue = sonic != null && sonic.total > 0
        ? (sonic.analyzed / sonic.total).clamp(0.0, 1.0)
        : null;
    final canAnalyze =
        sonic != null &&
        sonic.installed &&
        sonic.enabled &&
        !sonic.installing &&
        !sonic.running &&
        !_busy;
    final stats = sonic?.stats;
    final hasStats = stats != null && stats.analyzedCount > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          subheading: l10n.setASonicHeading,
          topPadding: 12,
          children: [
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
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              l10n.setASonicAnalyzerStatus,
                              style: TextStyle(
                                color: c.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Container(
                              key: const Key('settings-sonic-status-badge'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusSm,
                                ),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('settings-sonic-refresh-button'),
                        tooltip: l10n.setASonicRefreshTooltip,
                        visualDensity: VisualDensity.compact,
                        onPressed: _busy ? null : () => unawaited(_loadAll()),
                        icon: _loading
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
                          key: const Key('settings-sonic-library-picker'),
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
                          onChanged: _busy ? null : _selectLibrary,
                        ),
                      ],
                    ),
                  ],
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
                        border: Border.all(
                          color: c.err.withValues(alpha: 0.35),
                        ),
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
                  if (sonic != null && sonic.lastError.isNotEmpty) ...[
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
                        sonic.lastError,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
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
                          l10n.setASonicTracksAnalyzed(
                            _formatSonicInt(sonic.analyzed),
                            _formatSonicInt(sonic.total),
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
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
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
                  if (sonic != null && sonic.installed) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: AppTokens.spaceSm,
                      runSpacing: AppTokens.spaceXs,
                      children: [
                        FilledButton.icon(
                          key: const Key('settings-sonic-analyze-new'),
                          onPressed: canAnalyze
                              ? () => unawaited(_startAnalysis())
                              : null,
                          icon: const Icon(LucideIcons.play, size: 15),
                          label: Text(l10n.setASonicAnalyzeNew),
                        ),
                        OutlinedButton.icon(
                          key: const Key('settings-sonic-reanalyze'),
                          onPressed: canAnalyze
                              ? () => unawaited(_startAnalysis(force: true))
                              : null,
                          icon: const Icon(LucideIcons.refreshCw, size: 15),
                          label: Text(l10n.setASonicReanalyze),
                        ),
                      ],
                    ),
                  ] else if (sonic != null && !sonic.installed) ...[
                    const SizedBox(height: 10),
                    Text(
                      l10n.setASonicNotInstalledHint,
                      style: TextStyle(fontSize: 12.5, color: c.dim),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        SettingsEditorialList(
          subheading: l10n.setASonicStatsHeading,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: _loading && sonic == null
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : hasStats
                  ? SonicStatsSection(stats: stats)
                  : Text(
                      l10n.setASonicNoStatsHint,
                      style: TextStyle(fontSize: 13, color: c.dim),
                    ),
            ),
            if (srv != null && srv.canOpenAdmin)
              SettingsActionRow(
                key: const Key('settings-sonic-admin-link'),
                icon: LucideIcons.shield,
                iconColor: c.accent,
                title: l10n.setASonicAdminTitle,
                subtitle: l10n.setASonicAdminSubtitle,
                onTap: () => context.push('/admin'),
              ),
          ],
        ),
      ],
    );
  }
}

/// Reusable Library Analysis Stats widget (coverage, BPM/energy/brightness, mood distribution).
class SonicStatsSection extends StatelessWidget {
  const SonicStatsSection({super.key, required this.stats});

  final SonicLibraryStats stats;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final coveragePct = stats.totalCount > 0
        ? ((stats.analyzedCount / stats.totalCount) * 100).round().clamp(0, 100)
        : 100;
    final analyzedSummary = stats.totalCount > 0
        ? '${_formatSonicInt(stats.analyzedCount)} / ${_formatSonicInt(stats.totalCount)} · $coveragePct%'
        : _formatSonicInt(stats.analyzedCount);
    final bpmValue = stats.avgBpm > 0
        ? l10n.setASonicBpmValue(stats.avgBpm.round())
        : '—';
    final bpmRange = stats.minBpm > 0 && stats.maxBpm > 0
        ? l10n.setASonicBpmRange(stats.minBpm.round(), stats.maxBpm.round())
        : null;
    final energyPct = '${(stats.avgEnergy * 100).round().clamp(0, 100)}%';
    final brightnessPct =
        '${(stats.avgBrightness * 100).round().clamp(0, 100)}%';

    final metrics = <_StatMetric>[
      _StatMetric(
        label: l10n.setASonicMetricAnalyzedTracks,
        value: analyzedSummary,
        detail: stats.totalCount > 0
            ? l10n.setASonicMetricLibraryCoverage
            : null,
      ),
      _StatMetric(
        label: l10n.setASonicMetricAvgBpm,
        value: bpmValue,
        detail: bpmRange,
      ),
      _StatMetric(
        label: l10n.setASonicMetricAvgEnergy,
        value: energyPct,
        detail: l10n.setASonicMetricScale,
      ),
      _StatMetric(
        label: l10n.setASonicMetricAvgBrightness,
        value: brightnessPct,
        detail: l10n.setASonicMetricSpectralCentroid,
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
            l10n.setASonicMoodDistribution,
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
            '${_formatSonicInt(count)} · $percent%',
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
