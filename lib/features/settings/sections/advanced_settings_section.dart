import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/desktop/desktop_shortcuts.dart';
import '../../../core/lyrics/lyrics_engine.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/l10n.dart';
import '../desktop_settings_section.dart';
import '../settings_widgets.dart';

class AdvancedSettingsSection extends ConsumerStatefulWidget {
  const AdvancedSettingsSection({super.key});

  @override
  ConsumerState<AdvancedSettingsSection> createState() =>
      _AdvancedSettingsSectionState();
}

class _AdvancedSettingsSectionState
    extends ConsumerState<AdvancedSettingsSection> {
  bool _checkingLyricsConformance = false;
  bool? _lyricsConformanceOk;
  String? _lyricsConformanceSummary;

  Future<void> _runLyricsConformanceCheck() async {
    final track = ref.read(playbackProvider).currentTrack;
    final messenger = ScaffoldMessenger.of(context);
    if (track == null) {
      setState(() {
        _lyricsConformanceOk = null;
        _lyricsConformanceSummary =
            'No active track. Start playback to check lyrics conformance.';
      });
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Start playing a track to check lyrics conformance.'),
        ),
      );
      return;
    }

    setState(() {
      _checkingLyricsConformance = true;
    });

    try {
      final entries = await ref.read(trackLyricsProvider(track.id).future);
      if (!mounted) return;
      if (entries.isEmpty) {
        setState(() {
          _checkingLyricsConformance = false;
          _lyricsConformanceOk = null;
          _lyricsConformanceSummary =
              'No structured lyrics found for "${track.title}".';
        });
        messenger.showSnackBar(
          SnackBar(
            content: Text('No structured lyrics found for "${track.title}".'),
          ),
        );
        return;
      }

      final preferred = selectPreferredLyrics(entries);
      final results =
          <
            ({
              StructuredLyrics entry,
              PreparedLyrics prep,
              LyricsConformanceReport report,
            })
          >[
            for (final entry in entries)
              () {
                final prep = prepareLyrics(entry);
                final report = checkLyricsConformance(entry, prep);
                return (entry: entry, prep: prep, report: report);
              }(),
          ];
      final allOk = results.every((r) => r.report.ok);
      final issueCount = results.where((r) => !r.report.ok).length;
      final summary = allOk
          ? 'PASS · "${track.title}" (${results.length} ${results.length == 1 ? 'entry' : 'entries'})'
          : 'ISSUES ($issueCount/${results.length}) · "${track.title}"';

      setState(() {
        _checkingLyricsConformance = false;
        _lyricsConformanceOk = allOk;
        _lyricsConformanceSummary = summary;
      });

      await showDialog<void>(
        context: context,
        builder: (dialogCtx) {
          final c = dialogCtx.colors;
          return AlertDialog(
            backgroundColor: c.elevated,
            title: Row(
              children: [
                Icon(
                  allOk ? LucideIcons.circleCheck : LucideIcons.circleAlert,
                  size: 18,
                  color: allOk ? c.ok : c.err,
                ),
                const SizedBox(width: 8),
                const Expanded(child: Text('Lyrics Conformance')),
              ],
            ),
            content: SizedBox(
              width: 440,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 420),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${track.title}${track.formattedArtist.isNotEmpty ? ' · ${track.formattedArtist}' : ''}',
                        style: TextStyle(
                          color: c.text,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      for (var i = 0; i < results.length; i++) ...[
                        if (i > 0) Divider(height: 16, color: c.line),
                        Builder(
                          builder: (_) {
                            final r = results[i];
                            final isPreferred = identical(r.entry, preferred);
                            final meta = <String>[
                              r.entry.lang.isNotEmpty ? r.entry.lang : 'und',
                              if (r.entry.kind.isNotEmpty) r.entry.kind,
                              if (r.entry.source.isNotEmpty) r.entry.source,
                              r.prep.mode.name,
                              if (isPreferred) 'preferred',
                            ].join(' · ');
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      r.report.ok
                                          ? LucideIcons.check
                                          : LucideIcons.circleAlert,
                                      size: 14,
                                      color: r.report.ok ? c.ok : c.err,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '${r.report.ok ? 'PASS' : 'FAIL'} · $meta',
                                        style: TextStyle(
                                          color: r.report.ok ? c.ok : c.err,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                if (r.report.notes.isEmpty)
                                  Text(
                                    'No agent or word-cue checks applicable.',
                                    style: TextStyle(
                                      color: c.dim,
                                      fontSize: 12,
                                    ),
                                  )
                                else
                                  for (final note in r.report.notes)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        left: 20,
                                        top: 2,
                                      ),
                                      child: Text(
                                        '• $note',
                                        style: TextStyle(
                                          color: c.dim,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: Text(dialogCtx.l10n.commonClose),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checkingLyricsConformance = false;
        _lyricsConformanceOk = false;
        _lyricsConformanceSummary = 'Check failed: $e';
      });
      messenger.showSnackBar(
        SnackBar(content: Text('Lyrics conformance check failed: $e')),
      );
    }
  }

  String _extensionSubtitle(
    ServerConfig? srv,
    String extName,
    String desc, {
    int? minVersion,
  }) {
    if (srv == null) return desc;
    OpenSubsonicExtension? matched;
    for (final ext in srv.extensions) {
      if (ext.name.toLowerCase() == extName.toLowerCase()) {
        matched = ext;
        break;
      }
    }
    if (matched == null) {
      return '$desc · Not supported by ${srv.name}';
    }
    if (minVersion != null && !matched.versions.any((v) => v >= minVersion)) {
      return '$desc · Requires v$minVersion+ (${srv.name} has v${matched.versions.join(', v')})';
    }
    final verLabel = matched.versions.isEmpty
        ? ''
        : ' (v${matched.versions.join(', v')})';
    return '$desc · Supported by ${srv.name}$verLabel';
  }

  Widget _buildExtensionRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required bool supported,
    required ValueChanged<bool>? onChanged,
  }) {
    final c = context.colors;
    return SettingsToggleRow(
      icon: icon,
      iconColor: supported && value ? c.accent : c.dim,
      title: title,
      subtitle: subtitle,
      value: value,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final srv = ref.watch(activeServerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          subheading: l10n.settingsOpenSubsonicExtensions,
          topPadding: 12,
          children: [
            _buildExtensionRow(
              context,
              icon: LucideIcons.send,
              title: l10n.settingsExtFormPost,
              subtitle: _extensionSubtitle(
                srv,
                'formPost',
                'Send API calls as form POST when supported',
              ),
              value: settings.extFormPost,
              supported: srv == null || srv.supportsExtension('formPost'),
              onChanged: (v) =>
                  ref.read(settingsProvider.notifier).setExtFormPost(v),
            ),
            _buildExtensionRow(
              context,
              icon: LucideIcons.alignLeft,
              title: l10n.settingsExtSongLyrics,
              subtitle: _extensionSubtitle(
                srv,
                'songLyrics',
                'Fetch synced lyrics by song ID',
              ),
              value: settings.extSongLyrics,
              supported: srv == null || srv.supportsExtension('songLyrics'),
              onChanged: (v) =>
                  ref.read(settingsProvider.notifier).setExtSongLyrics(v),
            ),
            _buildExtensionRow(
              context,
              icon: LucideIcons.micVocal,
              title: l10n.settingsExtSongLyricsV2,
              subtitle: _extensionSubtitle(
                srv,
                'songLyrics',
                'Use enhanced word-level timing & agent roles',
                minVersion: 2,
              ),
              value: settings.extSongLyrics && settings.extSongLyricsV2,
              supported:
                  srv == null ||
                  srv.supportsExtension('songLyrics', minVersion: 2),
              onChanged: settings.extSongLyrics
                  ? (v) =>
                        ref.read(settingsProvider.notifier).setExtSongLyricsV2(v)
                  : null,
            ),
            _buildExtensionRow(
              context,
              icon: LucideIcons.audioLines,
              title: l10n.settingsExtSonicSimilarity,
              subtitle: _extensionSubtitle(
                srv,
                'sonicSimilarity',
                'Use audio-based similarity for mixes when supported',
              ),
              value: settings.extSonicSimilarity,
              supported:
                  srv == null || srv.supportsExtension('sonicSimilarity'),
              onChanged: (v) =>
                  ref.read(settingsProvider.notifier).setExtSonicSimilarity(v),
            ),
            _buildExtensionRow(
              context,
              icon: LucideIcons.listOrdered,
              title: l10n.settingsExtIndexBasedQueue,
              subtitle: _extensionSubtitle(
                srv,
                'indexBasedQueue',
                'Sync duplicate-safe active index with play queue',
              ),
              value: settings.extIndexBasedQueue,
              supported:
                  srv == null || srv.supportsExtension('indexBasedQueue'),
              onChanged: (v) =>
                  ref.read(settingsProvider.notifier).setExtIndexBasedQueue(v),
            ),
            _buildExtensionRow(
              context,
              icon: LucideIcons.activity,
              title: l10n.settingsExtPlaybackReport,
              subtitle: _extensionSubtitle(
                srv,
                'playbackReport',
                'Report real-time playback state to server',
              ),
              value: settings.extPlaybackReport,
              supported: srv == null || srv.supportsExtension('playbackReport'),
              onChanged: (v) =>
                  ref.read(settingsProvider.notifier).setExtPlaybackReport(v),
            ),
            _buildExtensionRow(
              context,
              icon: LucideIcons.clock,
              title: l10n.settingsExtTranscodeOffset,
              subtitle: _extensionSubtitle(
                srv,
                'transcodeOffset',
                'Allow mid-song handoff & server-side transcode seeks',
              ),
              value: settings.extTranscodeOffset,
              supported:
                  srv == null || srv.supportsExtension('transcodeOffset'),
              onChanged: (v) =>
                  ref.read(settingsProvider.notifier).setExtTranscodeOffset(v),
            ),
          ],
        ),
        SettingsEditorialList(
          subheading: l10n.settingsToolsAndDiagnostics,
          children: [
            if (isDesktopOS)
              SettingsActionRow(
                icon: LucideIcons.keyboard,
                title: l10n.settingsKeyboardShortcuts,
                subtitle: l10n.settingsKeyboardShortcutsSubtitle,
                onTap: () => unawaited(showKeyboardShortcutsDialog(context)),
              ),
            SettingsActionRow(
              icon: LucideIcons.terminal,
              title: l10n.settingsAppLogs,
              subtitle: l10n.settingsAppLogsSubtitle,
              onTap: () => context.push('/logs'),
            ),
            SettingsActionRow(
              icon: _lyricsConformanceOk == null
                  ? LucideIcons.micVocal
                  : (_lyricsConformanceOk!
                        ? LucideIcons.circleCheck
                        : LucideIcons.circleAlert),
              iconColor: _lyricsConformanceOk == null
                  ? c.dim
                  : (_lyricsConformanceOk! ? c.ok : c.err),
              title: l10n.settingsCheckLyricsConformance,
              subtitle:
                  _lyricsConformanceSummary ??
                  'Validate current track structured lyrics & cue offsets',
              subtitleColor: _lyricsConformanceOk == false ? c.err : c.dim,
              trailing: _checkingLyricsConformance
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              onTap: _checkingLyricsConformance
                  ? null
                  : () => unawaited(_runLyricsConformanceCheck()),
            ),
          ],
        ),
      ],
    );
  }
}
