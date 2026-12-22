import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_auth.dart';
import '../../../core/desktop/desktop_shortcuts.dart';
import '../../../core/desktop/update_service.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/updates/update_checker.dart' hide compareSemver;
import '../../../l10n/l10n.dart';
import '../desktop_settings_section.dart';
import '../settings_widgets.dart';

/// Opens an external URL, falling back to copying it to clipboard with a SnackBar.
Future<void> openSettingsExternalLink(BuildContext context, String url) async {
  final opened = await DesktopUpdateService.openExternalUrl(url);
  if (!opened && context.mounted) {
    await Clipboard.setData(ClipboardData(text: url));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.setBCopiedUrlToClipboard(url))),
      );
    }
  }
}

class AboutSettingsSection extends ConsumerWidget {
  const AboutSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          children: [
            SettingsActionRow(
              icon: LucideIcons.info,
              title: l10n.appTitle,
              subtitle:
                  'v${UpdateChecker.defaultAppVersion} · ${platformClientName()}',
              showChevron: false,
            ),
            if (!kIsWeb) ...[
              SettingsToggleRow(
                icon: LucideIcons.refreshCw,
                title: l10n.settingsCheckUpdatesAuto,
                subtitle: l10n.settingsCheckUpdatesAutoSubtitle,
                value: settings.checkUpdatesEnabled,
                onChanged: (v) => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setCheckUpdatesEnabled(v),
                ),
              ),
              if (isDesktopOS)
                DesktopUpdaterTile(
                  updateState: ref.watch(desktopUpdateProvider),
                )
              else
                const _AppUpdatesTile(),
            ],
          ],
        ),
        SettingsEditorialList(
          subheading: l10n.settingsLinksHeading,
          children: [
            SettingsActionRow(
              icon: LucideIcons.code,
              title: l10n.settingsGitHubRepo,
              subtitle: 'github.com/Pulsar-DT/kikite',
              trailing: Icon(LucideIcons.externalLink, size: 15, color: c.dim),
              onTap: () => unawaited(
                openSettingsExternalLink(
                  context,
                  'https://github.com/Pulsar-DT/kikite',
                ),
              ),
            ),
            SettingsActionRow(
              icon: LucideIcons.tag,
              title: l10n.settingsReleases,
              subtitle: l10n.settingsReleasesSubtitle,
              trailing: Icon(LucideIcons.externalLink, size: 15, color: c.dim),
              onTap: () => unawaited(
                openSettingsExternalLink(
                  context,
                  'https://github.com/Pulsar-DT/kikite/releases',
                ),
              ),
            ),
            SettingsActionRow(
              icon: LucideIcons.bug,
              title: l10n.settingsReportIssue,
              subtitle: l10n.settingsReportIssueSubtitle,
              trailing: Icon(LucideIcons.externalLink, size: 15, color: c.dim),
              onTap: () => unawaited(
                openSettingsExternalLink(
                  context,
                  'https://github.com/Pulsar-DT/kikite/issues',
                ),
              ),
            ),
          ],
        ),
      ],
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
    final l10n = context.l10n;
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
      statusText = pct > 0
          ? l10n.setBDownloadingUpdatePercent(pct)
          : l10n.setBDownloadingUpdate;
      statusColor = c.accent;
    } else if (desktopUpdateState.downloadError != null) {
      statusText = desktopUpdateState.downloadError!;
      statusColor = c.err;
    } else if (state.checking) {
      statusText = l10n.setBCheckingForUpdates;
      statusColor = c.dim;
    } else if (res == null) {
      statusText = l10n.setBUpdateCurrentVersion(
        UpdateChecker.defaultAppVersion,
      );
      statusColor = c.dim;
    } else if (res.error != null) {
      statusText = res.error!;
      statusColor = c.err;
    } else if (res.updateAvailable && release != null) {
      statusText = l10n.setBUpdateAvailableVersion(release.version);
      statusColor = c.accent;
    } else {
      statusText = l10n.setBUpdateUpToDate(res.currentVersion);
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
                  child: Text(installMethod.localizedUpdateActionLabel(l10n)),
                ),
              OutlinedButton(
                onPressed: state.checking
                    ? null
                    : () => unawaited(
                        ref.read(updateBannerProvider.notifier).checkNow(),
                      ),
                child: Text(l10n.settingsCheckForUpdates),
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
                      l10n.settingsAppUpdates,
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

  String _messageForResult(
    AppLocalizations l10n,
    ShizukuPermissionRequestResult result,
  ) {
    if (result.isTimeout) {
      return l10n.setBShizukuTimeout;
    }
    if (result.isRationaleRequired) {
      return result.message.isNotEmpty
          ? result.message
          : l10n.setBShizukuPreviouslyDenied;
    }
    if (result.isDenied) {
      return l10n.setBShizukuDenied;
    }
    if (result.isUnavailable) {
      return result.message.isNotEmpty
          ? result.message
          : l10n.setBShizukuNotRunning;
    }
    return result.message.isNotEmpty
        ? l10n.setBShizukuRequestErrorDetail(result.message)
        : l10n.setBShizukuRequestError;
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
        final l10n = context.l10n;
        setState(() {
          _requesting = false;
          if (result != null && !result.granted) {
            _lastRequestFailed = true;
            _feedbackMessage = _messageForResult(l10n, result);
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
      _feedbackMessage = context.l10n.setBShizukuCouldNotOpen;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final s = _status;
    final String label;
    final Color color;
    if (s == null) {
      label = l10n.setBShizukuChecking;
      color = c.dim;
    } else if (s.available && s.authorized) {
      label = l10n.setBShizukuAuthorized;
      color = c.ok;
    } else if (s.available) {
      label = l10n.setBShizukuDetected;
      color = c.accent;
    } else {
      label = l10n.setBShizukuStandardInstaller;
      color = c.dim;
    }

    final needsAuth = s != null && s.available && !s.authorized;
    final prioritizeOpenShizuku =
        needsAuth && (s.shouldShowRationale || _lastRequestFailed);
    final inlineHint =
        _feedbackMessage ??
        (needsAuth && s.shouldShowRationale
            ? l10n.setBShizukuPreviouslyDenied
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
                    child: Text(l10n.setBOpenShizuku),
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
                      _requesting
                          ? l10n.setBRequesting
                          : l10n.setBAuthorizeShizuku,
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
                      _requesting
                          ? l10n.setBRequesting
                          : l10n.setBAuthorizeShizuku,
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
                    child: Text(l10n.setBOpenShizuku),
                  ),
              ],
              IconButton(
                tooltip: l10n.settingsReCheckShizuku,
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
