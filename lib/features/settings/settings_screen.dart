import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/playback_quality.dart';
import '../../core/desktop/desktop_shortcuts.dart';
import '../../core/downloads/download_storage.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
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
  String _filter = '';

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

  bool _matches(String keywords) {
    final q = _filter.trim().toLowerCase();
    if (q.isEmpty) return true;
    return keywords.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final srvState = ref.watch(serversProvider);
    final srv = srvState.activeServer;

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
                onChanged: (v) => setState(() => _filter = v),
                decoration: InputDecoration(
                  hintText: 'Search settings…',
                  prefixIcon: Icon(LucideIcons.search, size: 18, color: c.dim),
                ),
              ),
              const SizedBox(height: AppTokens.spaceLg),
              if (_matches('servers account url api token onzoku switch sign out logout shares links')) ...[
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
                                onPressed: srvState.scanStatus?.scanning == true
                                    ? null
                                    : () async {
                                        try {
                                          await SubsonicClient(srv).startScan();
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
                'appearance theme dark light amoled accent teal color background blur gradient solid dynamic app icon launcher',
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
                          SegmentedButton<AppThemeMode>(
                            showSelectedIcon: false,
                            segments: [
                              for (final m in AppThemeMode.values)
                                ButtonSegment(value: m, label: Text(m.label)),
                            ],
                            selected: {settings.themeMode},
                            onSelectionChanged: (sel) => ref
                                .read(settingsProvider.notifier)
                                .setTheme(sel.first),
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
                                InkWell(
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
                                            ? Colors.white
                                            : Colors.transparent,
                                        width: 2.5,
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
                            segments: [
                              for (final b in AmbienceStyle.values)
                                ButtonSegment(value: b, label: Text(b.label)),
                            ],
                            selected: {settings.ambienceStyle},
                            onSelectionChanged: (sel) => ref
                                .read(settingsProvider.notifier)
                                .setAmbienceStyle(sel.first),
                          ),
                        ],
                      ),
                    ),
                    if (!kIsWeb &&
                        defaultTargetPlatform == TargetPlatform.android)
                      SwitchListTile(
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
                'playback audio quality max mp3 opus aac replaygain gapless streaming bitrate',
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
                          DropdownButtonFormField<AudioQualityPreset>(
                            initialValue: settings.audioQuality,
                            decoration: const InputDecoration(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                            items: [
                              for (final p in AudioQualityPreset.values)
                                DropdownMenuItem(
                                  value: p,
                                  child: Text(p.label),
                                ),
                            ],
                            onChanged: (preset) {
                              if (preset != null) {
                                ref
                                    .read(settingsProvider.notifier)
                                    .setAudioQuality(preset);
                              }
                            },
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${settings.audioQuality.subtitle}. Changes apply to the next track.',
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
                            segments: [
                              for (final rg in ReplayGainMode.values)
                                ButtonSegment(value: rg, label: Text(rg.label)),
                            ],
                            selected: {settings.replayGainMode},
                            onSelectionChanged: (sel) => ref
                                .read(settingsProvider.notifier)
                                .setReplayGainMode(sel.first),
                          ),
                        ],
                      ),
                    ),
                    SwitchListTile(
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
                    SwitchListTile(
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
                    if (isMobilePlatform) ...[
                      SwitchListTile(
                        value: settings.adaptiveQuality,
                        title: const Text('Network-adaptive quality'),
                        subtitle: Text(
                          'Use independent mobile data quality (${settings.mobileAudioQuality.label}) on next track',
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
                              DropdownButtonFormField<AudioQualityPreset>(
                                initialValue: settings.mobileAudioQuality,
                                decoration: const InputDecoration(
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                ),
                                items: [
                                  for (final p in AudioQualityPreset.values)
                                    DropdownMenuItem(
                                      value: p,
                                      child: Text(p.label),
                                    ),
                                ],
                                onChanged: (preset) {
                                  if (preset != null) {
                                    ref
                                        .read(settingsProvider.notifier)
                                        .setMobileAudioQuality(preset);
                                  }
                                },
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${settings.mobileAudioQuality.subtitle}. Applied automatically when your device switches to mobile data.',
                                style: TextStyle(color: c.dim, fontSize: 12),
                              ),
                              const SizedBox(height: AppTokens.spaceSm),
                              Text(
                                settings.networkCondition ==
                                        NetworkCondition.cellular
                                    ? 'Detected network: Mobile data (active override: ${settings.mobileAudioQuality.label})'
                                    : 'Detected network: Wi-Fi / Ethernet (using ${settings.audioQuality.label})',
                                style: TextStyle(
                                  color: settings.networkCondition ==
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
                            '${(ref.watch(playbackProvider.select((s) => s.sleepRemaining))?.inMinutes ?? 0) + 1}m remaining',
                        },
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: () => showSleepTimerDialog(context, ref),
                    ),
                    if (DownloadStorage.isSupported) ...[
                      Padding(
                        padding: const EdgeInsets.all(AppTokens.spaceMd),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Offline download limit',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<int>(
                              initialValue: kDownloadCapPresetsMb
                                      .contains(settings.downloadCapMb)
                                  ? settings.downloadCapMb
                                  : 4096,
                              decoration: const InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                              items: [
                                for (final cap in kDownloadCapPresetsMb)
                                  DropdownMenuItem(
                                    value: cap,
                                    child: Text(formatDownloadCapLabel(cap)),
                                  ),
                              ],
                              onChanged: (cap) {
                                if (cap != null) {
                                  unawaited(
                                    ref
                                        .read(settingsProvider.notifier)
                                        .setDownloadCapMb(cap),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                      ListTile(
                        leading: const Icon(LucideIcons.hardDriveDownload, size: 18),
                        title: const Text('Offline storage & downloads'),
                        subtitle: Text(
                          '${formatDownloadBytes(ref.watch(downloadsProvider.select((d) => d.totalBytes)))} used · ${ref.watch(downloadsProvider.select((d) => d.completedTracks.length))} tracks',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                        trailing: const Icon(LucideIcons.chevronRight, size: 16),
                        onTap: () => context.push('/downloads'),
                      ),
                    ],
                  ],
                ),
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
              if (_matches('about version kikite milestone logs diagnostics export debug crash'))
                _SettingsSection(
                  title: 'About',
                  children: [
                    ListTile(
                      leading: const Icon(LucideIcons.info, size: 18),
                      title: const Text('Kikite'),
                      subtitle: Text(
                        'v1.0.0 · ${platformClientName()}',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                    ),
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
    return Material(
      color: c.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        side: BorderSide(color: c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceMd,
              AppTokens.spaceMd,
              AppTokens.spaceMd,
              AppTokens.spaceXs,
            ),
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}
