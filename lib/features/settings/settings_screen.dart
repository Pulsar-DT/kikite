import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/equalizer.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/playback_quality.dart';
import '../../core/audio/player_service.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/desktop/update_service.dart';
import '../../core/downloads/download_folder_service.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/lyrics/lyrics_engine.dart';
import '../../core/routing/deep_link.dart';
import '../../core/sessions/shared_session_controller.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../core/updates/update_checker.dart' hide compareSemver;
import '../../core/web/web_settings.dart';
import '../downloads/downloads_screen.dart';
import '../shares/shares_sheet.dart';
import '../upload/upload_sheet.dart';
import 'desktop_settings_section.dart';

/// Single scrollable grouped settings screen with live search filter.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _filter = '';
  bool _checkingLyricsConformance = false;
  bool? _lyricsConformanceOk;
  String? _lyricsConformanceSummary;
  bool _openingInApp = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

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
          <({StructuredLyrics entry, PreparedLyrics prep, LyricsConformanceReport report})>[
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
                                    style: TextStyle(color: c.dim, fontSize: 12),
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
                child: const Text('Close'),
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
    final verLabel =
        matched.versions.isEmpty ? '' : ' (v${matched.versions.join(', v')})';
    return '$desc · Supported by ${srv.name}$verLabel';
  }

  Widget _buildExtensionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required bool supported,
    required ValueChanged<bool>? onChanged,
  }) {
    final c = context.colors;
    return SwitchListTile(
      secondary: Icon(
        icon,
        size: 18,
        color: supported && value ? c.accent : c.dim,
      ),
      title: Text(title),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: c.dim, fontSize: 12),
      ),
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _buildQualityDropdown({
    required String keyPrefix,
    required AudioQualityPreset preset,
    required TranscodeProfileSelection? serverProfile,
    required List<OnzokuTranscodeProfileItem> onzokuProfiles,
    required ValueChanged<AudioQualityPreset> onPresetSelected,
    required ValueChanged<TranscodeProfileSelection> onProfileSelected,
  }) {
    if (onzokuProfiles.isNotEmpty) {
      final items = <DropdownMenuItem<String>>[
        DropdownMenuItem(
          value: 'preset:${AudioQualityPreset.max.id}',
          child: Text(AudioQualityPreset.max.label),
        ),
      ];
      final seenValues = <String>{'preset:${AudioQualityPreset.max.id}'};
      final profileById = <String, OnzokuTranscodeProfileItem>{};
      for (final p in onzokuProfiles) {
        final val = 'profile:${p.id}';
        if (!seenValues.add(val)) continue;
        profileById[p.id] = p;
        final label = p.bitRate > 0
            ? '${p.format.toUpperCase()} · ${p.bitRate} kbps'
            : '${p.format.toUpperCase()} · Lossless';
        items.add(DropdownMenuItem(value: val, child: Text(label)));
      }

      final currentValue = serverProfile != null
          ? 'profile:${serverProfile.id}'
          : 'preset:${preset.id}';
      if (!seenValues.contains(currentValue)) {
        items.add(
          DropdownMenuItem(
            value: currentValue,
            child: Text(serverProfile?.label ?? preset.label),
          ),
        );
      }

      return DropdownButtonFormField<String>(
        key: ValueKey('${keyPrefix}_onzoku_$currentValue'),
        initialValue: currentValue,
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        items: items,
        onChanged: (value) {
          if (value == null) return;
          if (value.startsWith('preset:')) {
            final presetId = value.substring('preset:'.length);
            onPresetSelected(AudioQualityPreset.fromId(presetId));
          } else if (value.startsWith('profile:')) {
            final profileId = value.substring('profile:'.length);
            final matched = profileById[profileId];
            if (matched != null) {
              onProfileSelected(
                TranscodeProfileSelection(
                  id: matched.id,
                  format: matched.format,
                  bitRate: matched.bitRate,
                ),
              );
            } else if (serverProfile != null && serverProfile.id == profileId) {
              onProfileSelected(serverProfile);
            }
          }
        },
      );
    }

    if (serverProfile != null) {
      final currentValue = 'profile:${serverProfile.id}';
      return DropdownButtonFormField<String>(
        key: ValueKey('${keyPrefix}_saved_profile_$currentValue'),
        initialValue: currentValue,
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        items: [
          DropdownMenuItem(
            value: currentValue,
            child: Text(serverProfile.label),
          ),
          for (final p in AudioQualityPreset.values)
            DropdownMenuItem(
              value: 'preset:${p.id}',
              child: Text(p.label),
            ),
        ],
        onChanged: (value) {
          if (value == null) return;
          if (value.startsWith('preset:')) {
            final presetId = value.substring('preset:'.length);
            onPresetSelected(AudioQualityPreset.fromId(presetId));
          }
        },
      );
    }

    return DropdownButtonFormField<AudioQualityPreset>(
      key: ValueKey('${keyPrefix}_preset_${preset.id}'),
      initialValue: preset,
      decoration: const InputDecoration(
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: [
        for (final p in AudioQualityPreset.values)
          DropdownMenuItem(value: p, child: Text(p.label)),
      ],
      onChanged: (selected) {
        if (selected != null) {
          onPresetSelected(selected);
        }
      },
    );
  }

  bool _matches(String keywords) {
    final q = _filter.trim().toLowerCase();
    if (q.isEmpty) return true;
    return keywords.toLowerCase().contains(q);
  }

  Future<void> _openInKikiteApp(ServerConfig srv) async {
    if (_openingInApp) return;
    setState(() => _openingInApp = true);
    try {
      String? apiKey;
      if (srv.authMode == AuthMode.apiKey && srv.credential.trim().isNotEmpty) {
        apiKey = srv.credential.trim();
      } else if (srv.isOnzoku && srv.isAdmin) {
        final client = ref.read(subsonicClientProvider);
        if (client != null) {
          try {
            final minted = await client.createOnzokuApiKey(
              name: 'Kikite App (from Web)',
              user: srv.username,
            );
            if (minted.key.trim().isNotEmpty) {
              apiKey = minted.key.trim();
            }
          } catch (_) {
            // Fall back cleanly to URL + name without an API key.
          }
        }
      }
      final uri = buildKikiteAddServerDeepLinkUri(
        url: srv.baseUrl,
        name: srv.name,
        apiKey: apiKey,
        username: srv.username,
      );
      openExternalUrl(uri.toString());
    } finally {
      if (mounted) {
        setState(() => _openingInApp = false);
      }
    }
  }

  Future<void> _openExternalLink(BuildContext context, String url) async {
    final opened = await DesktopUpdateService.openExternalUrl(url);
    if (!opened && context.mounted) {
      await Clipboard.setData(ClipboardData(text: url));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Copied $url to clipboard')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final srvState = ref.watch(serversProvider);
    final srv = srvState.activeServer;
    final onzokuProfiles =
        ref.watch(onzokuTranscodeProfilesProvider).asData?.value ?? const [];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('Settings'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _filter = v),
                decoration: InputDecoration(
                  hintText: 'Search settings…',
                  prefixIcon: Icon(LucideIcons.search, size: 18, color: c.dim),
                  suffixIcon: _filter.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _filter = '');
                          },
                          icon: Icon(LucideIcons.x, size: 16, color: c.dim),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppTokens.spaceLg),
              if (_matches('servers account url api token onzoku switch sign out logout shares links open kikite app native desktop')) ...[
                _SettingsSection(
                  title: 'Servers',
                  children: [
                    ListTile(
                      leading: ServerBrandIcon(
                        isOnzoku: srv?.isOnzoku == true,
                        size: 18,
                      ),
                      title: Text(srv?.name ?? 'No server connected'),
                      subtitle: Text(
                        srv == null
                            ? 'Add Onzoku or an OpenSubsonic server'
                            : '${srv.baseUrl} · ${srv.serverType} ${srv.serverVersion}',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: () {
                        final locked = ref.read(webSettingsProvider).serverLock;
                        if (locked && srv != null) {
                          context.push('/auth/add', extra: srv);
                        } else {
                          context.push('/auth');
                        }
                      },
                    ),
                    if (srv != null)
                      ListTile(
                        leading: const Icon(LucideIcons.scanSearch, size: 18),
                        title: const Text('Library scan status'),
                        subtitle: Text(
                          srvState.scanStatus == null
                              ? 'Scan status unavailable'
                              : (srvState.scanStatus!.scanning
                                    ? 'Scanning… ${srvState.scanStatus!.count} tracks indexed'
                                    : '${srvState.scanStatus!.count} tracks · ${srvState.scanStatus!.folderCount} folders${srvState.scanStatus!.lastScan.isNotEmpty ? ' · last ${srvState.scanStatus!.lastScan.split('T').first}' : ''}'),
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        trailing: srv.isAdmin
                            ? TextButton(
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: srvState.scanStatus?.scanning == true
                                    ? null
                                    : () async {
                                        final client = ref.read(
                                          subsonicClientProvider,
                                        );
                                        if (client == null) return;
                                        try {
                                          await client.startScan();
                                          await ref
                                              .read(serversProvider.notifier)
                                              .refreshActiveStatus();
                                        } on SubsonicException catch (e) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Scan failed: ${e.message}',
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                child: Text(
                                  srvState.scanStatus?.scanning == true
                                      ? 'Scanning…'
                                      : 'Start scan',
                                ),
                              )
                            : null,
                      ),
                    if (srv != null &&
                        (ref.watch(uploadSupportedProvider).asData?.value ??
                            false))
                      ListTile(
                        leading: const Icon(LucideIcons.upload, size: 18),
                        title: const Text('Upload music'),
                        subtitle: Text(
                          'Send audio files or archives via upload.view',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        trailing: const Icon(
                          LucideIcons.chevronRight,
                          size: 16,
                        ),
                        onTap: () => showUploadDialog(context, ref),
                      ),
                    if (srv != null)
                      ListTile(
                        leading: const Icon(LucideIcons.share2, size: 18),
                        title: const Text('Manage shares'),
                        subtitle: Text(
                          'View, copy, or revoke your shared media links',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        trailing: const Icon(LucideIcons.chevronRight, size: 16),
                        onTap: () => showSharesManagerDialog(context, ref),
                      ),
                    if (kIsWeb && srv != null)
                      ListTile(
                        leading: Icon(
                          LucideIcons.externalLink,
                          size: 18,
                          color: c.accent,
                        ),
                        title: const Text('Open in Kikite App'),
                        subtitle: Text(
                          'Sign in to ${srv.name} in the installed desktop or mobile app',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        trailing: _openingInApp
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(LucideIcons.chevronRight, size: 16),
                        onTap: _openingInApp
                            ? null
                            : () => unawaited(_openInKikiteApp(srv)),
                      ),
                    if (srv != null && srv.canOpenAdmin)
                      ListTile(
                        leading: Icon(
                          LucideIcons.shield,
                          size: 18,
                          color: c.accent,
                        ),
                        title: const Text('Server admin'),
                        subtitle: Text(
                          'Overview, scan, users, keys, integrations, lyrics, transcode & logs',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        trailing: const Icon(LucideIcons.chevronRight, size: 16),
                        onTap: () => context.push('/admin'),
                      ),
                    if (srv != null)
                      ListTile(
                        leading: Icon(
                          LucideIcons.logOut,
                          size: 18,
                          color: c.err,
                        ),
                        title: const Text('Sign out'),
                        subtitle: Text(
                          srv.username.isNotEmpty
                              ? 'Signed in as ${srv.username}'
                              : 'Clear active session for ${srv.name}',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        onTap: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialogCtx) => AlertDialog(
                              backgroundColor: c.elevated,
                              title: const Text('Sign out?'),
                              content: Text(
                                'Remove ${srv.name} and clear the active session on this device?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogCtx).pop(false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: c.err,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () =>
                                      Navigator.of(dialogCtx).pop(true),
                                  child: const Text('Sign out'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true || !context.mounted) return;
                          await ref
                              .read(playbackControllerProvider)
                              .onServerSwitched();
                          await ref
                              .read(serversProvider.notifier)
                              .removeServer(srv.id);
                          if (!context.mounted) return;
                          final router = GoRouter.maybeOf(context);
                          if (router != null && router.canPop()) {
                            router.pop();
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              if (_matches(
                'appearance theme dark light amoled accent teal color background blur gradient solid dynamic app icon launcher desktop top bar search command',
              )) ...[
                _SettingsSection(
                  title: 'Appearance',
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.spaceMd,
                        vertical: AppTokens.spaceSm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Theme',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final m in AppThemeMode.values)
                                Builder(
                                  builder: (context) {
                                    final preview = AppColors.from(
                                      m,
                                      settings.accent,
                                    );
                                    final selected = settings.themeMode == m;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.radiusMd,
                                      ),
                                      onTap: () => ref
                                          .read(settingsProvider.notifier)
                                          .setTheme(m),
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: preview.bg,
                                          borderRadius: BorderRadius.circular(
                                            AppTokens.radiusMd,
                                          ),
                                          border: Border.all(
                                            color: selected
                                                ? c.accent
                                                : preview.line,
                                            width: selected ? 1.8 : 1,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 10,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: preview.card,
                                                borderRadius:
                                                    const BorderRadius.horizontal(
                                                      left: Radius.circular(3),
                                                    ),
                                              ),
                                            ),
                                            Container(
                                              width: 6,
                                              height: 16,
                                              color: preview.secondary,
                                            ),
                                            Container(
                                              width: 6,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: preview.accent,
                                                borderRadius:
                                                    const BorderRadius.horizontal(
                                                      right: Radius.circular(3),
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              m.label,
                                              style: TextStyle(
                                                color: preview.text,
                                                fontSize: 12.5,
                                                fontWeight: selected
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.spaceMd),
                          Text(
                            'Accent color',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final acc in AppAccent.values)
                                Tooltip(
                                  message: acc.label,
                                  child: Semantics(
                                    label: acc.label,
                                    button: true,
                                    selected: settings.accent == acc,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () => ref
                                          .read(settingsProvider.notifier)
                                          .setAccent(acc),
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 240,
                                        ),
                                        curve: Curves.easeOutCubic,
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: acc.color,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          border: Border.all(
                                            color: settings.accent == acc
                                                ? c.text
                                                : Colors.transparent,
                                            width: 2.5,
                                          ),
                                        ),
                                        child: settings.accent == acc
                                            ? Center(
                                                child: Icon(
                                                  LucideIcons.check,
                                                  size: 16,
                                                  color: acc.onAccent,
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.spaceMd),
                          Text(
                            'Background ambience',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<AmbienceStyle>(
                            showSelectedIcon: false,
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              padding: WidgetStatePropertyAll(
                                EdgeInsets.symmetric(horizontal: 6),
                              ),
                            ),
                            segments: [
                              for (final b in AmbienceStyle.values)
                                ButtonSegment(
                                  value: b,
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(b.label, maxLines: 1),
                                  ),
                                ),
                            ],
                            selected: {settings.ambienceStyle},
                            onSelectionChanged: (sel) => ref
                                .read(settingsProvider.notifier)
                                .setAmbienceStyle(sel.first),
                          ),
                        ],
                      ),
                    ),
                    if (kIsWeb ||
                        defaultTargetPlatform == TargetPlatform.linux ||
                        defaultTargetPlatform == TargetPlatform.macOS ||
                        defaultTargetPlatform == TargetPlatform.windows)
                      SwitchListTile(
                        secondary: const Icon(LucideIcons.search, size: 18),
                        value: settings.showDesktopTopSearchBar,
                        title: const Text('Desktop top bar search'),
                        subtitle: Text(
                          'Show the floating search bar at the top of the desktop shell',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        onChanged: (v) => unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .setShowDesktopTopSearchBar(v),
                        ),
                      ),
                    if (!kIsWeb &&
                        defaultTargetPlatform == TargetPlatform.android)
                      SwitchListTile(
                        secondary: Icon(
                          LucideIcons.sparkles,
                          size: 18,
                          color: c.dim,
                        ),
                        value: settings.dynamicAppIcon,
                        title: const Text('Dynamic app icon'),
                        subtitle: Text(
                          'Match launcher icon to accent color (brief launcher refresh on change)',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        onChanged: (v) => ref
                            .read(settingsProvider.notifier)
                            .setDynamicAppIcon(v),
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              if (_matches(
                'expanded player layout immersive docked specs audio quality bottom bar side panel queue lyrics default tab ambient visualizer',
              )) ...[
                _SettingsSection(
                  title: 'Expanded Player Layout',
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.spaceMd,
                        vertical: AppTokens.spaceSm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Layout preset',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: 'immersive',
                                label: Text('Immersive'),
                              ),
                              ButtonSegment(
                                value: 'docked_specs',
                                label: Text('Docked + Specs'),
                              ),
                            ],
                            selected: {
                              settings.expandedPlayerLayout == 'docked_specs'
                                  ? 'docked_specs'
                                  : 'immersive',
                            },
                            onSelectionChanged: (sel) => unawaited(
                              ref
                                  .read(settingsProvider.notifier)
                                  .setExpandedPlayerLayout(sel.first),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            settings.expandedPlayerLayout == 'docked_specs'
                                ? 'Compact artwork paired with inline audio specs and docked controls.'
                                : 'Large centered artwork with spacious immersive playback controls.',
                            style: TextStyle(color: c.dim, fontSize: 12),
                          ),
                          const SizedBox(height: AppTokens.spaceMd),
                          Text(
                            'Default side panel tab',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: 'lyrics',
                                label: Text('Lyrics'),
                              ),
                              ButtonSegment(
                                value: 'queue',
                                label: Text('Queue'),
                              ),
                            ],
                            selected: {
                              settings.expandedDefaultPanelTab == 'queue'
                                  ? 'queue'
                                  : 'lyrics',
                            },
                            onSelectionChanged: (sel) => unawaited(
                              ref
                                  .read(settingsProvider.notifier)
                                  .setExpandedDefaultPanelTab(sel.first),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(LucideIcons.audioLines, size: 18),
                      value: settings.expandedShowAudioSpecs,
                      title: const Text('Show inline audio specs'),
                      subtitle: Text(
                        'Display codec, sample rate, bit depth, and bitrate pills on the player',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      onChanged: (v) => unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setExpandedShowAudioSpecs(v),
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(
                        LucideIcons.slidersHorizontal,
                        size: 18,
                      ),
                      value: settings.expandedShowBottomBar,
                      title: const Text('Show persistent bottom bar'),
                      subtitle: Text(
                        'Keep the docked transport and scrubber bar visible at the bottom',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      onChanged: (v) => unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setExpandedShowBottomBar(v),
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(
                        LucideIcons.panelRightOpen,
                        size: 18,
                      ),
                      value: settings.expandedShowSidePanel,
                      title: const Text('Show side panel (Queue / Lyrics)'),
                      subtitle: Text(
                        'Open the side panel alongside artwork on wide screens',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      onChanged: (v) => unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setExpandedShowSidePanel(v),
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(LucideIcons.sparkles, size: 18),
                      value: settings.expandedShowVisualizer,
                      title: const Text('Show ambient visualizer'),
                      subtitle: Text(
                        'Render subtle audio-reactive ambience behind the expanded player',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      onChanged: (v) => unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .setExpandedShowVisualizer(v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              if (_matches(
                'playback audio quality max mp3 opus aac replaygain preamp pre-amp loudness gapless streaming bitrate crossfade fade equalizer eq bands preset output device keep screen on wake lock wakelock sleep timer',
              )) ...[
                _SettingsSection(
                  title: 'Playback',
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.spaceMd,
                        vertical: AppTokens.spaceSm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMobilePlatform && settings.adaptiveQuality
                                ? 'Streaming quality (Wi-Fi)'
                                : 'Streaming quality',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          _buildQualityDropdown(
                            keyPrefix: 'streaming_quality',
                            preset: settings.audioQuality,
                            serverProfile: settings.serverTranscodeProfile,
                            onzokuProfiles: onzokuProfiles,
                            onPresetSelected: (preset) => ref
                                .read(settingsProvider.notifier)
                                .setAudioQuality(preset),
                            onProfileSelected: (profile) => ref
                                .read(settingsProvider.notifier)
                                .setServerTranscodeProfile(profile),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${settings.serverTranscodeProfile?.subtitle ?? settings.audioQuality.subtitle}. Changes apply to the next track.',
                            style: TextStyle(color: c.dim, fontSize: 12),
                          ),
                          const SizedBox(height: AppTokens.spaceMd),
                          Text(
                            'ReplayGain',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<ReplayGainMode>(
                            showSelectedIcon: false,
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              padding: WidgetStatePropertyAll(
                                EdgeInsets.symmetric(horizontal: 6),
                              ),
                            ),
                            segments: [
                              for (final rg in ReplayGainMode.values)
                                ButtonSegment(
                                  value: rg,
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(rg.label, maxLines: 1),
                                  ),
                                ),
                            ],
                            selected: {settings.replayGainMode},
                            onSelectionChanged: (sel) => ref
                                .read(settingsProvider.notifier)
                                .setReplayGainMode(sel.first),
                          ),
                          if (settings.replayGainMode != ReplayGainMode.off) ...[
                            const SizedBox(height: AppTokens.spaceMd),
                            Builder(
                              builder: (context) {
                                final rawDb = settings.replayGainPreAmpDb.clamp(
                                  -6.0,
                                  6.0,
                                );
                                final db = rawDb.abs() < 0.05 ? 0.0 : rawDb;
                                final dbLabel = db > 0
                                    ? '+${db.toStringAsFixed(1)} dB'
                                    : '${db.toStringAsFixed(1)} dB';
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'ReplayGain pre-amp',
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodyMedium,
                                        ),
                                        Text(
                                          dbLabel,
                                          style: TextStyle(
                                            color: c.accent,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    Slider(
                                      value: db,
                                      min: -6.0,
                                      max: 6.0,
                                      divisions: 24,
                                      label: dbLabel,
                                      onChanged: (v) => ref
                                          .read(settingsProvider.notifier)
                                          .setReplayGainPreAmpDb(v),
                                    ),
                                    Text(
                                      'Adjusts loudness target before anti-clipping peak limiting.',
                                      style: TextStyle(
                                        color: c.dim,
                                        fontSize: 12,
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
                    SwitchListTile(
                      secondary: Icon(
                        LucideIcons.infinity,
                        size: 18,
                        color: c.dim,
                      ),
                      value: settings.gaplessEnabled,
                      title: const Text('Gapless playback'),
                      subtitle: Text(
                        'Seamless transitions between consecutive tracks',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setGaplessEnabled(v),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.spaceMd,
                        vertical: AppTokens.spaceXs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Crossfade',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              Text(
                                settings.crossfadeSeconds == 0
                                    ? 'Off'
                                    : '${settings.crossfadeSeconds}s',
                                style: TextStyle(
                                  color: settings.crossfadeSeconds > 0
                                      ? c.accent
                                      : c.dim,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: settings.crossfadeSeconds
                                .clamp(0, 12)
                                .toDouble(),
                            min: 0,
                            max: 12,
                            divisions: 12,
                            label: settings.crossfadeSeconds == 0
                                ? 'Off'
                                : '${settings.crossfadeSeconds}s',
                            onChanged: (v) => unawaited(
                              ref
                                  .read(settingsProvider.notifier)
                                  .setCrossfadeSeconds(v.round()),
                            ),
                          ),
                          Text(
                            'Smoothly fades between consecutive tracks when enabled.',
                            style: TextStyle(color: c.dim, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (isDesktopOS) ...[
                      Divider(height: 1, color: c.line),
                      _AudioOutputDeviceTile(
                        selectedDeviceId: settings.audioDeviceId,
                        onSelected: (id) => unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .setAudioDeviceId(id),
                        ),
                      ),
                      Divider(height: 1, color: c.line),
                      _DesktopEqualizerPanel(
                        config: settings.equalizerConfig,
                        onChanged: (cfg) => unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .setEqualizerConfig(cfg),
                        ),
                      ),
                    ],
                    SwitchListTile(
                      secondary: Icon(
                        LucideIcons.listPlus,
                        size: 18,
                        color: c.dim,
                      ),
                      value: settings.autoExtendEnabled,
                      title: const Text('Auto-extend queue'),
                      subtitle: Text(
                        'Append similar tracks when fewer than 2 songs remain',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setAutoExtendEnabled(v),
                    ),
                    Divider(height: 1, color: c.line),
                    ListTile(
                      leading: Icon(
                        LucideIcons.monitorSpeaker,
                        size: 18,
                        color: c.dim,
                      ),
                      title: const Text('Device name'),
                      subtitle: Text(
                        settings.sessionDeviceName.isNotEmpty
                            ? settings.sessionDeviceName
                            : defaultSessionDeviceName(),
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: Icon(
                        LucideIcons.pencil,
                        size: 15,
                        color: c.faint,
                      ),
                      onTap: () => _editSessionDeviceName(
                        context,
                        ref,
                        settings.sessionDeviceName.isNotEmpty
                            ? settings.sessionDeviceName
                            : defaultSessionDeviceName(),
                      ),
                    ),
                    if (isMobilePlatform) ...[
                      SwitchListTile(
                        secondary: Icon(
                          LucideIcons.signal,
                          size: 18,
                          color: c.dim,
                        ),
                        value: settings.adaptiveQuality,
                        title: const Text('Network-adaptive quality'),
                        subtitle: Text(
                          'Use independent mobile data quality (${settings.mobileServerTranscodeProfile?.label ?? settings.mobileAudioQuality.label}) on next track',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        onChanged: (v) => ref
                            .read(settingsProvider.notifier)
                            .setAdaptiveQuality(v),
                      ),
                      if (settings.adaptiveQuality)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppTokens.spaceMd,
                            0,
                            AppTokens.spaceMd,
                            AppTokens.spaceMd,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Mobile data quality',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 8),
                              _buildQualityDropdown(
                                keyPrefix: 'mobile_quality',
                                preset: settings.mobileAudioQuality,
                                serverProfile:
                                    settings.mobileServerTranscodeProfile,
                                onzokuProfiles: onzokuProfiles,
                                onPresetSelected: (preset) => ref
                                    .read(settingsProvider.notifier)
                                    .setMobileAudioQuality(preset),
                                onProfileSelected: (profile) => ref
                                    .read(settingsProvider.notifier)
                                    .setMobileServerTranscodeProfile(profile),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${settings.mobileServerTranscodeProfile?.subtitle ?? settings.mobileAudioQuality.subtitle}. Applied automatically when your device switches to mobile data.',
                                style: TextStyle(color: c.dim, fontSize: 12),
                              ),
                              const SizedBox(height: AppTokens.spaceSm),
                              Text(
                                settings.networkCondition ==
                                        NetworkCondition.offline
                                    ? 'Detected network: Offline (no internet connection)'
                                    : settings.networkCondition ==
                                          NetworkCondition.cellular
                                    ? 'Detected network: Mobile data (active override: ${settings.mobileServerTranscodeProfile?.label ?? settings.mobileAudioQuality.label})'
                                    : 'Detected network: Wi-Fi / Ethernet (using ${settings.serverTranscodeProfile?.label ?? settings.audioQuality.label})',
                                style: TextStyle(
                                  color: settings.networkCondition ==
                                          NetworkCondition.offline
                                      ? c.warn
                                      : settings.networkCondition ==
                                            NetworkCondition.cellular
                                      ? c.accent
                                      : c.faint,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                    if (isMobilePlatform)
                      SwitchListTile(
                        key: const Key('settings-keep-screen-on-switch'),
                        secondary: const Icon(LucideIcons.sun, size: 18),
                        value: settings.keepScreenOnWhilePlaying,
                        title: const Text('Keep screen on while playing'),
                        subtitle: Text(
                          'Prevent the screen from sleeping during active audio playback',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        onChanged: (v) => unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .setKeepScreenOnWhilePlaying(v),
                        ),
                      ),
                    ListTile(
                      leading: const Icon(LucideIcons.timer, size: 18),
                      title: const Text('Sleep timer'),
                      subtitle: Text(
                        switch (ref.watch(
                          playbackProvider.select((s) => s.sleepTimerMode),
                        )) {
                          SleepTimerMode.off => 'Off',
                          SleepTimerMode.endOfTrack => 'Pause at end of track',
                          SleepTimerMode.timed =>
                            '${(ref.watch(playbackProvider.select((s) => s.sleepRemaining?.inMinutes)) ?? 0) + 1}m remaining',
                        },
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: () => showSleepTimerDialog(context, ref),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              if (DownloadStorage.isSupported &&
                  _matches(
                    'offline downloads storage limit cap wifi wi-fi starred favorites auto download cache folder directory location path custom',
                  )) ...[
                _OfflineDownloadsSettingsSection(settings: settings),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              if (_matches(
                'opensubsonic extensions capabilities formPost post songLyrics v2 word sync enhanced sonicSimilarity indexBasedQueue playbackReport transcodeOffset',
              )) ...[
                _SettingsSection(
                  title: 'OpenSubsonic extensions',
                  children: [
                    _buildExtensionTile(
                      context,
                      icon: LucideIcons.send,
                      title: 'Use POST requests (formPost)',
                      subtitle: _extensionSubtitle(
                        srv,
                        'formPost',
                        'Send API calls as form POST when supported',
                      ),
                      value: settings.extFormPost,
                      supported:
                          srv == null || srv.supportsExtension('formPost'),
                      onChanged: (v) =>
                          ref.read(settingsProvider.notifier).setExtFormPost(v),
                    ),
                    _buildExtensionTile(
                      context,
                      icon: LucideIcons.alignLeft,
                      title: 'Structured lyrics (songLyrics)',
                      subtitle: _extensionSubtitle(
                        srv,
                        'songLyrics',
                        'Fetch synced lyrics by song ID',
                      ),
                      value: settings.extSongLyrics,
                      supported:
                          srv == null || srv.supportsExtension('songLyrics'),
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setExtSongLyrics(v),
                    ),
                    _buildExtensionTile(
                      context,
                      icon: LucideIcons.micVocal,
                      title: 'Word-sync lyrics (songLyrics v2)',
                      subtitle: _extensionSubtitle(
                        srv,
                        'songLyrics',
                        'Use enhanced word-level timing & agent roles',
                        minVersion: 2,
                      ),
                      value: settings.extSongLyrics && settings.extSongLyricsV2,
                      supported: srv == null ||
                          srv.supportsExtension('songLyrics', minVersion: 2),
                      onChanged: settings.extSongLyrics
                          ? (v) => ref
                              .read(settingsProvider.notifier)
                              .setExtSongLyricsV2(v)
                          : null,
                    ),
                    _buildExtensionTile(
                      context,
                      icon: LucideIcons.audioLines,
                      title: 'Sonic similarity (sonicSimilarity)',
                      subtitle: _extensionSubtitle(
                        srv,
                        'sonicSimilarity',
                        'Use audio-based similarity for mixes when supported',
                      ),
                      value: settings.extSonicSimilarity,
                      supported: srv == null ||
                          srv.supportsExtension('sonicSimilarity'),
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setExtSonicSimilarity(v),
                    ),
                    _buildExtensionTile(
                      context,
                      icon: LucideIcons.listOrdered,
                      title: 'Index-based queue (indexBasedQueue)',
                      subtitle: _extensionSubtitle(
                        srv,
                        'indexBasedQueue',
                        'Sync duplicate-safe active index with play queue',
                      ),
                      value: settings.extIndexBasedQueue,
                      supported: srv == null ||
                          srv.supportsExtension('indexBasedQueue'),
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setExtIndexBasedQueue(v),
                    ),
                    _buildExtensionTile(
                      context,
                      icon: LucideIcons.activity,
                      title: 'Playback reporting (playbackReport)',
                      subtitle: _extensionSubtitle(
                        srv,
                        'playbackReport',
                        'Report real-time playback state to server',
                      ),
                      value: settings.extPlaybackReport,
                      supported: srv == null ||
                          srv.supportsExtension('playbackReport'),
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setExtPlaybackReport(v),
                    ),
                    _buildExtensionTile(
                      context,
                      icon: LucideIcons.clock,
                      title: 'Transcode time offset (transcodeOffset)',
                      subtitle: _extensionSubtitle(
                        srv,
                        'transcodeOffset',
                        'Allow mid-song handoff & server-side transcode seeks',
                      ),
                      value: settings.extTranscodeOffset,
                      supported: srv == null ||
                          srv.supportsExtension('transcodeOffset'),
                      onChanged: (v) => ref
                          .read(settingsProvider.notifier)
                          .setExtTranscodeOffset(v),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              if (isDesktopOS &&
                  _matches(
                    'desktop mpris wake lock sleep inhibit discord rich presence musicbrainz caa cover priority updates github shortcuts',
                  )) ...[
                const DesktopSettingsSection(),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              if (_matches('about version kikite milestone logs diagnostics export debug crash lyrics conformance updates check release github repository source issues bug report links'))
                _SettingsSection(
                  title: 'About',
                  children: [
                    ListTile(
                      leading: const Icon(LucideIcons.info, size: 18),
                      title: const Text('Kikite'),
                      subtitle: Text(
                        'v${UpdateChecker.defaultAppVersion} · ${platformClientName()}',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                    ),
                    if (!kIsWeb) ...[
                      SwitchListTile(
                        secondary: const Icon(LucideIcons.refreshCw, size: 18),
                        value: settings.checkUpdatesEnabled,
                        title: const Text('Check for updates automatically'),
                        subtitle: Text(
                          'Periodically check GitHub Releases in the background',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        onChanged: (v) => unawaited(
                          ref
                              .read(settingsProvider.notifier)
                              .setCheckUpdatesEnabled(v),
                        ),
                      ),
                      const _AppUpdatesTile(),
                    ],
                    ListTile(
                      leading: const Icon(LucideIcons.terminal, size: 18),
                      title: const Text('App logs'),
                      subtitle: Text(
                        'View, filter, and export client logs',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: () => context.push('/logs'),
                    ),
                    ListTile(
                      leading: Icon(
                        _lyricsConformanceOk == null
                            ? LucideIcons.micVocal
                            : (_lyricsConformanceOk!
                                  ? LucideIcons.circleCheck
                                  : LucideIcons.circleAlert),
                        size: 18,
                        color: _lyricsConformanceOk == null
                            ? null
                            : (_lyricsConformanceOk! ? c.ok : c.err),
                      ),
                      title: const Text('Check lyrics conformance'),
                      subtitle: Text(
                        _lyricsConformanceSummary ??
                            'Validate current track structured lyrics & cue offsets',
                        style: TextStyle(
                          color: _lyricsConformanceOk == false ? c.err : c.dim,
                          fontSize: 12,
                        ),
                      ),
                      trailing: _checkingLyricsConformance
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: _checkingLyricsConformance
                          ? null
                          : () => unawaited(_runLyricsConformanceCheck()),
                    ),
                    Divider(height: 1, color: c.line.withValues(alpha: 0.55)),
                    ListTile(
                      leading: Icon(LucideIcons.code, size: 18, color: c.dim),
                      title: const Text('GitHub Repository'),
                      subtitle: Text(
                        'github.com/RapidFuge/kikite',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: Icon(
                        LucideIcons.externalLink,
                        size: 15,
                        color: c.dim,
                      ),
                      onTap: () => unawaited(
                        _openExternalLink(
                          context,
                          'https://github.com/RapidFuge/kikite',
                        ),
                      ),
                    ),
                    ListTile(
                      leading: Icon(LucideIcons.tag, size: 18, color: c.dim),
                      title: const Text('Releases'),
                      subtitle: Text(
                        'Download builds & view release notes',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: Icon(
                        LucideIcons.externalLink,
                        size: 15,
                        color: c.dim,
                      ),
                      onTap: () => unawaited(
                        _openExternalLink(
                          context,
                          'https://github.com/RapidFuge/kikite/releases',
                        ),
                      ),
                    ),
                    ListTile(
                      leading: Icon(LucideIcons.bug, size: 18, color: c.dim),
                      title: const Text('Report an Issue'),
                      subtitle: Text(
                        'Submit bug reports or feature requests on GitHub',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: Icon(
                        LucideIcons.externalLink,
                        size: 15,
                        color: c.dim,
                      ),
                      onTap: () => unawaited(
                        _openExternalLink(
                          context,
                          'https://github.com/RapidFuge/kikite/issues',
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
          child: Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: c.dim,
              letterSpacing: 1.0,
            ),
          ),
        ),
        Material(
          color: c.elevated.withValues(alpha: c.isLight ? 0.85 : 0.65),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            side: BorderSide(color: c.line.withValues(alpha: 0.55)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}

const List<int> _kOfflineStorageLimitOptionsBytes = <int>[
  0,
  1 * 1024 * 1024 * 1024,
  2 * 1024 * 1024 * 1024,
  5 * 1024 * 1024 * 1024,
  10 * 1024 * 1024 * 1024,
  25 * 1024 * 1024 * 1024,
];

String _formatOfflineStorageLimit(int bytes) {
  if (bytes <= 0) return 'Unlimited';
  const gb = 1024 * 1024 * 1024;
  if (bytes % gb == 0) return '${bytes ~/ gb} GB';
  return formatDownloadBytes(bytes);
}

class _AudioOutputDeviceTile extends ConsumerWidget {
  const _AudioOutputDeviceTile({
    required this.selectedDeviceId,
    required this.onSelected,
  });

  final String selectedDeviceId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final playback = ref.watch(playbackControllerProvider);

    return StreamBuilder<List<AudioOutputDevice>>(
      stream: playback.audioDevicesStream,
      initialData: playback.audioDevices,
      builder: (context, snapshot) {
        final rawDevices = snapshot.data ?? playback.audioDevices;
        final devices = <AudioOutputDevice>[];
        final seenIds = <String>{};
        void addUnique(AudioOutputDevice d) {
          if (seenIds.add(d.id)) devices.add(d);
        }

        addUnique(AudioOutputDevice.auto);
        for (final d in rawDevices) {
          addUnique(d);
        }
        final effectiveSelected =
            selectedDeviceId.trim().isEmpty ? AudioOutputDevice.auto.id : selectedDeviceId;
        if (!seenIds.contains(effectiveSelected)) {
          addUnique(
            AudioOutputDevice(
              id: effectiveSelected,
              description: effectiveSelected,
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: AppTokens.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Audio output device',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                key: ValueKey('audio-device-$effectiveSelected-${devices.length}'),
                initialValue: effectiveSelected,
                isExpanded: true,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                items: [
                  for (final d in devices)
                    DropdownMenuItem<String>(
                      value: d.id,
                      child: Text(
                        d.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) onSelected(value);
                },
              ),
              const SizedBox(height: 6),
              Text(
                'Select which audio output device receives playback.',
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DesktopEqualizerPanel extends StatelessWidget {
  const _DesktopEqualizerPanel({
    required this.config,
    required this.onChanged,
  });

  final EqualizerConfig config;
  final ValueChanged<EqualizerConfig> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final presetOptions = <String>[
      ...EqualizerPresets.names,
      EqualizerPresets.custom,
    ];
    final currentPreset = presetOptions.contains(config.presetName)
        ? config.presetName
        : EqualizerPresets.custom;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          secondary: const Icon(LucideIcons.slidersVertical, size: 18),
          value: config.enabled,
          title: const Text('10-band equalizer'),
          subtitle: Text(
            config.enabled
                ? 'Active · $currentPreset'
                : 'Off · Adjust frequency bands for desktop playback',
            style: TextStyle(color: c.dim, fontSize: 12),
          ),
          onChanged: (enabled) => onChanged(config.copyWith(enabled: enabled)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            0,
            AppTokens.spaceMd,
            AppTokens.spaceMd,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('eq-preset-$currentPreset'),
                      initialValue: currentPreset,
                      decoration: const InputDecoration(
                        labelText: 'Preset',
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      items: [
                        for (final name in presetOptions)
                          DropdownMenuItem<String>(
                            value: name,
                            child: Text(name),
                          ),
                      ],
                      onChanged: (preset) {
                        if (preset == null) return;
                        if (preset == EqualizerPresets.custom) {
                          onChanged(
                            config.copyWith(presetName: EqualizerPresets.custom),
                          );
                        } else {
                          onChanged(
                            EqualizerConfig.fromPreset(
                              preset,
                              enabled: config.enabled,
                            ),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm),
                  OutlinedButton.icon(
                    onPressed: () =>
                        onChanged(EqualizerConfig.flat(enabled: config.enabled)),
                    icon: const Icon(LucideIcons.rotateCcw, size: 14),
                    label: const Text('Reset'),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceMd),
              Opacity(
                opacity: config.enabled ? 1.0 : 0.45,
                child: SizedBox(
                  height: 152,
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: math.max(constraints.maxWidth, 440),
                        height: 152,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < kEqualizerBandCount; i++)
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      _formatGainDb(config.bandGainsDb[i]),
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        color: config.bandGainsDb[i].abs() >= 0.05
                                            ? c.accent
                                            : c.dim,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: RotatedBox(
                                        quarterTurns: 3,
                                        child: SliderTheme(
                                          data: SliderTheme.of(context).copyWith(
                                            trackHeight: 3,
                                            thumbShape: const RoundSliderThumbShape(
                                              enabledThumbRadius: 6,
                                            ),
                                            overlayShape:
                                                const RoundSliderOverlayShape(
                                              overlayRadius: 12,
                                            ),
                                          ),
                                          child: Slider(
                                            value: config.bandGainsDb[i].clamp(
                                              kEqualizerMinGainDb,
                                              kEqualizerMaxGainDb,
                                            ),
                                            min: kEqualizerMinGainDb,
                                            max: kEqualizerMaxGainDb,
                                            divisions: 48,
                                            onChanged: config.enabled
                                                ? (v) => onChanged(
                                                      config.withBandGain(i, v),
                                                    )
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      kEqualizerBandLabels[i],
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        color: c.dim,
                                        fontSize: 10.5,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _formatGainDb(double db) {
    if (db.abs() < 0.05) return '0';
    final rounded = (db * 2).round() / 2;
    final text = rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toStringAsFixed(1);
    return rounded > 0 ? '+$text' : text;
  }
}

class _OfflineDownloadsSettingsSection extends ConsumerWidget {
  const _OfflineDownloadsSettingsSection({required this.settings});

  final SettingsState settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final dl = ref.watch(downloadsProvider);
    final options = <int>[..._kOfflineStorageLimitOptionsBytes];
    if (!options.contains(settings.offlineMaxStorageBytes)) {
      options.add(settings.offlineMaxStorageBytes);
      options.sort();
    }

    return _SettingsSection(
      title: 'Offline & Downloads',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            AppTokens.spaceSm,
            AppTokens.spaceMd,
            AppTokens.spaceXs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Offline storage limit',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  Text(
                    '${formatDownloadBytes(dl.totalCompletedBytes)} used',
                    style: TextStyle(
                      color: c.dim,
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                key: ValueKey('offline-limit-${settings.offlineMaxStorageBytes}'),
                initialValue: settings.offlineMaxStorageBytes,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                items: [
                  for (final bytes in options)
                    DropdownMenuItem<int>(
                      value: bytes,
                      child: Text(_formatOfflineStorageLimit(bytes)),
                    ),
                ],
                onChanged: (bytes) {
                  if (bytes != null) {
                    unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setOfflineMaxStorageBytes(bytes),
                    );
                  }
                },
              ),
              const SizedBox(height: 6),
              Text(
                'Least-recently-played offline tracks are evicted automatically when the cap is exceeded.',
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
            ],
          ),
        ),
        SwitchListTile(
          secondary: const Icon(LucideIcons.wifi, size: 18),
          value: settings.wifiOnlyDownloads,
          title: const Text('Wi-Fi only downloads'),
          subtitle: Text(
            dl.waitingForWifi
                ? 'Waiting for Wi-Fi connection before resuming downloads'
                : 'Defer offline downloads when on metered mobile data',
            style: TextStyle(
              color: dl.waitingForWifi ? c.warn : c.dim,
              fontSize: 12,
            ),
          ),
          onChanged: (v) => unawaited(
            ref.read(settingsProvider.notifier).setWifiOnlyDownloads(v),
          ),
        ),
        SwitchListTile(
          secondary: const Icon(LucideIcons.heart, size: 18),
          value: settings.autoDownloadStarred,
          title: const Text('Auto-download starred tracks'),
          subtitle: Text(
            'Automatically save favorited tracks for offline playback',
            style: TextStyle(color: c.dim, fontSize: 12),
          ),
          onChanged: (v) {
            unawaited(
              ref.read(settingsProvider.notifier).setAutoDownloadStarred(v),
            );
            if (v) {
              final client = ref.read(subsonicClientProvider);
              if (client != null) {
                unawaited(() async {
                  try {
                    final starred = await client.getStarred2();
                    if (starred.songs.isNotEmpty) {
                      await ref
                          .read(downloadManagerProvider)
                          .syncStarredDownloads(starred.songs);
                    }
                  } catch (_) {}
                }());
              }
            }
          },
        ),
        ListTile(
          leading: const Icon(LucideIcons.hardDriveDownload, size: 18),
          title: const Text('Offline storage & downloads'),
          subtitle: Text(
            '${formatDownloadBytes(dl.totalCompletedBytes)} used · ${dl.completedTracks.length} tracks',
            style: TextStyle(color: c.dim, fontSize: 12),
          ),
          trailing: const Icon(LucideIcons.chevronRight, size: 16),
          onTap: () => context.push('/downloads'),
        ),
        if (DownloadFolderService.isSupported)
          _DownloadsFolderTile(settings: settings),
      ],
    );
  }
}

class _DownloadsFolderTile extends ConsumerStatefulWidget {
  const _DownloadsFolderTile({required this.settings});

  final SettingsState settings;

  @override
  ConsumerState<_DownloadsFolderTile> createState() =>
      _DownloadsFolderTileState();
}

class _DownloadsFolderTileState extends ConsumerState<_DownloadsFolderTile> {
  bool _picking = false;

  Future<void> _pickFolder() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await DownloadFolderService.pickFolder();
      if (!mounted || picked == null) return;
      await ref
          .read(settingsProvider.notifier)
          .setDownloadsCustomRoot(uri: picked.uri, label: picked.label);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not choose folder: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  Future<void> _resetToDefault() async {
    await ref.read(settingsProvider.notifier).clearDownloadsCustomRoot();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final customUri = widget.settings.downloadsCustomRootUri;
    final hasCustom = customUri != null && customUri.isNotEmpty;
    final displayLabel = hasCustom
        ? (widget.settings.downloadsCustomRootLabel?.isNotEmpty == true
              ? widget.settings.downloadsCustomRootLabel!
              : customUri)
        : 'Default app folder';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.spaceMd,
        AppTokens.spaceSm,
        AppTokens.spaceMd,
        AppTokens.spaceMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.folder, size: 18, color: c.dim),
              const SizedBox(width: AppTokens.spaceSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Downloads folder',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayLabel,
                      key: const Key('settings-downloads-folder-label'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: AppTokens.spaceSm,
            runSpacing: AppTokens.spaceXs,
            children: [
              OutlinedButton.icon(
                key: const Key('settings-choose-downloads-folder-btn'),
                onPressed: _picking ? null : _pickFolder,
                icon: const Icon(LucideIcons.folderOpen, size: 15),
                label: Text(_picking ? 'Opening…' : 'Choose folder…'),
              ),
              if (hasCustom)
                TextButton(
                  key: const Key('settings-reset-downloads-folder-btn'),
                  onPressed: _picking ? null : _resetToDefault,
                  child: const Text('Reset to default'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            hasCustom
                ? 'New downloads are saved here; existing downloads keep their current location.'
                : 'Choose a custom folder to store newly downloaded offline tracks.',
            style: TextStyle(color: c.faint, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _AppUpdatesTile extends ConsumerWidget {
  const _AppUpdatesTile();

  Future<void> _openUrl(String url) async {
    final opened = await DesktopUpdateService.openReleasePage(url);
    if (!opened) {
      await DesktopUpdateService.openExternalUrl(url);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(updateBannerProvider);
    final res = state.result;
    final release = res?.latestRelease;

    final String statusText;
    final Color statusColor;
    if (state.checking) {
      statusText = 'Checking for updates…';
      statusColor = c.dim;
    } else if (res == null) {
      statusText = 'Current v${UpdateChecker.defaultAppVersion}';
      statusColor = c.dim;
    } else if (res.error != null) {
      statusText = res.error!;
      statusColor = c.err;
    } else if (res.updateAvailable && release != null) {
      statusText = 'Update available: v${release.version}';
      statusColor = c.accent;
    } else {
      statusText = 'Up to date (v${res.currentVersion})';
      statusColor = c.ok;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final actions = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (res?.updateAvailable == true &&
                release != null &&
                release.htmlUrl.isNotEmpty)
              FilledButton.tonal(
                onPressed: () => unawaited(_openUrl(release.htmlUrl)),
                child: const Text('Download'),
              ),
            OutlinedButton(
              onPressed: state.checking
                  ? null
                  : () => unawaited(
                        ref.read(updateBannerProvider.notifier).checkNow(),
                      ),
              child: const Text('Check for Updates'),
            ),
          ],
        );

        final inlineActions = constraints.maxWidth >= 520;
        if (inlineActions) {
          return ListTile(
            leading: const Icon(LucideIcons.download, size: 18),
            title: const Text('App updates'),
            subtitle: Text(
              statusText,
              style: TextStyle(color: statusColor, fontSize: 12),
            ),
            trailing: actions,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: const Icon(LucideIcons.download, size: 18),
              title: const Text('App updates'),
              subtitle: Text(
                statusText,
                style: TextStyle(color: statusColor, fontSize: 12),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: actions,
            ),
          ],
        );
      },
    );
  }
}

Future<void> _editSessionDeviceName(
  BuildContext context,
  WidgetRef ref,
  String currentName,
) async {
  final ctrl = TextEditingController(text: currentName);
  final saved = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Device name'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        maxLength: 48,
        decoration: InputDecoration(
          hintText: defaultSessionDeviceName(),
          helperText: 'Shown to other devices in listening sessions',
        ),
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(ctrl.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (saved != null) {
    await ref.read(settingsProvider.notifier).setSessionDeviceName(saved);
  }
}
