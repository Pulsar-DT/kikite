import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/equalizer.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/playback_quality.dart';
import '../../core/audio/player_service.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/desktop/discord_rpc_service.dart';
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
import '../workspace/workspace_layout.dart';
import 'desktop_settings_section.dart';
import 'qr_code_widget.dart';
import 'settings_widgets.dart';

enum _SettingsCategory {
  servers(
    label: 'Servers',
    description: 'Manage connected servers, library scans, uploads, shares, and admin tools.',
    icon: LucideIcons.server,
    keywords:
        'servers account username password email url api token onzoku switch sign out logout shares links open kikite app native desktop admin scan upload discord presence gateway',
  ),
  appearance(
    label: 'Appearance',
    description: 'Theme, accent palette, ambience, player layouts, and window chrome.',
    icon: LucideIcons.palette,
    keywords:
        'appearance theme dark light amoled accent teal color background blur gradient solid dynamic app icon launcher desktop top bar search command frameless titlebar window frame player layout presets modular editor custom workspace streamline pocket deck studio lyrics focus audio engineer minimal immersive docked specs export import base64 clipboard saved',
  ),
  playback(
    label: 'Playback',
    description: 'Streaming quality, ReplayGain, crossfade, equalizer, output device, and sleep timer.',
    icon: LucideIcons.volume2,
    keywords:
        'playback audio quality max mp3 opus aac replaygain preamp pre-amp loudness gapless streaming bitrate crossfade fade equalizer eq bands preset output device keep screen on wake lock wakelock sleep timer mobile data adaptive device name',
  ),
  offline(
    label: 'Offline & Downloads',
    description: 'Download location, storage cap, Wi-Fi rules, and offline track management.',
    icon: LucideIcons.hardDriveDownload,
    keywords:
        'offline downloads storage limit cap wifi wi-fi starred favorites auto download cache folder directory location path custom',
  ),
  desktop(
    label: 'Desktop',
    description: 'Wake lock, Discord Rich Presence, keyboard shortcuts, and desktop updates.',
    icon: LucideIcons.monitor,
    keywords:
        'desktop mpris wake lock sleep inhibit discord rich presence musicbrainz caa cover priority updates github shortcuts tray',
  ),
  extensions(
    label: 'Extensions',
    headerTitle: 'OpenSubsonic extensions',
    description: 'OpenSubsonic protocol capabilities and per-feature client toggles.',
    icon: LucideIcons.puzzle,
    keywords:
        'opensubsonic extensions capabilities formPost post songLyrics v2 word sync enhanced sonicSimilarity indexBasedQueue playbackReport transcodeOffset',
  ),
  about(
    label: 'About',
    description: 'App version, update checks, diagnostic logs, lyrics conformance, and project links.',
    icon: LucideIcons.info,
    keywords:
        'about version kikite milestone logs diagnostics export debug crash lyrics conformance updates check release github repository source issues bug report links',
  );

  const _SettingsCategory({
    required this.label,
    String? headerTitle,
    required this.description,
    required this.icon,
    required this.keywords,
  }) : headerTitle = headerTitle ?? label;

  final String label;
  final String headerTitle;
  final String description;
  final IconData icon;
  final String keywords;
}

/// Adaptive Settings screen with two distinct paradigms:
/// - Desktop / Wide (`width >= 840`): two-pane preferences with flat left
///   category rail + wide fluid editorial content pane.
/// - Mobile / Compact (`width < 840`): edge-to-edge flat hairline-divided list.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _rightPaneScrollCtrl = ScrollController();
  _SettingsCategory _selectedCategory = _SettingsCategory.servers;
  String _filter = '';
  bool _checkingLyricsConformance = false;
  bool? _lyricsConformanceOk;
  String? _lyricsConformanceSummary;
  bool _openingInApp = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _rightPaneScrollCtrl.dispose();
    super.dispose();
  }

  List<_SettingsCategory> _availableCategories() => [
    _SettingsCategory.servers,
    _SettingsCategory.appearance,
    _SettingsCategory.playback,
    if (DownloadStorage.isSupported) _SettingsCategory.offline,
    if (isDesktopOS) _SettingsCategory.desktop,
    _SettingsCategory.extensions,
    _SettingsCategory.about,
  ];

  bool _matchesCategory(_SettingsCategory cat) {
    final q = _filter.trim().toLowerCase();
    if (q.isEmpty) return true;
    return cat.label.toLowerCase().contains(q) ||
        cat.keywords.toLowerCase().contains(q);
  }

  void _selectCategory(_SettingsCategory cat) {
    setState(() {
      _selectedCategory = cat;
      if (_filter.isNotEmpty) {
        _searchCtrl.clear();
        _filter = '';
      }
    });
    if (_rightPaneScrollCtrl.hasClients) {
      _rightPaneScrollCtrl.jumpTo(0);
    }
  }

  void _exitSettings() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      router?.go('/');
    }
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
        isExpanded: true,
        decoration: const InputDecoration(
          isDense: true,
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
        isExpanded: true,
        decoration: const InputDecoration(
          isDense: true,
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
      isExpanded: true,
      decoration: const InputDecoration(
        isDense: true,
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

  Widget _buildSearchField(BuildContext context, {bool compact = false}) {
    final c = context.colors;
    return TextField(
      controller: _searchCtrl,
      onChanged: (v) => setState(() => _filter = v),
      style: TextStyle(fontSize: compact ? 13 : 14, color: c.text),
      decoration: InputDecoration(
        hintText: 'Search settings…',
        isDense: compact,
        filled: true,
        fillColor: compact ? c.bg : c.elevated.withValues(alpha: 0.6),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 9 : 11,
        ),
        prefixIcon: Icon(
          LucideIcons.search,
          size: compact ? 15 : 17,
          color: c.dim,
        ),
        prefixIconConstraints: compact
            ? const BoxConstraints(minWidth: 34, minHeight: 34)
            : null,
        suffixIcon: _filter.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() => _filter = '');
                },
                icon: Icon(LucideIcons.x, size: 15, color: c.dim),
              )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          borderSide: BorderSide(color: c.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          borderSide: BorderSide(color: c.line.withValues(alpha: 0.75)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          borderSide: BorderSide(color: c.accent),
        ),
      ),
    );
  }

  Widget _buildCategoryContent(
    BuildContext context,
    _SettingsCategory cat,
    SettingsState settings,
    ServersState srvState,
    List<OnzokuTranscodeProfileItem> onzokuProfiles,
  ) {
    return switch (cat) {
      _SettingsCategory.servers => _buildServersBody(context, srvState),
      _SettingsCategory.appearance => _buildAppearanceBody(context, settings),
      _SettingsCategory.playback => _buildPlaybackBody(
        context,
        settings,
        onzokuProfiles,
      ),
      _SettingsCategory.offline => _OfflineDownloadsSettingsBody(
        settings: settings,
      ),
      _SettingsCategory.desktop => const DesktopSettingsSection(),
      _SettingsCategory.extensions => _buildExtensionsBody(
        context,
        settings,
        srvState.activeServer,
      ),
      _SettingsCategory.about => _buildAboutBody(context, settings),
    };
  }

  Widget _buildServersBody(BuildContext context, ServersState srvState) {
    final c = context.colors;
    final srv = srvState.activeServer;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          children: [
        SettingsActionRow(
          leading: ServerBrandIcon(
            isOnzoku: srv?.isOnzoku == true,
            size: 18,
          ),
          title: srv?.name ?? 'No server connected',
          subtitle: srv == null
              ? 'Add Onzoku or an OpenSubsonic server'
              : '${srv.baseUrl} · ${srv.serverType} ${srv.serverVersion}',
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
          SettingsActionRow(
            icon: LucideIcons.userCog,
            title: 'Account',
            subtitle: srv.username.isNotEmpty
                ? '${srv.username} · Manage account & password'
                : 'Manage account & password',
            onTap: () => unawaited(
              showDialog<void>(
                context: context,
                builder: (_) => _AccountManagementDialog(server: srv),
              ),
            ),
          ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.scanSearch,
            title: 'Library scan status',
            subtitle: srvState.scanStatus == null
                ? 'Scan status unavailable'
                : (srvState.scanStatus!.scanning
                      ? 'Scanning… ${srvState.scanStatus!.count} tracks indexed'
                      : '${srvState.scanStatus!.count} tracks · ${srvState.scanStatus!.folderCount} folders${srvState.scanStatus!.lastScan.isNotEmpty ? ' · last ${srvState.scanStatus!.lastScan.split('T').first}' : ''}'),
            showChevron: false,
            trailing: srv.isAdmin
                ? OutlinedButton(
                    onPressed: srvState.scanStatus?.scanning == true
                        ? null
                        : () async {
                            final client = ref.read(subsonicClientProvider);
                            if (client == null) return;
                            final serversNotifier = ref.read(
                              serversProvider.notifier,
                            );
                            try {
                              await client.startScan();
                              await serversNotifier.refreshActiveStatus();
                            } on SubsonicException catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Scan failed: ${e.message}'),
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
            (ref.watch(uploadSupportedProvider).asData?.value ?? false))
          SettingsActionRow(
            icon: LucideIcons.upload,
            title: 'Upload music',
            subtitle: 'Send audio files or archives via upload.view',
            onTap: () => showUploadDialog(context, ref),
          ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.share2,
            title: 'Manage shares',
            subtitle: 'View, copy, or revoke your shared media links',
            onTap: () => showSharesManagerDialog(context, ref),
          ),
        if (kIsWeb && srv != null)
          SettingsActionRow(
            icon: LucideIcons.externalLink,
            iconColor: c.accent,
            title: 'Open in Kikite App',
            subtitle:
                'Sign in to ${srv.name} in the installed desktop or mobile app',
            trailing: _openingInApp
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: _openingInApp ? null : () => unawaited(_openInKikiteApp(srv)),
          ),
        if (srv != null && srv.canOpenAdmin)
          SettingsActionRow(
            icon: LucideIcons.shield,
            iconColor: c.accent,
            title: 'Server admin',
            subtitle:
                'Overview, scan, users, keys, integrations, lyrics, transcode & logs',
            onTap: () => context.push('/admin'),
          ),
        if (srv != null)
          SettingsActionRow(
            icon: LucideIcons.logOut,
            iconColor: c.err,
            title: 'Sign out',
            titleColor: c.err,
            subtitle: srv.username.isNotEmpty
                ? 'Signed in as ${srv.username}'
                : 'Clear active session for ${srv.name}',
            showChevron: false,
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
                      onPressed: () => Navigator.of(dialogCtx).pop(false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.err,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(dialogCtx).pop(true),
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              );
              if (confirmed != true || !context.mounted) return;
              final serversNotifier = ref.read(serversProvider.notifier);
              await ref
                  .read(playbackControllerProvider)
                  .onServerSwitched();
              await serversNotifier.removeServer(srv.id);
              if (!context.mounted) return;
              final router = GoRouter.maybeOf(context);
              if (router != null && router.canPop()) {
                router.pop();
              }
            },
          ),
          ],
        ),
        if (srv != null && srv.isOnzoku) const _ServerDiscordPresenceSection(),
      ],
    );
  }

  Widget _buildAppearanceBody(BuildContext context, SettingsState settings) {
    final c = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          children: [
            SettingsControlRow(
              title: 'Theme',
              subtitle: 'Choose the base surface palette across Kikite',
              alwaysStacked: true,
              control: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in AppThemeMode.values)
                    Builder(
                      builder: (context) {
                        final preview = AppColors.from(m, settings.accent);
                        final selected = settings.themeMode == m;
                        return InkWell(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          onTap: () => ref
                              .read(settingsProvider.notifier)
                              .setTheme(m),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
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
                                color: selected ? c.accent : preview.line,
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
                                    borderRadius: const BorderRadius.horizontal(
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
                                    borderRadius: const BorderRadius.horizontal(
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
            ),
            SettingsControlRow(
              title: 'Accent color',
              subtitle: 'Highlight color for active controls, indicators, and focus states',
              alwaysStacked: true,
              control: Wrap(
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
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: acc.color,
                              borderRadius: BorderRadius.circular(10),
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
            ),
            SettingsControlRow(
              title: 'Background ambience',
              subtitle: 'Artwork-derived backdrop style behind detail and player views',
              desktopControlWidth: 320,
              control: SegmentedButton<AmbienceStyle>(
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
            ),
            if (kIsWeb ||
                defaultTargetPlatform == TargetPlatform.linux ||
                defaultTargetPlatform == TargetPlatform.macOS ||
                defaultTargetPlatform == TargetPlatform.windows)
              SettingsToggleRow(
                icon: LucideIcons.search,
                title: 'Desktop top bar search',
                subtitle:
                    'Show the floating search bar at the top of the desktop shell',
                value: settings.showDesktopTopSearchBar,
                onChanged: (v) => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setShowDesktopTopSearchBar(v),
                ),
              ),
            if (isDesktopOS)
              SettingsToggleRow(
                icon: LucideIcons.appWindow,
                title: 'Custom window titlebar (frameless)',
                subtitle:
                    'Hide the OS window frame and use the top bar to drag, minimize, maximize, and close the window.',
                value: settings.desktopCustomTitleBar,
                onChanged: (v) => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setDesktopCustomTitleBar(v),
                ),
              ),
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
              SettingsToggleRow(
                icon: LucideIcons.sparkles,
                title: 'Dynamic app icon',
                subtitle:
                    'Match launcher icon to accent color (brief launcher refresh on change)',
                value: settings.dynamicAppIcon,
                onChanged: (v) =>
                    ref.read(settingsProvider.notifier).setDynamicAppIcon(v),
              ),
            Builder(
              builder: (context) {
                final savedPresets = ref.watch(
                  workspaceLayoutProvider.select((s) => s.savedPresets),
                );
                final activeName = playerLayoutLabel(
                  settings.expandedPlayerLayout,
                  savedPresets: savedPresets,
                );
                return SettingsActionRow(
                  icon: LucideIcons.layoutGrid,
                  iconColor: context.colors.accent,
                  title: 'Player layouts & presets',
                  subtitle:
                      'Active: $activeName — presets, sub-layouts, base64 sharing & visual editor',
                  onTap: () => context.push('/player-layouts'),
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPlaybackBody(
    BuildContext context,
    SettingsState settings,
    List<OnzokuTranscodeProfileItem> onzokuProfiles,
  ) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final rawDb = settings.replayGainPreAmpDb.clamp(-6.0, 6.0);
    final db = rawDb.abs() < 0.05 ? 0.0 : rawDb;
    final dbLabel = db > 0
        ? '+${db.toStringAsFixed(1)} dB'
        : '${db.toStringAsFixed(1)} dB';

    return SettingsEditorialList(
      children: [
        SettingsControlRow(
          title: isMobilePlatform && settings.adaptiveQuality
              ? 'Streaming quality (Wi-Fi)'
              : 'Streaming quality',
          subtitle:
              '${settings.serverTranscodeProfile?.subtitle ?? settings.audioQuality.subtitle}. Changes apply to the next track.',
          desktopControlWidth: 280,
          control: _buildQualityDropdown(
            keyPrefix: 'streaming_quality',
            preset: settings.audioQuality,
            serverProfile: settings.serverTranscodeProfile,
            onzokuProfiles: onzokuProfiles,
            onPresetSelected: (preset) =>
                ref.read(settingsProvider.notifier).setAudioQuality(preset),
            onProfileSelected: (profile) => ref
                .read(settingsProvider.notifier)
                .setServerTranscodeProfile(profile),
          ),
        ),
        SettingsControlRow(
          title: 'ReplayGain',
          subtitle: 'Normalize playback loudness using track or album gain tags',
          desktopControlWidth: 320,
          control: SegmentedButton<ReplayGainMode>(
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
        ),
        if (settings.replayGainMode != ReplayGainMode.off)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ReplayGain pre-amp',
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      dbLabel,
                      style: TextStyle(
                        color: c.accent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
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
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
              ],
            ),
          ),
        SettingsToggleRow(
          icon: LucideIcons.infinity,
          title: 'Gapless playback',
          subtitle: 'Seamless transitions between consecutive tracks',
          value: settings.gaplessEnabled,
          onChanged: (v) =>
              ref.read(settingsProvider.notifier).setGaplessEnabled(v),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Crossfade',
                    style: TextStyle(
                      color: c.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    settings.crossfadeSeconds == 0
                        ? 'Off'
                        : '${settings.crossfadeSeconds}s',
                    style: TextStyle(
                      color: settings.crossfadeSeconds > 0 ? c.accent : c.dim,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Slider(
                value: settings.crossfadeSeconds.clamp(0, 12).toDouble(),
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
          _AudioOutputDeviceTile(
            selectedDeviceId: settings.audioDeviceId,
            onSelected: (id) => unawaited(
              ref.read(settingsProvider.notifier).setAudioDeviceId(id),
            ),
          ),
          _DesktopEqualizerPanel(
            config: settings.equalizerConfig,
            onChanged: (cfg) => unawaited(
              ref.read(settingsProvider.notifier).setEqualizerConfig(cfg),
            ),
          ),
        ],
        SettingsToggleRow(
          icon: LucideIcons.listPlus,
          title: 'Auto-extend queue',
          subtitle: 'Append similar tracks when fewer than 2 songs remain',
          value: settings.autoExtendEnabled,
          onChanged: (v) =>
              ref.read(settingsProvider.notifier).setAutoExtendEnabled(v),
        ),
        SettingsActionRow(
          icon: LucideIcons.monitorSpeaker,
          title: 'Device name',
          subtitle: settings.sessionDeviceName.isNotEmpty
              ? settings.sessionDeviceName
              : defaultSessionDeviceName(),
          trailing: Icon(LucideIcons.pencil, size: 15, color: c.faint),
          onTap: () => _editSessionDeviceName(
            context,
            ref,
            settings.sessionDeviceName.isNotEmpty
                ? settings.sessionDeviceName
                : defaultSessionDeviceName(),
          ),
        ),
        if (isMobilePlatform) ...[
          SettingsToggleRow(
            icon: LucideIcons.signal,
            title: 'Network-adaptive quality',
            subtitle:
                'Use independent mobile data quality (${settings.mobileServerTranscodeProfile?.label ?? settings.mobileAudioQuality.label}) on next track',
            value: settings.adaptiveQuality,
            onChanged: (v) =>
                ref.read(settingsProvider.notifier).setAdaptiveQuality(v),
          ),
          if (settings.adaptiveQuality)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mobile data quality',
                    style: TextStyle(
                      color: c.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildQualityDropdown(
                    keyPrefix: 'mobile_quality',
                    preset: settings.mobileAudioQuality,
                    serverProfile: settings.mobileServerTranscodeProfile,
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
                    settings.networkCondition == NetworkCondition.offline
                        ? 'Detected network: Offline (no internet connection)'
                        : settings.networkCondition == NetworkCondition.cellular
                        ? 'Detected network: Mobile data (active override: ${settings.mobileServerTranscodeProfile?.label ?? settings.mobileAudioQuality.label})'
                        : 'Detected network: Wi-Fi / Ethernet (using ${settings.serverTranscodeProfile?.label ?? settings.audioQuality.label})',
                    style: TextStyle(
                      color:
                          settings.networkCondition == NetworkCondition.offline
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
          SettingsToggleRow(
            key: const Key('settings-keep-screen-on-switch'),
            icon: LucideIcons.sun,
            title: 'Keep screen on while playing',
            subtitle:
                'Prevent the screen from sleeping during active audio playback',
            value: settings.keepScreenOnWhilePlaying,
            onChanged: (v) => unawaited(
              ref
                  .read(settingsProvider.notifier)
                  .setKeepScreenOnWhilePlaying(v),
            ),
          ),
        ],
        SettingsActionRow(
          icon: LucideIcons.timer,
          title: 'Sleep timer',
          subtitle: switch (ref.watch(
            playbackProvider.select((s) => s.sleepTimerMode),
          )) {
            SleepTimerMode.off => 'Off',
            SleepTimerMode.endOfTrack => 'Pause at end of track',
            SleepTimerMode.timed =>
              '${(ref.watch(playbackProvider.select((s) => s.sleepRemaining?.inMinutes)) ?? 0) + 1}m remaining',
          },
          onTap: () => showSleepTimerDialog(context, ref),
        ),
      ],
    );
  }

  Widget _buildExtensionsBody(
    BuildContext context,
    SettingsState settings,
    ServerConfig? srv,
  ) {
    return SettingsEditorialList(
      children: [
        _buildExtensionRow(
          context,
          icon: LucideIcons.send,
          title: 'Use POST requests (formPost)',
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
          title: 'Structured lyrics (songLyrics)',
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
          title: 'Word-sync lyrics (songLyrics v2)',
          subtitle: _extensionSubtitle(
            srv,
            'songLyrics',
            'Use enhanced word-level timing & agent roles',
            minVersion: 2,
          ),
          value: settings.extSongLyrics && settings.extSongLyricsV2,
          supported:
              srv == null || srv.supportsExtension('songLyrics', minVersion: 2),
          onChanged: settings.extSongLyrics
              ? (v) =>
                    ref.read(settingsProvider.notifier).setExtSongLyricsV2(v)
              : null,
        ),
        _buildExtensionRow(
          context,
          icon: LucideIcons.audioLines,
          title: 'Sonic similarity (sonicSimilarity)',
          subtitle: _extensionSubtitle(
            srv,
            'sonicSimilarity',
            'Use audio-based similarity for mixes when supported',
          ),
          value: settings.extSonicSimilarity,
          supported: srv == null || srv.supportsExtension('sonicSimilarity'),
          onChanged: (v) =>
              ref.read(settingsProvider.notifier).setExtSonicSimilarity(v),
        ),
        _buildExtensionRow(
          context,
          icon: LucideIcons.listOrdered,
          title: 'Index-based queue (indexBasedQueue)',
          subtitle: _extensionSubtitle(
            srv,
            'indexBasedQueue',
            'Sync duplicate-safe active index with play queue',
          ),
          value: settings.extIndexBasedQueue,
          supported: srv == null || srv.supportsExtension('indexBasedQueue'),
          onChanged: (v) =>
              ref.read(settingsProvider.notifier).setExtIndexBasedQueue(v),
        ),
        _buildExtensionRow(
          context,
          icon: LucideIcons.activity,
          title: 'Playback reporting (playbackReport)',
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
          title: 'Transcode time offset (transcodeOffset)',
          subtitle: _extensionSubtitle(
            srv,
            'transcodeOffset',
            'Allow mid-song handoff & server-side transcode seeks',
          ),
          value: settings.extTranscodeOffset,
          supported: srv == null || srv.supportsExtension('transcodeOffset'),
          onChanged: (v) =>
              ref.read(settingsProvider.notifier).setExtTranscodeOffset(v),
        ),
      ],
    );
  }

  Widget _buildAboutBody(BuildContext context, SettingsState settings) {
    final c = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          children: [
            SettingsActionRow(
              icon: LucideIcons.info,
              title: 'Kikite',
              subtitle:
                  'v${UpdateChecker.defaultAppVersion} · ${platformClientName()}',
              showChevron: false,
            ),
            if (!kIsWeb) ...[
              SettingsToggleRow(
                icon: LucideIcons.refreshCw,
                title: 'Check for updates automatically',
                subtitle: 'Periodically check GitHub Releases in the background',
                value: settings.checkUpdatesEnabled,
                onChanged: (v) => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setCheckUpdatesEnabled(v),
                ),
              ),
              const _AppUpdatesTile(),
            ],
            SettingsActionRow(
              icon: LucideIcons.terminal,
              title: 'App logs',
              subtitle: 'View, filter, and export client logs',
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
              title: 'Check lyrics conformance',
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
        SettingsEditorialList(
          subheading: 'Links',
          children: [
            SettingsActionRow(
              icon: LucideIcons.code,
              title: 'GitHub Repository',
              subtitle: 'github.com/RapidFuge/kikite',
              trailing: Icon(LucideIcons.externalLink, size: 15, color: c.dim),
              onTap: () => unawaited(
                _openExternalLink(
                  context,
                  'https://github.com/RapidFuge/kikite',
                ),
              ),
            ),
            SettingsActionRow(
              icon: LucideIcons.tag,
              title: 'Releases',
              subtitle: 'Download builds & view release notes',
              trailing: Icon(LucideIcons.externalLink, size: 15, color: c.dim),
              onTap: () => unawaited(
                _openExternalLink(
                  context,
                  'https://github.com/RapidFuge/kikite/releases',
                ),
              ),
            ),
            SettingsActionRow(
              icon: LucideIcons.bug,
              title: 'Report an Issue',
              subtitle: 'Submit bug reports or feature requests on GitHub',
              trailing: Icon(LucideIcons.externalLink, size: 15, color: c.dim),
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
    );
  }

  Widget _buildDesktopLayout(
    BuildContext context,
    double width,
    SettingsState settings,
    ServersState srvState,
    List<OnzokuTranscodeProfileItem> onzokuProfiles,
  ) {
    final c = context.colors;
    final categories = _availableCategories();
    final effectiveSelected = categories.contains(_selectedCategory)
        ? _selectedCategory
        : categories.first;
    final isSearching = _filter.trim().isNotEmpty;
    final matchingCategories = [
      for (final cat in categories)
        if (_matchesCategory(cat)) cat,
    ];
    final contentHPad = width >= 1280 ? 48.0 : 36.0;

    return SettingsLayoutScope(
      isDesktop: true,
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left Category Rail — flat surface + 1px hairline border
              Container(
                key: const Key('settings-desktop-rail'),
                width: 236,
                decoration: BoxDecoration(
                  color: c.shellSurface,
                  border: Border(right: BorderSide(color: c.line)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 16, 14, 10),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Back',
                            onPressed: _exitSettings,
                            icon: const Icon(
                              LucideIcons.chevronLeft,
                              size: 18,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Text(
                              'Settings',
                              style: TextStyle(
                                color: c.text,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      child: _buildSearchField(context, compact: true),
                    ),
                    Divider(height: 1, color: c.line),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: [
                          for (final cat in categories)
                            _DesktopCategoryRailItem(
                              icon: cat.icon,
                              label: cat.label,
                              selected: !isSearching && effectiveSelected == cat,
                              dimmed:
                                  isSearching &&
                                  !matchingCategories.contains(cat),
                              onTap: () => _selectCategory(cat),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Right Content Pane — generous fluid padding, left-aligned max measure ~960px
              Expanded(
                child: ListView(
                  key: const Key('settings-desktop-content'),
                  controller: _rightPaneScrollCtrl,
                  padding: EdgeInsets.symmetric(
                    horizontal: contentHPad,
                    vertical: 28,
                  ),
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 960),
                        child: isSearching
                            ? (matchingCategories.isEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 48,
                                      ),
                                      child: Text(
                                        'No settings match "${_filter.trim()}".',
                                        style: TextStyle(
                                          color: c.dim,
                                          fontSize: 14,
                                        ),
                                      ),
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (var i = 0;
                                            i < matchingCategories.length;
                                            i++) ...[
                                          if (i > 0)
                                            const SizedBox(height: 36),
                                          SettingsCategoryHeader(
                                            title: matchingCategories[i]
                                                .headerTitle,
                                            description: matchingCategories[i]
                                                .description,
                                          ),
                                          _buildCategoryContent(
                                            context,
                                            matchingCategories[i],
                                            settings,
                                            srvState,
                                            onzokuProfiles,
                                          ),
                                        ],
                                      ],
                                    ))
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SettingsCategoryHeader(
                                    title: effectiveSelected.headerTitle,
                                    description: effectiveSelected.description,
                                  ),
                                  _buildCategoryContent(
                                    context,
                                    effectiveSelected,
                                    settings,
                                    srvState,
                                    onzokuProfiles,
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileLayout(
    BuildContext context,
    SettingsState settings,
    ServersState srvState,
    List<OnzokuTranscodeProfileItem> onzokuProfiles,
  ) {
    final c = context.colors;
    final categories = _availableCategories();
    final matching = [
      for (final cat in categories)
        if (_matchesCategory(cat)) cat,
    ];

    return SettingsLayoutScope(
      isDesktop: false,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          backgroundColor: c.bg,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _exitSettings,
            icon: const Icon(LucideIcons.chevronLeft, size: 20),
          ),
          title: const Text('Settings'),
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: AppTokens.spaceXl),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceMd,
                AppTokens.spaceSm,
                AppTokens.spaceMd,
                AppTokens.spaceXs,
              ),
              child: _buildSearchField(context, compact: false),
            ),
            if (matching.isEmpty)
              Padding(
                padding: const EdgeInsets.all(AppTokens.spaceLg),
                child: Text(
                  'No settings match "${_filter.trim()}".',
                  style: TextStyle(color: c.dim, fontSize: 14),
                ),
              )
            else
              for (final cat in matching) ...[
                SettingsMobileSectionHeader(title: cat.headerTitle),
                _buildCategoryContent(
                  context,
                  cat,
                  settings,
                  srvState,
                  onzokuProfiles,
                ),
              ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final srvState = ref.watch(serversProvider);
    final onzokuProfiles =
        ref.watch(onzokuTranscodeProfilesProvider).asData?.value ?? const [];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 840) {
          return _buildDesktopLayout(
            context,
            constraints.maxWidth,
            settings,
            srvState,
            onzokuProfiles,
          );
        }
        return _buildMobileLayout(
          context,
          settings,
          srvState,
          onzokuProfiles,
        );
      },
    );
  }
}

class _DesktopCategoryRailItem extends StatelessWidget {
  const _DesktopCategoryRailItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.accentDim : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 40,
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 3,
                height: selected ? 22 : 0,
                decoration: BoxDecoration(
                  color: selected ? c.accent : Colors.transparent,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(2),
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Icon(
                icon,
                size: 16,
                color: selected
                    ? c.accent
                    : (dimmed ? c.faint : c.dim),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? c.accent
                        : (dimmed ? c.faint : c.text),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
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
        final effectiveSelected = selectedDeviceId.trim().isEmpty
            ? AudioOutputDevice.auto.id
            : selectedDeviceId;
        if (!seenIds.contains(effectiveSelected)) {
          addUnique(
            AudioOutputDevice(
              id: effectiveSelected,
              description: effectiveSelected,
            ),
          );
        }

        return SettingsControlRow(
          title: 'Audio output device',
          subtitle: 'Select which audio output device receives playback.',
          desktopControlWidth: 280,
          control: DropdownButtonFormField<String>(
            key: ValueKey('audio-device-$effectiveSelected-${devices.length}'),
            initialValue: effectiveSelected,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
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
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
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
        SettingsToggleRow(
          icon: LucideIcons.slidersVertical,
          iconColor: config.enabled ? c.accent : c.dim,
          title: '10-band equalizer',
          subtitle: config.enabled
              ? 'Active · $currentPreset'
              : 'Off · Adjust frequency bands for desktop playback',
          value: config.enabled,
          onChanged: (enabled) => onChanged(config.copyWith(enabled: enabled)),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, AppTokens.spaceMd),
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
                                        color:
                                            config.bandGainsDb[i].abs() >= 0.05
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
                                          data: SliderTheme.of(context)
                                              .copyWith(
                                                trackHeight: 3,
                                                thumbShape:
                                                    const RoundSliderThumbShape(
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

class _OfflineDownloadsSettingsBody extends ConsumerWidget {
  const _OfflineDownloadsSettingsBody({required this.settings});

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

    return SettingsEditorialList(
      children: [
        SettingsControlRow(
          title: 'Offline storage limit',
          subtitle:
              'Least-recently-played offline tracks are evicted automatically when the cap is exceeded.',
          trailingMeta: Text(
            '${formatDownloadBytes(dl.totalCompletedBytes)} used',
            style: TextStyle(
              color: c.dim,
              fontSize: 12,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          desktopControlWidth: 220,
          control: DropdownButtonFormField<int>(
            key: ValueKey('offline-limit-${settings.offlineMaxStorageBytes}'),
            initialValue: settings.offlineMaxStorageBytes,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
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
        ),
        SettingsToggleRow(
          icon: LucideIcons.wifi,
          title: 'Wi-Fi only downloads',
          subtitle: dl.waitingForWifi
              ? 'Waiting for Wi-Fi connection before resuming downloads'
              : 'Defer offline downloads when on metered mobile data',
          subtitleColor: dl.waitingForWifi ? c.warn : c.dim,
          value: settings.wifiOnlyDownloads,
          onChanged: (v) => unawaited(
            ref.read(settingsProvider.notifier).setWifiOnlyDownloads(v),
          ),
        ),
        SettingsToggleRow(
          icon: LucideIcons.heart,
          title: 'Auto-download starred tracks',
          subtitle: 'Automatically save favorited tracks for offline playback',
          value: settings.autoDownloadStarred,
          onChanged: (v) {
            final settingsNotifier = ref.read(settingsProvider.notifier);
            final client = v ? ref.read(subsonicClientProvider) : null;
            final downloadManager = v
                ? ref.read(downloadManagerProvider)
                : null;
            unawaited(() async {
              await settingsNotifier.setAutoDownloadStarred(v);
              if (!v || client == null || downloadManager == null) return;
              try {
                final starred = await client.getStarred2();
                if (starred.songs.isNotEmpty) {
                  await downloadManager.syncStarredDownloads(starred.songs);
                }
              } catch (_) {}
            }());
          },
        ),
        SettingsActionRow(
          icon: LucideIcons.hardDriveDownload,
          title: 'Offline storage & downloads',
          subtitle:
              '${formatDownloadBytes(dl.totalCompletedBytes)} used · ${dl.completedTracks.length} tracks',
          onTap: () => context.go('/downloads'),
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
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final customUri = widget.settings.downloadsCustomRootUri;
    final hasCustom = customUri != null && customUri.isNotEmpty;
    final displayLabel = hasCustom
        ? (widget.settings.downloadsCustomRootLabel?.isNotEmpty == true
              ? widget.settings.downloadsCustomRootLabel!
              : customUri)
        : 'Default app folder';

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.folder, size: 18, color: c.dim),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Downloads folder',
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayLabel,
                      key: const Key('settings-downloads-folder-label'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
          const SizedBox(height: 6),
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
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final state = ref.watch(updateBannerProvider);
    final res = state.result;
    final release = res?.latestRelease;
    final installMethod = ref.watch(installMethodProvider);
    final desktopUpdateState = ref.watch(desktopUpdateProvider);

    final String statusText;
    final Color statusColor;
    if (desktopUpdateState.downloading) {
      final pct = (desktopUpdateState.downloadProgress * 100).round();
      statusText = pct > 0 ? 'Downloading update ($pct%)…' : 'Downloading update…';
      statusColor = c.accent;
    } else if (desktopUpdateState.downloadError != null) {
      statusText = desktopUpdateState.downloadError!;
      statusColor = c.err;
    } else if (state.checking) {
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

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final actions = Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (res?.updateAvailable == true &&
                  release != null &&
                  release.htmlUrl.isNotEmpty &&
                  !desktopUpdateState.downloading)
                FilledButton.tonal(
                  onPressed: () {
                    if (installMethod.supportsInAppSelfUpdate) {
                      unawaited(
                        ref
                            .read(desktopUpdateProvider.notifier)
                            .downloadAndApplyLatest(
                              fallbackReleaseUrl: release.htmlUrl,
                            ),
                      );
                    } else {
                      unawaited(_openUrl(release.htmlUrl));
                    }
                  },
                  child: Text(installMethod.updateActionLabel),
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

          final infoRow = Row(
            children: [
              Icon(LucideIcons.download, size: 18, color: c.dim),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'App updates',
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      statusText,
                      style: TextStyle(color: statusColor, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            ],
          );

          final Widget mainRow = constraints.maxWidth >= 520
              ? Row(
                  children: [
                    Expanded(child: infoRow),
                    const SizedBox(width: 16),
                    actions,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoRow,
                    const SizedBox(height: 10),
                    actions,
                  ],
                );

          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                mainRow,
                const SizedBox(height: 10),
                const _AndroidShizukuStatusRow(),
              ],
            );
          }
          return mainRow;
        },
      ),
    );
  }
}

class _AndroidShizukuStatusRow extends StatefulWidget {
  const _AndroidShizukuStatusRow();

  @override
  State<_AndroidShizukuStatusRow> createState() =>
      _AndroidShizukuStatusRowState();
}

class _AndroidShizukuStatusRowState extends State<_AndroidShizukuStatusRow>
    with WidgetsBindingObserver {
  AndroidShizukuStatus? _status;
  bool _requesting = false;
  bool _lastRequestFailed = false;
  String? _feedbackMessage;
  StreamSubscription<AndroidShizukuStatus>? _shizukuSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shizukuSub = AndroidUpdaterBridge.shizukuStatusStream.listen((s) {
      if (!mounted) return;
      setState(() {
        _status = s;
        if (s.authorized || !s.available) {
          _lastRequestFailed = false;
          _feedbackMessage = null;
        }
      });
    });
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_shizukuSub?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
    }
  }

  Future<void> _refresh() async {
    final s = await AndroidUpdaterBridge.getShizukuStatus();
    if (!mounted) return;
    setState(() {
      _status = s;
      if (s.authorized || !s.available) {
        _lastRequestFailed = false;
        _feedbackMessage = null;
      }
    });
  }

  String _messageForResult(ShizukuPermissionRequestResult result) {
    if (result.isTimeout) {
      return "Permission prompt didn't appear — open Shizuku → Authorized applications to allow Kikite.";
    }
    if (result.isRationaleRequired) {
      return result.message.isNotEmpty
          ? result.message
          : 'Shizuku permission was previously denied — open Shizuku → Authorized applications to allow Kikite.';
    }
    if (result.isDenied) {
      return 'Permission denied — open Shizuku → Authorized applications to allow Kikite.';
    }
    if (result.isUnavailable) {
      return result.message.isNotEmpty
          ? result.message
          : 'Shizuku is not running.';
    }
    return result.message.isNotEmpty
        ? 'Could not request permission (${result.message}) — open Shizuku → Authorized applications to allow Kikite.'
        : 'Could not request permission — open Shizuku → Authorized applications to allow Kikite.';
  }

  Future<void> _authorize() async {
    if (_requesting) return;
    setState(() {
      _requesting = true;
      _feedbackMessage = null;
    });
    ShizukuPermissionRequestResult? result;
    try {
      result = await AndroidUpdaterBridge.requestShizukuPermission();
    } finally {
      if (mounted) {
        setState(() {
          _requesting = false;
          if (result != null && !result.granted) {
            _lastRequestFailed = true;
            _feedbackMessage = _messageForResult(result);
          } else if (result?.granted == true) {
            _lastRequestFailed = false;
            _feedbackMessage = null;
          }
        });
        await _refresh();
      }
    }
  }

  Future<void> _openShizuku() async {
    final opened = await AndroidUpdaterBridge.openShizukuApp();
    if (!mounted || opened) return;
    setState(() {
      _feedbackMessage =
          'Could not open Shizuku app. Open it manually from your app drawer.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = _status;
    final String label;
    final Color color;
    if (s == null) {
      label = 'Checking Shizuku status…';
      color = c.dim;
    } else if (s.available && s.authorized) {
      label = 'Shizuku authorized — silent in-app updates ready';
      color = c.ok;
    } else if (s.available) {
      label = 'Shizuku detected — authorize for silent in-app updates';
      color = c.accent;
    } else {
      label = 'Using standard Android installer (Shizuku not running)';
      color = c.dim;
    }

    final needsAuth = s != null && s.available && !s.authorized;
    final prioritizeOpenShizuku =
        needsAuth && (s.shouldShowRationale || _lastRequestFailed);
    final inlineHint =
        _feedbackMessage ??
        (needsAuth && s.shouldShowRationale
            ? 'Shizuku permission was previously denied — open Shizuku → Authorized applications to allow Kikite.'
            : null);

    return Padding(
      padding: const EdgeInsets.only(left: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(color: color, fontSize: 12),
              ),
              if (needsAuth) ...[
                if (prioritizeOpenShizuku)
                  FilledButton.tonal(
                    onPressed: _requesting
                        ? null
                        : () => unawaited(_openShizuku()),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Open Shizuku'),
                  )
                else
                  FilledButton.tonal(
                    onPressed: _requesting
                        ? null
                        : () => unawaited(_authorize()),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      _requesting ? 'Requesting…' : 'Authorize Shizuku',
                    ),
                  ),
                if (prioritizeOpenShizuku)
                  OutlinedButton(
                    onPressed: _requesting
                        ? null
                        : () => unawaited(_authorize()),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      _requesting ? 'Requesting…' : 'Authorize Shizuku',
                    ),
                  )
                else
                  OutlinedButton(
                    onPressed: _requesting
                        ? null
                        : () => unawaited(_openShizuku()),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Open Shizuku'),
                  ),
              ],
              IconButton(
                tooltip: 'Re-check Shizuku status',
                icon: Icon(LucideIcons.refreshCw, size: 14, color: c.dim),
                onPressed: _requesting ? null : () => unawaited(_refresh()),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (inlineHint != null) ...[
            const SizedBox(height: 4),
            Text(
              inlineHint,
              style: TextStyle(color: c.warn, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _editSessionDeviceName(
  BuildContext context,
  WidgetRef ref,
  String currentName,
) async {
  final saved = await showDialog<String>(
    context: context,
    builder: (_) => _SessionDeviceNameDialog(initialName: currentName),
  );
  if (saved != null && context.mounted) {
    await ref.read(settingsProvider.notifier).setSessionDeviceName(saved);
  }
}

class _SessionDeviceNameDialog extends StatefulWidget {
  const _SessionDeviceNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_SessionDeviceNameDialog> createState() =>
      _SessionDeviceNameDialogState();
}

class _SessionDeviceNameDialogState extends State<_SessionDeviceNameDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Device name'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: 48,
        decoration: InputDecoration(
          hintText: defaultSessionDeviceName(),
          helperText: 'Shown to other devices in listening sessions',
        ),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _ServerDiscordPresenceSection extends ConsumerStatefulWidget {
  const _ServerDiscordPresenceSection();

  @override
  ConsumerState<_ServerDiscordPresenceSection> createState() =>
      _ServerDiscordPresenceSectionState();
}

class _ServerDiscordPresenceSectionState
    extends ConsumerState<_ServerDiscordPresenceSection> {
  static const String _devToolsSnippet =
      "window.webpackChunkdiscord_app.push([[Math.random()],{},e=>{for(const m of Object.values(e.c)){const t=m?.exports?.default?.getToken?.()||m?.exports?.getToken?.();if(typeof t==='string'&&t.length>20){copy(t);console.log('Discord token copied to clipboard!');break}}}]);";

  final TextEditingController _tokenCtrl = TextEditingController();
  OnzokuDiscordPresenceConfig? _config;
  bool _loading = true;
  bool _saving = false;
  bool _obscureToken = true;
  bool _showTokenHelp = false;
  bool _copiedSnippet = false;
  String? _loadError;
  String? _loadedServerId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  static String _sanitizeToken(String raw) {
    var s = raw.trim();
    if (s.length >= 2 &&
        ((s.startsWith('"') && s.endsWith('"')) ||
            (s.startsWith("'") && s.endsWith("'")))) {
      s = s.substring(1, s.length - 1).trim();
    }
    if (s.toLowerCase().startsWith('bearer ')) {
      s = s.substring(7).trim();
    }
    return s;
  }

  Future<void> _pasteTokenFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final cleaned = _sanitizeToken(data?.text ?? '');
    if (cleaned.isEmpty) return;
    _tokenCtrl.text = cleaned;
    _tokenCtrl.selection = TextSelection.collapsed(offset: cleaned.length);
  }

  Future<void> _copyDevToolsSnippet() async {
    await Clipboard.setData(const ClipboardData(text: _devToolsSnippet));
    if (!mounted) return;
    setState(() => _copiedSnippet = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedSnippet = false);
    });
  }

  Future<void> _openQrLoginDialog() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _saving) return;
    final completed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _DiscordQrLoginDialog(client: client),
    );
    if (completed == true && mounted) {
      await _load();
    }
  }

  Future<void> _editClientId(String currentId) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _ServerDiscordClientIdDialog(initialId: currentId),
    );
    if (saved != null && mounted) {
      final trimmed = saved.trim();
      await _update(
        clientId: trimmed.isEmpty ? DiscordRpcConfig.defaultClientId : trimmed,
      );
    }
  }

  Future<void> _load() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    _loadedServerId = srv?.id;
    if (srv == null || !srv.isOnzoku || client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _config = null;
        });
      }
      return;
    }
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final cfg = await client.getOnzokuDiscordPresence();
      if (!mounted) return;
      setState(() {
        _config = cfg;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e is SubsonicException ? e.message : '$e';
      });
    }
  }

  Future<void> _update({
    bool? enabled,
    String? token,
    bool clearToken = false,
    bool? showWhenPaused,
    int? displayType,
    int? activityType,
    bool? showTimestamps,
    String? imagePriority,
    String? clientId,
  }) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _saving) return;
    setState(() {
      _saving = true;
      _loadError = null;
    });
    try {
      final updated = await client.updateOnzokuDiscordPresence(
        enabled: enabled,
        token: token,
        clearToken: clearToken,
        showWhenPaused: showWhenPaused,
        displayType: displayType,
        activityType: activityType,
        showTimestamps: showTimestamps,
        imagePriority: imagePriority,
        clientId: clientId,
      );
      if (!mounted) return;
      if (token != null) {
        _tokenCtrl.clear();
      }
      setState(() {
        _config = updated;
        _saving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _loadError = e is SubsonicException ? e.message : '$e';
      });
    }
  }

  Future<void> _removeToken() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _saving) return;
    setState(() {
      _saving = true;
      _loadError = null;
    });
    try {
      await client.deleteOnzokuDiscordPresence();
      if (!mounted) return;
      _tokenCtrl.clear();
      setState(() {
        final prev = _config ?? const OnzokuDiscordPresenceConfig();
        _config = prev.copyWith(
          enabled: false,
          hasToken: false,
          status: 'disabled',
          lastError: '',
        );
        _saving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _loadError = e is SubsonicException ? e.message : '$e';
      });
    }
  }

  void _saveManualToken() {
    final trimmed = _sanitizeToken(_tokenCtrl.text);
    if (trimmed.isEmpty) return;
    unawaited(_update(token: trimmed, enabled: true));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);
    if (srv != null && srv.id != _loadedServerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_load());
      });
    }

    final cfg = _config ?? const OnzokuDiscordPresenceConfig();
    final statusLower = cfg.status.toLowerCase();
    final (statusLabel, statusColor) = switch (statusLower) {
      'connected' => ('Connected', c.ok),
      'connecting' => ('Connecting...', c.warn),
      'idle' => ('Idle — waiting for playback', c.dim),
      'auth_failed' => ('Token rejected', c.err),
      'error' => ('Connection error', c.err),
      _ => ('Disabled', c.dim),
    };
    final pillColor = _loading ? c.dim : statusColor;
    final imagePriority = cfg.effectiveImagePriority;
    final controlsDisabled = _loading || _saving;

    return SettingsEditorialList(
      subheading: 'Server-side Discord Presence (All Devices)',
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 6,
                      children: [
                        Container(
                          key: const Key('settings-server-discord-status-pill'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: pillColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: pillColor.withValues(alpha: 0.32),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: pillColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                _loading ? 'Checking status...' : statusLabel,
                                style: TextStyle(
                                  color: pillColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!_loading && cfg.hasToken)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.shieldCheck,
                                size: 14,
                                color: c.ok,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Token saved (encrypted)',
                                style: TextStyle(
                                  color: c.ok,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: const Key('settings-server-discord-refresh-button'),
                    tooltip: 'Refresh',
                    visualDensity: VisualDensity.compact,
                    onPressed: controlsDisabled
                        ? null
                        : () => unawaited(_load()),
                    icon: controlsDisabled
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(LucideIcons.refreshCw, size: 15, color: c.dim),
                  ),
                ],
              ),
              if (cfg.lastError.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  cfg.lastError,
                  style: TextStyle(color: c.err, fontSize: 12),
                ),
              ],
              if (_loadError != null && _loadError!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _loadError!,
                  style: TextStyle(color: c.err, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        SettingsToggleRow(
          key: const Key('settings-server-discord-enabled-switch'),
          icon: LucideIcons.radio,
          iconColor: cfg.enabled ? c.accent : c.dim,
          title: 'Enable server-side Discord Presence',
          subtitle:
              'Updates your Discord status from Web, Mobile, and Desktop via Onzoku',
          value: cfg.enabled,
          onChanged: controlsDisabled
              ? null
              : (v) => unawaited(_update(enabled: v)),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    key: const Key('settings-server-discord-qr-button'),
                    onPressed: controlsDisabled
                        ? null
                        : () => unawaited(_openQrLoginDialog()),
                    icon: const Icon(LucideIcons.qrCode, size: 16),
                    label: Text(
                      cfg.hasToken
                          ? 'Reconnect with Discord QR'
                          : 'Sign in with Discord QR',
                    ),
                  ),
                  if (cfg.hasToken)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.err,
                        side: BorderSide(color: c.err.withValues(alpha: 0.45)),
                      ),
                      onPressed: controlsDisabled
                          ? null
                          : () => unawaited(_removeToken()),
                      icon: const Icon(LucideIcons.trash2, size: 14),
                      label: const Text('Disconnect'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('settings-server-discord-token-field'),
                      controller: _tokenCtrl,
                      obscureText: _obscureToken,
                      enabled: !_saving,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: cfg.hasToken
                            ? 'Or paste a new Discord token to replace'
                            : 'Or paste Discord user token manually',
                        suffixIcon: IconButton(
                          tooltip: _obscureToken ? 'Show token' : 'Hide token',
                          onPressed: () =>
                              setState(() => _obscureToken = !_obscureToken),
                          icon: Icon(
                            _obscureToken
                                ? LucideIcons.eye
                                : LucideIcons.eyeOff,
                            size: 16,
                          ),
                        ),
                      ),
                      onSubmitted: (_) => _saveManualToken(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('settings-server-discord-paste-button'),
                    onPressed: _saving
                        ? null
                        : () => unawaited(_pasteTokenFromClipboard()),
                    child: const Text('Paste'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _saving ? null : _saveManualToken,
                    child: const Text('Save'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => setState(() => _showTokenHelp = !_showTokenHelp),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _showTokenHelp
                            ? LucideIcons.chevronDown
                            : LucideIcons.chevronRight,
                        size: 14,
                        color: c.dim,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'How to get your token',
                        style: TextStyle(
                          color: c.dim,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_showTokenHelp) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1. Open Discord in your web browser and open DevTools (F12 → Console).\n'
                        '2. If prompted, type "allow pasting" and press Enter.\n'
                        '3. Copy and run the snippet below, then tap Paste and Save above.',
                        style: TextStyle(
                          color: c.dim,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key(
                          'settings-server-discord-copy-snippet-button',
                        ),
                        onPressed: () => unawaited(_copyDevToolsSnippet()),
                        icon: Icon(
                          _copiedSnippet
                              ? LucideIcons.check
                              : LucideIcons.copy,
                          size: 14,
                        ),
                        label: Text(
                          _copiedSnippet
                              ? 'Copied DevTools snippet'
                              : 'Copy DevTools snippet',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Updates your Discord profile from any device (Web, Mobile, Desktop) '
                'using a Discord Gateway connection maintained by your Onzoku server. '
                'Your token is stored encrypted at rest.',
                style: TextStyle(color: c.dim, fontSize: 11.5, height: 1.35),
              ),
            ],
          ),
        ),
        SettingsToggleRow(
          icon: LucideIcons.pause,
          title: 'Show when paused',
          subtitle: 'Keep presence visible while playback is paused',
          value: cfg.showWhenPaused,
          onChanged: controlsDisabled
              ? null
              : (v) => unawaited(_update(showWhenPaused: v)),
        ),
        SettingsToggleRow(
          icon: LucideIcons.clock,
          title: 'Show timestamps',
          subtitle: 'Display elapsed/remaining progress bar in Discord',
          value: cfg.showTimestamps,
          onChanged: controlsDisabled
              ? null
              : (v) => unawaited(_update(showTimestamps: v)),
        ),
        SettingsControlRow(
          title: 'Status display text',
          subtitle: 'Choose what appears as the primary status line',
          desktopControlWidth: 240,
          control: DropdownButtonFormField<int>(
            initialValue: const [0, 1, 2].contains(cfg.displayType)
                ? cfg.displayType
                : 0,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: const [
              DropdownMenuItem(value: 0, child: Text('App name')),
              DropdownMenuItem(value: 2, child: Text('Song title')),
              DropdownMenuItem(value: 1, child: Text('Artist name')),
            ],
            onChanged: controlsDisabled
                ? null
                : (v) {
                    if (v != null) {
                      unawaited(_update(displayType: v));
                    }
                  },
          ),
        ),
        SettingsControlRow(
          title: 'Activity type',
          subtitle: 'Verb shown next to Kikite in your Discord profile',
          desktopControlWidth: 240,
          control: DropdownButtonFormField<int>(
            initialValue: const [0, 2, 3, 5].contains(cfg.activityType)
                ? cfg.activityType
                : 2,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: const [
              DropdownMenuItem(value: 2, child: Text('Listening')),
              DropdownMenuItem(value: 0, child: Text('Playing')),
              DropdownMenuItem(value: 3, child: Text('Watching')),
              DropdownMenuItem(value: 5, child: Text('Competing')),
            ],
            onChanged: controlsDisabled
                ? null
                : (v) {
                    if (v != null) {
                      unawaited(_update(activityType: v));
                    }
                  },
          ),
        ),
        SettingsControlRow(
          title: 'Cover art source',
          subtitle: switch (imagePriority) {
            DiscordImagePriority.server =>
              'Uses public server art first; falls back to MusicBrainz + CAA.',
            DiscordImagePriority.musicbrainz =>
              'Looks up MusicBrainz + Cover Art Archive first, falling back to public server art.',
            DiscordImagePriority.none =>
              'Disable cover art in Discord and show the default Kikite icon.',
          },
          desktopControlWidth: 240,
          control: DropdownButtonFormField<DiscordImagePriority>(
            initialValue: imagePriority,
            isExpanded: true,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            items: [
              for (final p in DiscordImagePriority.values)
                DropdownMenuItem(value: p, child: Text(p.label)),
            ],
            onChanged: controlsDisabled
                ? null
                : (v) {
                    if (v != null) {
                      unawaited(_update(imagePriority: v.id));
                    }
                  },
          ),
        ),
        SettingsActionRow(
          icon: LucideIcons.keyRound,
          title: 'Discord Application / Client ID',
          subtitle: cfg.effectiveClientId,
          trailing: Icon(LucideIcons.pencil, size: 15, color: c.faint),
          onTap: controlsDisabled
              ? null
              : () => unawaited(_editClientId(cfg.effectiveClientId)),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.users, size: 16, color: c.dim),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Listen-Along Rich Presence (party size & join button) is '
                  'toggled per session inside the Listen Along sheet (off by default).',
                  style: TextStyle(color: c.dim, fontSize: 12, height: 1.35),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ServerDiscordClientIdDialog extends StatefulWidget {
  const _ServerDiscordClientIdDialog({required this.initialId});

  final String initialId;

  @override
  State<_ServerDiscordClientIdDialog> createState() =>
      _ServerDiscordClientIdDialogState();
}

class _ServerDiscordClientIdDialogState
    extends State<_ServerDiscordClientIdDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialId);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: const Text('Discord Application / Client ID'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Default: ${DiscordRpcConfig.defaultClientId}',
            style: TextStyle(color: c.dim, fontSize: 12),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          TextField(
            controller: _ctrl,
            decoration: const InputDecoration(
              labelText: 'Application Client ID',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(DiscordRpcConfig.defaultClientId),
          child: const Text('Reset'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _DiscordQrLoginDialog extends StatefulWidget {
  const _DiscordQrLoginDialog({required this.client});

  final SubsonicClient client;

  @override
  State<_DiscordQrLoginDialog> createState() => _DiscordQrLoginDialogState();
}

class _DiscordQrLoginDialogState extends State<_DiscordQrLoginDialog> {
  OnzokuDiscordQrSession? _session;
  bool _starting = true;
  String? _error;
  Timer? _pollTimer;
  bool _polling = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  void _cancelSessionIfActive(OnzokuDiscordQrSession? sess) {
    if (sess != null &&
        sess.sessionId.isNotEmpty &&
        !_completed &&
        !sess.isTerminal) {
      unawaited(
        widget.client
            .cancelOnzokuDiscordQrLogin(sess.sessionId)
            .catchError((Object _) {}),
      );
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _cancelSessionIfActive(_session);
    super.dispose();
  }

  Future<void> _start() async {
    _pollTimer?.cancel();
    _pollTimer = null;
    final previous = _session;
    _session = null;
    _cancelSessionIfActive(previous);
    if (mounted) {
      setState(() {
        _starting = true;
        _error = null;
        _session = null;
      });
    }
    try {
      final sess = await widget.client.startOnzokuDiscordQrLogin();
      if (!mounted) {
        _cancelSessionIfActive(sess);
        return;
      }
      setState(() {
        _session = sess;
        _starting = false;
        _error = sess.error.isNotEmpty ? sess.error : null;
      });
      if (sess.sessionId.isNotEmpty && !sess.isTerminal) {
        _pollTimer = Timer.periodic(
          const Duration(seconds: 2),
          (_) => unawaited(_poll()),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = e is SubsonicException ? e.message : '$e';
      });
    }
  }

  Future<void> _poll() async {
    final sess = _session;
    if (_polling || _completed || sess == null || sess.sessionId.isEmpty) {
      return;
    }
    _polling = true;
    try {
      final next = await widget.client.getOnzokuDiscordQrStatus(sess.sessionId);
      if (!mounted || _session?.sessionId != sess.sessionId) return;
      setState(() {
        _session = next;
        _error = next.error.isNotEmpty ? next.error : null;
      });
      if (next.isCompleted) {
        _completed = true;
        _pollTimer?.cancel();
        _pollTimer = null;
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (mounted) Navigator.of(context).pop(true);
        });
      } else if (next.isTerminal) {
        _pollTimer?.cancel();
        _pollTimer = null;
      }
    } catch (e) {
      if (!mounted || _session?.sessionId != sess.sessionId) return;
      setState(() {
        _error = e is SubsonicException ? e.message : '$e';
      });
    } finally {
      _polling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sess = _session;
    final statusLower = (sess?.status ?? '').toLowerCase();
    final isScanned =
        statusLower == 'scanned' ||
        statusLower == 'pending_confirm' ||
        statusLower == 'confirming';
    final isCompleted = sess?.isCompleted ?? false;
    final isExpired = statusLower == 'expired';
    final isFailed =
        _error != null ||
        statusLower == 'error' ||
        statusLower == 'failed' ||
        statusLower == 'cancelled' ||
        statusLower == 'canceled';

    final String statusMessage;
    final Color statusColor;
    if (_starting) {
      statusMessage = 'Starting Discord QR login...';
      statusColor = c.dim;
    } else if (isCompleted) {
      statusMessage = (sess?.username ?? '').isNotEmpty
          ? 'Connected as ${sess!.username}!'
          : 'Connected to Discord!';
      statusColor = c.ok;
    } else if (isScanned) {
      statusMessage = (sess?.username ?? '').isNotEmpty
          ? 'Confirm login as ${sess!.username} in Discord...'
          : 'Confirm login in Discord...';
      statusColor = c.accent;
    } else if (isExpired) {
      statusMessage = 'QR code expired. Generate a new one to try again.';
      statusColor = c.warn;
    } else if (isFailed) {
      statusMessage = _error?.isNotEmpty == true
          ? _error!
          : 'Discord QR login failed.';
      statusColor = c.err;
    } else {
      statusMessage = 'Scan with the Discord mobile app';
      statusColor = c.text;
    }

    return AlertDialog(
      backgroundColor: c.elevated,
      title: const Text('Sign in with Discord QR'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_starting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: CircularProgressIndicator(),
              )
            else if (isCompleted)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Icon(LucideIcons.circleCheck, size: 56, color: c.ok),
              )
            else if (sess != null &&
                sess.qrUrl.isNotEmpty &&
                !isExpired &&
                !isFailed)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: QrCodeWidget(data: sess.qrUrl, size: 210),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Icon(
                  isExpired ? LucideIcons.clock : LucideIcons.circleAlert,
                  size: 44,
                  color: isExpired ? c.warn : c.err,
                ),
              ),
            const SizedBox(height: 16),
            Text(
              statusMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: statusColor,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (!_starting && !isCompleted && !isExpired && !isFailed) ...[
              const SizedBox(height: 6),
              Text(
                'Open Discord on your phone → Settings → Scan QR Code.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (isExpired || isFailed)
          FilledButton.tonal(
            onPressed: _starting ? null : () => unawaited(_start()),
            child: const Text('Try again'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_completed),
          child: Text(isCompleted ? 'Done' : 'Cancel'),
        ),
      ],
    );
  }
}

class _AccountManagementDialog extends ConsumerStatefulWidget {
  const _AccountManagementDialog({required this.server});

  final ServerConfig server;

  @override
  ConsumerState<_AccountManagementDialog> createState() =>
      _AccountManagementDialogState();
}

class _AccountManagementDialogState
    extends ConsumerState<_AccountManagementDialog> {
  late final TextEditingController _userCtrl = TextEditingController(
    text: widget.server.username,
  );
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();

  bool _loading = false;
  bool _saving = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  String? _error;
  String _initialUsername = '';
  String _initialEmail = '';

  bool get _isOnzoku => widget.server.isOnzoku;

  @override
  void initState() {
    super.initState();
    _initialUsername = widget.server.username;
    if (_isOnzoku) {
      _loading = true;
      unawaited(_loadAccount());
    }
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAccount() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'No active server connection.';
        });
      }
      return;
    }
    try {
      final info = await client.getOnzokuUserAccount();
      if (!mounted) return;
      _initialUsername = info.username.isNotEmpty
          ? info.username
          : widget.server.username;
      _initialEmail = info.email;
      _userCtrl.text = _initialUsername;
      _emailCtrl.text = _initialEmail;
      setState(() {
        _loading = false;
        _error = null;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load account: $e';
      });
    }
  }

  Future<void> _save() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() => _error = 'No active server connection.');
      return;
    }

    final newPassword = _passCtrl.text;
    final confirmPassword = _confirmCtrl.text;

    if (_isOnzoku) {
      final newUsername = _userCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      if (newUsername.isEmpty) {
        setState(() => _error = 'Username cannot be empty.');
        return;
      }
      if (newPassword.isNotEmpty && newPassword != confirmPassword) {
        setState(() => _error = 'Passwords do not match.');
        return;
      }
      final renamed = newUsername != _initialUsername;
      final emailChanged = email != _initialEmail;
      if (!renamed && !emailChanged && newPassword.isEmpty) {
        Navigator.of(context).pop();
        return;
      }

      final serversNotifier = ref.read(serversProvider.notifier);
      final activeSrv = ref.read(activeServerProvider) ?? widget.server;
      setState(() {
        _saving = true;
        _error = null;
      });
      try {
        final updated = await client.updateOnzokuUserAccount(
          newUsername: renamed ? newUsername : null,
          email: emailChanged ? email : null,
          password: newPassword.isNotEmpty ? newPassword : null,
        );
        final resolvedUsername = updated.username.isNotEmpty
            ? updated.username
            : newUsername;
        if (renamed) {
          await serversNotifier.updateActiveUsername(resolvedUsername);
        }
        if (newPassword.isNotEmpty && activeSrv.authMode != AuthMode.apiKey) {
          await serversNotifier.saveAndConnect(
            activeSrv.copyWith(
              username: renamed ? resolvedUsername : activeSrv.username,
              credential: newPassword,
            ),
          );
        }
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.of(context).pop();
        messenger?.showSnackBar(
          const SnackBar(content: Text('Account updated.')),
        );
      } on SubsonicException catch (e) {
        if (!mounted) return;
        setState(() => _error = e.message);
      } catch (e) {
        if (!mounted) return;
        setState(() => _error = 'Failed to update account: $e');
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    } else {
      if (newPassword.isEmpty) {
        setState(() => _error = 'Please enter a new password.');
        return;
      }
      if (newPassword != confirmPassword) {
        setState(() => _error = 'Passwords do not match.');
        return;
      }
      final username = widget.server.username.trim();
      if (username.isEmpty) {
        setState(() => _error = 'Username is unavailable for this server.');
        return;
      }

      final serversNotifier = ref.read(serversProvider.notifier);
      final activeSrv = ref.read(activeServerProvider) ?? widget.server;
      setState(() {
        _saving = true;
        _error = null;
      });
      try {
        await client.changePassword(
          username: username,
          password: newPassword,
        );
        if (activeSrv.authMode != AuthMode.apiKey) {
          await serversNotifier.saveAndConnect(
            activeSrv.copyWith(credential: newPassword),
          );
        }
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.of(context).pop();
        messenger?.showSnackBar(
          const SnackBar(content: Text('Password updated.')),
        );
      } on SubsonicException catch (e) {
        if (!mounted) return;
        setState(() => _error = e.message);
      } catch (e) {
        if (!mounted) return;
        setState(() => _error = 'Failed to update password: $e');
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(_isOnzoku ? 'Manage account' : 'Change password'),
      content: SizedBox(
        width: 420,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _userCtrl,
                      enabled: _isOnzoku && !_saving,
                      decoration: const InputDecoration(labelText: 'Username'),
                    ),
                    if (_isOnzoku) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailCtrl,
                        enabled: !_saving,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email (optional)',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passCtrl,
                      enabled: !_saving,
                      obscureText: _obscurePass,
                      decoration: InputDecoration(
                        labelText: _isOnzoku
                            ? 'New password (leave blank to keep)'
                            : 'New password',
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscurePass = !_obscurePass),
                          icon: Icon(
                            _obscurePass ? LucideIcons.eye : LucideIcons.eyeOff,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _confirmCtrl,
                      enabled: !_saving,
                      obscureText: _obscureConfirm,
                      decoration: InputDecoration(
                        labelText: 'Confirm password',
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                          icon: Icon(
                            _obscureConfirm
                                ? LucideIcons.eye
                                : LucideIcons.eyeOff,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: (_loading || _saving) ? null : () => unawaited(_save()),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
