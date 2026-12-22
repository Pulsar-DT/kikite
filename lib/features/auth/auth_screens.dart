import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/providers.dart';
import '../../core/api/server_http_client.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/downloads/download_folder_service.dart';
import '../../core/routing/deep_link.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../../l10n/language_menu_button.dart';
import '../sessions/guest_join_dialog.dart';

Future<void> _enterLocalMusicDirectly(
  BuildContext context,
  WidgetRef ref,
) async {
  await ref.read(serversProvider.notifier).enableLocalLibraryMode();
  if (context.mounted) {
    context.go('/');
  }
}

Future<void> _enterLocalMusicWithPickedFolder(
  BuildContext context,
  WidgetRef ref,
) async {
  try {
    final picked = await DownloadFolderService.pickFolder();
    if (!context.mounted) return;
    if (picked == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'No folder selected. You can add folders anytime in Settings.',
          ),
          action: SnackBarAction(
            label: 'Open Local Mode',
            onPressed: () => unawaited(_enterLocalMusicDirectly(context, ref)),
          ),
        ),
      );
      return;
    }
    final scanner = ref.read(localLibraryScannerProvider);
    await scanner.addFolder(picked.uri, name: picked.label);
    await ref.read(serversProvider.notifier).enableLocalLibraryMode();
    unawaited(scanner.scanAll());
    if (context.mounted) {
      context.go('/');
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open folder picker: $e')),
      );
    }
  }
}

Future<void> _enterLocalMusicWithIosDocuments(
  BuildContext context,
  WidgetRef ref,
) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final scanner = ref.read(localLibraryScannerProvider);
    await scanner.addFolder(dir.path, name: 'Kikite Documents');
    await ref.read(serversProvider.notifier).enableLocalLibraryMode();
    unawaited(scanner.scanAll());
    if (context.mounted) {
      context.go('/');
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not access Documents folder: $e')),
      );
    }
  }
}

/// Shows an explicit confirmation dialog before saving an incoming
/// `kikite://add-server?...&apiKey=...` deep link. Never silently saves a
/// server without user confirmation.
Future<bool> showConfirmApiKeyServerDialog(
  BuildContext context, {
  required AddServerDeepLink link,
  required Future<void> Function(ServerConfig draft) onConfirmSave,
  VoidCallback? onSuccess,
}) async {
  if (!link.hasApiKey) return false;
  final parsed = Uri.tryParse(link.url);
  final displayName =
      (link.name != null && link.name!.trim().isNotEmpty)
          ? link.name!.trim()
          : ((parsed?.host.isNotEmpty == true) ? parsed!.host : link.url);
  final username = link.username?.trim() ?? '';

  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final c = ctx.colors;
      return AlertDialog(
        backgroundColor: c.elevated,
        title: Row(
          children: [
            Icon(LucideIcons.keyRound, size: 18, color: c.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Sign into $displayName?',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'An external link wants to sign you into this server using an API key:',
                style: TextStyle(color: c.dim, fontSize: 13),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppTokens.spaceSm),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(color: c.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ctx.l10n.onboardingServerUrl.toUpperCase(),
                      style: Theme.of(ctx).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 2),
                    SelectableText(
                      link.url,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (username.isNotEmpty) ...[
                      const SizedBox(height: AppTokens.spaceSm),
                      Text(
                        ctx.l10n.onboardingUsername.toUpperCase(),
                        style: Theme.of(ctx).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        username,
                        style: TextStyle(
                          color: c.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Text(
                'Only continue if you opened this link yourself and trust this server.',
                style: TextStyle(color: c.faint, fontSize: 11.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.l10n.onboardingSignIn),
          ),
        ],
      );
    },
  );

  if (confirmed != true) return false;

  final rng = Random.secure();
  final id = List.generate(12, (_) => rng.nextInt(36).toRadixString(36)).join();
  final draft = ServerConfig(
    id: id,
    name: displayName,
    baseUrl: link.url,
    authMode: AuthMode.apiKey,
    username: username,
    credential: link.apiKey!,
  );

  try {
    await onConfirmSave(draft);
    onSuccess?.call();
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Signed into $displayName')),
      );
    }
    return true;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Sign in failed: ${e.message}')),
      );
    }
    return false;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Sign in failed: $e')),
      );
    }
    return false;
  }
}

/// Multi-server selector & manager screen.
class ServerListScreen extends ConsumerWidget {
  const ServerListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final state = ref.watch(serversProvider);
    final serverLocked = ref.watch(webSettingsProvider.select((w) => w.serverLock));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: Text(l10n.authServers),
        actions: [
          const KikiteLanguageMenuButton(),
          IconButton(
            tooltip: l10n.navSettings,
            onPressed: () => context.push('/settings'),
            icon: const Icon(LucideIcons.settings),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.servers.isEmpty) ...[
                  const Spacer(),
                  Icon(LucideIcons.server, size: 48, color: c.accent),
                  const SizedBox(height: AppTokens.spaceMd),
                  Text(
                    l10n.localeName == 'en'
                        ? 'Connect to a music server'
                        : l10n.onboardingConnectServer,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppTokens.spaceXs),
                  Text(
                    l10n.onboardingSubtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.spaceXl),
                  FilledButton.icon(
                    onPressed: () => context.push('/auth/add'),
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: Text(l10n.authAddServer),
                  ),
                  if (!kIsWeb && !serverLocked) ...[
                    const SizedBox(height: AppTokens.spaceSm),
                    OutlinedButton.icon(
                      key: const Key('server-list-empty-local-folders-button'),
                      onPressed: () => unawaited(
                        _enterLocalMusicWithPickedFolder(context, ref),
                      ),
                      icon: const Icon(LucideIcons.folderOpen, size: 17),
                      label: Text(l10n.onboardingLocalFolders),
                    ),
                  ],
                  const Spacer(),
                ] else ...[
                  Expanded(
                    child: ListView.separated(
                      itemCount: state.servers.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppTokens.spaceSm),
                      itemBuilder: (context, idx) {
                        final s = state.servers[idx];
                        final active = s.id == state.activeServer?.id;
                        return Material(
                          color: c.elevated,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(AppTokens.radiusMd),
                            side: BorderSide(
                              color: active ? c.accentLine : c.line,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: active ? c.accentDim : c.card,
                              child: s.isLocal
                                  ? Icon(
                                      LucideIcons.folderOpen,
                                      size: 18,
                                      color: active ? c.accent : c.dim,
                                    )
                                  : ServerBrandIcon(
                                      isOnzoku: s.isOnzoku,
                                      size: 18,
                                      color: active ? c.accent : c.dim,
                                    ),
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    s.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (s.isLocal) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.accentDim,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'Local',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: c.accent,
                                      ),
                                    ),
                                  ),
                                ] else if (s.isOnzoku) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.accentDim,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      l10n.navOnzoku,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: c.accent,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Text(
                              s.isLocal
                                  ? 'Local folders on this device'
                                  : '${s.baseUrl} · ${s.authMode.label}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.dim, fontSize: 12),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (active)
                                  Icon(
                                    LucideIcons.check,
                                    size: 18,
                                    color: c.accent,
                                  ),
                                if (!serverLocked) ...[
                                  if (s.isLocal)
                                    IconButton(
                                      tooltip: 'Manage local folders',
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints.tightFor(
                                        width: 34,
                                        height: 34,
                                      ),
                                      onPressed: () =>
                                          context.push('/settings'),
                                      icon: Icon(
                                        LucideIcons.settings,
                                        size: 16,
                                        color: c.dim,
                                      ),
                                    )
                                  else
                                    IconButton(
                                      tooltip: l10n.authEditServer,
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints.tightFor(
                                        width: 34,
                                        height: 34,
                                      ),
                                      onPressed: () =>
                                          context.push('/auth/add', extra: s),
                                      icon: Icon(
                                        LucideIcons.pencil,
                                        size: 16,
                                        color: c.dim,
                                      ),
                                    ),
                                  IconButton(
                                    tooltip: s.isLocal
                                        ? 'Remove Local Music profile'
                                        : 'Remove server',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 34,
                                      height: 34,
                                    ),
                                    onPressed: () async {
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: Text(
                                            s.isLocal
                                                ? 'Remove Local Music?'
                                                : 'Remove server?',
                                          ),
                                          content: Text(
                                            s.isLocal
                                                ? 'Remove "${s.name}" from your saved libraries? Your audio files on disk will not be deleted.'
                                                : 'Remove "${s.name}" (${s.baseUrl}) from your saved servers?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(ctx).pop(false),
                                              child: Text(
                                                ctx.l10n.commonCancel,
                                              ),
                                            ),
                                            FilledButton(
                                              style: FilledButton.styleFrom(
                                                backgroundColor: c.err,
                                                foregroundColor: Colors.white,
                                              ),
                                              onPressed: () =>
                                                  Navigator.of(ctx).pop(true),
                                              child: Text(
                                                ctx.l10n.commonRemove,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed == true && context.mounted) {
                                        await ref
                                            .read(serversProvider.notifier)
                                            .removeServer(s.id);
                                      }
                                    },
                                    icon: Icon(
                                      LucideIcons.trash2,
                                      size: 16,
                                      color: c.err,
                                    ),
                                  ),
                                ] else
                                  IconButton(
                                    tooltip: 'Update credentials',
                                    onPressed: () =>
                                        context.push('/auth/add', extra: s),
                                    icon: Icon(
                                      LucideIcons.keyRound,
                                      size: 16,
                                      color: c.dim,
                                    ),
                                  ),
                              ],
                            ),
                            onTap: () async {
                              await ref
                                  .read(serversProvider.notifier)
                                  .switchServer(s.id);
                              if (context.mounted) {
                                context.go('/');
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  if (!serverLocked) ...[
                    if (!kIsWeb && !state.servers.any((s) => s.isLocal)) ...[
                      const SizedBox(height: AppTokens.spaceMd),
                      Material(
                        key: const Key('server-list-local-folders-card'),
                        color: c.elevated,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          side: BorderSide(color: c.line),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: c.accentDim,
                            child: Icon(
                              LucideIcons.folderOpen,
                              size: 18,
                              color: c.accent,
                            ),
                          ),
                          title: Text(l10n.navLocalFoldersMode),
                          subtitle: Text(
                            l10n.onboardingLocalFoldersSubtitle,
                            style: TextStyle(color: c.dim, fontSize: 12),
                          ),
                          trailing: Icon(
                            LucideIcons.chevronRight,
                            size: 16,
                            color: c.faint,
                          ),
                          onTap: () {
                            final hasFolders =
                                ref.read(localLibraryIndexProvider).folderCount >
                                0;
                            if (hasFolders) {
                              unawaited(_enterLocalMusicDirectly(context, ref));
                            } else {
                              unawaited(
                                _enterLocalMusicWithPickedFolder(context, ref),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTokens.spaceMd),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/auth/add'),
                      icon: const Icon(LucideIcons.plus, size: 18),
                      label: Text(l10n.authAddServer),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Zero-server onboarding screen shown automatically on fresh installs instead of an empty blank shell.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l10n = context.l10n;
    final webCfg = ref.watch(webSettingsProvider);
    final serverLocked =
        webCfg.serverLock && webCfg.effectiveServerUrl.isNotEmpty;
    final compact = MediaQuery.sizeOf(context).height < 900;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        toolbarHeight: compact ? 44 : null,
        backgroundColor: c.bg,
        elevation: 0,
        scrolledUnderElevation: 2,
        surfaceTintColor: c.text,
        actions: [
          const KikiteLanguageMenuButton(),
          IconButton(
            tooltip: l10n.navSettings,
            onPressed: () => context.push('/settings'),
            icon: const Icon(LucideIcons.settings, size: 20),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            compact ? 2 : AppTokens.spaceLg,
            AppTokens.spaceLg,
            bottomInset + 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: KikiteLogo(size: compact ? 36 : 56)),
                SizedBox(height: compact ? 6 : AppTokens.spaceMd),
                Text(
                  serverLocked
                      ? 'Sign in to ${webCfg.serverName}'
                      : (l10n.localeName == 'en'
                            ? 'Connect to a music server'
                            : l10n.onboardingConnectServer),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                SizedBox(height: compact ? 2 : 6),
                Text(
                  serverLocked
                      ? 'Enter your credentials to start listening.'
                      : l10n.onboardingSubtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                SizedBox(height: compact ? 10 : AppTokens.spaceXl),
                Material(
                  color: c.elevated,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                    side: BorderSide(color: c.line),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(
                      compact ? 14 : AppTokens.spaceLg,
                    ),
                    child: const _ServerConnectForm(),
                  ),
                ),
                SizedBox(height: compact ? 10 : AppTokens.spaceMd),
                if (!kIsWeb && !serverLocked) ...[
                  OutlinedButton.icon(
                    key: const Key('onboarding-local-folders-button'),
                    onPressed: () => unawaited(
                      _enterLocalMusicWithPickedFolder(context, ref),
                    ),
                    icon: const Icon(LucideIcons.folderOpen, size: 17),
                    label: Text(l10n.onboardingLocalFolders),
                  ),
                  if (defaultTargetPlatform == TargetPlatform.iOS) ...[
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton.icon(
                        key: const Key('onboarding-ios-documents-button'),
                        onPressed: () => unawaited(
                          _enterLocalMusicWithIosDocuments(context, ref),
                        ),
                        icon: Icon(
                          LucideIcons.smartphone,
                          size: 14,
                          color: c.dim,
                        ),
                        label: Text(
                          'Use Kikite Documents Folder',
                          style: TextStyle(fontSize: 12.5, color: c.dim),
                        ),
                      ),
                    ),
                  ],
                  SizedBox(height: compact ? 4 : 6),
                ],
                Center(
                  child: TextButton.icon(
                    key: const Key('onboarding-join-guest-button'),
                    onPressed: () async {
                      final joined = await showGuestListenAlongDialog(context);
                      if (joined && context.mounted) {
                        context.go('/');
                      }
                    },
                    icon: Icon(LucideIcons.headphones, size: 15, color: c.dim),
                    label: Text(
                      l10n.localeName == 'en'
                          ? 'Join a Listen-Along as Guest'
                          : l10n.sessionJoinAsGuestTitle,
                      style: TextStyle(fontSize: 13, color: c.dim),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Add or edit server screen supporting API token (recommended), Token+Salt, and legacy username/password.
class AddServerScreen extends StatelessWidget {
  const AddServerScreen({super.key, this.existing});

  final ServerConfig? existing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final compact = MediaQuery.sizeOf(context).height < 900;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.bg,
        elevation: 0,
        scrolledUnderElevation: 2,
        surfaceTintColor: c.text,
        title: Text(existing == null ? l10n.authAddServer : l10n.authEditServer),
        actions: const [
          KikiteLanguageMenuButton(),
          SizedBox(width: 6),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              compact ? AppTokens.spaceSm : AppTokens.spaceLg,
              AppTokens.spaceLg,
              bottomInset + 32,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ServerConnectForm(existing: existing),
                if (existing == null) ...[
                  const SizedBox(height: AppTokens.spaceMd),
                  Center(
                    child: TextButton.icon(
                      key: const Key('add-server-join-guest-button'),
                      onPressed: () async {
                        final joined = await showGuestListenAlongDialog(
                          context,
                        );
                        if (joined && context.mounted) {
                          context.go('/');
                        }
                      },
                      icon: Icon(
                        LucideIcons.headphones,
                        size: 15,
                        color: c.dim,
                      ),
                      label: Text(
                        l10n.localeName == 'en'
                            ? 'Join a Listen-Along as Guest'
                            : l10n.sessionJoinAsGuestTitle,
                        style: TextStyle(fontSize: 13, color: c.dim),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ServerConnectForm extends ConsumerStatefulWidget {
  const _ServerConnectForm({this.existing});

  final ServerConfig? existing;

  @override
  ConsumerState<_ServerConnectForm> createState() => _ServerConnectFormState();
}

class _HeaderFieldPair {
  _HeaderFieldPair({String key = '', String value = ''})
    : keyCtrl = TextEditingController(text: key),
      valueCtrl = TextEditingController(text: value);

  final TextEditingController keyCtrl;
  final TextEditingController valueCtrl;

  void dispose() {
    keyCtrl.dispose();
    valueCtrl.dispose();
  }
}

class _ServerConnectFormState extends ConsumerState<_ServerConnectForm> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _localUrlCtrl;
  late final TextEditingController _userCtrl;
  late final TextEditingController _credCtrl;
  final List<_HeaderFieldPair> _headerPairs = [];
  late bool _useApiToken;
  late bool _legacyPlaintext;
  late bool _allowSelfSignedCert;
  bool _showAdvancedNetworking = false;
  bool _submitting = false;
  String? _errorText;

  AuthMode get _effectiveAuthMode => _useApiToken
      ? AuthMode.apiKey
      : (_legacyPlaintext ? AuthMode.legacy : AuthMode.token);

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    final webCfg = ref.read(webSettingsProvider);
    _nameCtrl = TextEditingController(
      text: ex?.name ?? (webCfg.serverLock ? webCfg.serverName : ''),
    );
    _urlCtrl = TextEditingController(
      text: webCfg.serverLock
          ? webCfg.effectiveServerUrl
          : (ex?.baseUrl ?? ''),
    );
    _localUrlCtrl = TextEditingController(text: ex?.normalizedLocalUrl ?? '');
    _userCtrl = TextEditingController(
      text: ex?.username ?? (webCfg.serverLock ? webCfg.username : ''),
    );
    _credCtrl = TextEditingController(
      text: ex?.credential ??
          (webCfg.serverLock
              ? (webCfg.apiKey.isNotEmpty ? webCfg.apiKey : webCfg.password)
              : ''),
    );
    final mode = ex?.authMode ??
        (webCfg.serverLock && webCfg.apiKey.isNotEmpty
            ? AuthMode.apiKey
            : AuthMode.token);
    _useApiToken = mode == AuthMode.apiKey;
    _legacyPlaintext = mode == AuthMode.legacy;
    _allowSelfSignedCert = ex?.allowSelfSignedCert ?? false;
    if (ex != null && ex.customHeaders.isNotEmpty) {
      for (final entry in ex.customHeaders.entries) {
        _headerPairs.add(_HeaderFieldPair(key: entry.key, value: entry.value));
      }
    }
    _showAdvancedNetworking =
        (ex?.normalizedLocalUrl != null) ||
        (ex?.customHeaders.isNotEmpty == true) ||
        _allowSelfSignedCert;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _localUrlCtrl.dispose();
    _userCtrl.dispose();
    _credCtrl.dispose();
    for (final pair in _headerPairs) {
      pair.dispose();
    }
    super.dispose();
  }

  Map<String, String> _collectCustomHeaders() {
    final map = <String, String>{};
    for (final pair in _headerPairs) {
      final k = pair.keyCtrl.text.trim();
      if (k.isEmpty) continue;
      map[k] = pair.valueCtrl.text.trim();
    }
    return sanitizeCustomHeaders(map);
  }

  Future<void> _connect() async {
    final name = _nameCtrl.text.trim();
    final url = _urlCtrl.text.trim();
    final localUrl = _localUrlCtrl.text.trim();
    final username = _userCtrl.text.trim();
    final cred = _credCtrl.text;
    final authMode = _effectiveAuthMode;

    if (url.isEmpty || cred.isEmpty) {
      setState(() => _errorText = 'Server URL and credentials are required.');
      return;
    }
    if (authMode != AuthMode.apiKey && username.isEmpty) {
      setState(
        () => _errorText = 'Username is required for ${authMode.label}.',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final id = widget.existing?.id ?? _generateId();
    final host = Uri.tryParse(url)?.host ?? '';
    final draft = ServerConfig(
      id: id,
      name: name.isEmpty ? (host.isNotEmpty ? host : 'Music Server') : name,
      baseUrl: url,
      authMode: authMode,
      username: username,
      credential: cred,
      localUrl: localUrl.isEmpty ? null : localUrl,
      customHeaders: _collectCustomHeaders(),
      allowSelfSignedCert: !kIsWeb && _allowSelfSignedCert,
    );

    try {
      await ref.read(serversProvider.notifier).saveAndConnect(draft);
      if (mounted) {
        context.go('/');
      }
    } on SubsonicException catch (e) {
      if (mounted) setState(() => _errorText = e.toString());
    } catch (e) {
      if (mounted) setState(() => _errorText = 'Connection failed: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  static String _generateId() {
    final rng = Random.secure();
    return List.generate(
      12,
      (_) => rng.nextInt(36).toRadixString(36),
    ).join();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final webCfg = ref.watch(webSettingsProvider);
    final serverLocked = webCfg.serverLock && webCfg.effectiveServerUrl.isNotEmpty;
    final compact = MediaQuery.sizeOf(context).height < 900;
    final fieldGap = compact ? 8.0 : AppTokens.spaceMd;
    final labelGap = compact ? 3.0 : 6.0;
    InputDecoration fieldDecoration(String hint) => InputDecoration(
      hintText: hint,
      isDense: compact,
      contentPadding: compact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
          : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!serverLocked) ...[
          Text('NAME', style: Theme.of(context).textTheme.labelSmall),
          SizedBox(height: labelGap),
          TextField(
            controller: _nameCtrl,
            decoration: fieldDecoration('Onzoku Home'),
          ),
          SizedBox(height: fieldGap),
          Text(
            l10n.localeName == 'en'
                ? 'URL'
                : l10n.onboardingServerUrl.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          SizedBox(height: labelGap),
          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            decoration: fieldDecoration('https://music.example.com'),
          ),
          SizedBox(height: fieldGap),
        ] else ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceMd,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: c.accentLine),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.lock, size: 15, color: c.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        webCfg.serverName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                      Text(
                        webCfg.effectiveServerUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: c.dim),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: fieldGap),
        ],
        Text(
          'AUTHENTICATION',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        SizedBox(height: labelGap),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: compact
              ? SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                )
              : null,
          segments: const [
            ButtonSegment(value: true, label: Text('API Token')),
            ButtonSegment(
              value: false,
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Username & Password', maxLines: 1),
              ),
            ),
          ],
          selected: {_useApiToken},
          onSelectionChanged: (sel) =>
              setState(() => _useApiToken = sel.first),
        ),
        SizedBox(height: compact ? 4 : 8),
        Text(
          _useApiToken
              ? 'Recommended. Create an API key in your server settings; works across all endpoints.'
              : 'Uses OpenSubsonic salted token auth (MD5) unless legacy u/p is enabled below.',
          style: TextStyle(color: c.faint, fontSize: 11.5),
        ),
        SizedBox(height: fieldGap),
        if (!_useApiToken) ...[
          Text(
            l10n.onboardingUsername.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall,
          ),
          SizedBox(height: labelGap),
          TextField(
            controller: _userCtrl,
            autofillHints: const [AutofillHints.username],
            decoration: fieldDecoration('username'),
          ),
          SizedBox(height: fieldGap),
        ],
        Text(
          _useApiToken ? 'API TOKEN' : l10n.onboardingPassword.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall,
        ),
        SizedBox(height: labelGap),
        TextField(
          controller: _credCtrl,
          obscureText: true,
          autofillHints: _useApiToken ? null : const [AutofillHints.password],
          decoration: fieldDecoration(
            _useApiToken ? 'Paste API key' : '••••••••',
          ),
          onSubmitted: (_) => _submitting ? null : _connect(),
        ),
        if (!_useApiToken) ...[
          SizedBox(height: compact ? 2 : AppTokens.spaceSm),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
            visualDensity: compact ? VisualDensity.compact : null,
            title: Text(
              'Legacy u/p auth',
              style: TextStyle(color: c.text, fontSize: 12.5),
            ),
            subtitle: Text(
              'Only for older Subsonic servers without token support',
              style: TextStyle(color: c.faint, fontSize: 11),
            ),
            value: _legacyPlaintext,
            onChanged: (v) => setState(() => _legacyPlaintext = v),
          ),
        ],
        if (_errorText != null) ...[
          SizedBox(height: fieldGap),
          Container(
            padding: const EdgeInsets.all(AppTokens.spaceMd),
            decoration: BoxDecoration(
              color: c.warn.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              border: Border.all(color: c.warn.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.triangleAlert, size: 16, color: c.warn),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _errorText!,
                    style: TextStyle(color: c.warn, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: compact ? 10 : AppTokens.spaceXl),
        FilledButton(
          onPressed: _submitting ? null : _connect,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.commonConnect),
        ),
        if (!serverLocked) ...[
          SizedBox(height: compact ? 6 : AppTokens.spaceSm),
          InkWell(
            key: const Key('server-advanced-networking-toggle'),
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            onTap: () => setState(
              () => _showAdvancedNetworking = !_showAdvancedNetworking,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    _showAdvancedNetworking
                        ? LucideIcons.chevronDown
                        : LucideIcons.chevronRight,
                    size: 15,
                    color: c.accent,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Advanced networking',
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'LAN failover, custom headers, self-signed TLS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.faint, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_showAdvancedNetworking) ...[
            SizedBox(height: compact ? 6 : AppTokens.spaceSm),
            Container(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'LOCAL LAN URL (OPTIONAL)',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  SizedBox(height: labelGap),
                  TextField(
                    key: const Key('server-local-url-field'),
                    controller: _localUrlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: fieldDecoration('http://192.168.1.50:4100'),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Used automatically when reachable on your local network; fails back to the primary URL otherwise.',
                    style: TextStyle(color: c.faint, fontSize: 11),
                  ),
                  SizedBox(height: fieldGap),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'CUSTOM HTTP HEADERS',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('server-add-header-btn'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                        ),
                        onPressed: () => setState(
                          () => _headerPairs.add(_HeaderFieldPair()),
                        ),
                        icon: const Icon(LucideIcons.plus, size: 13),
                        label: const Text(
                          'Add header',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  if (_headerPairs.isEmpty)
                    Text(
                      'Optional proxy auth headers such as CF-Access-Client-Id and CF-Access-Client-Secret.',
                      style: TextStyle(color: c.faint, fontSize: 11),
                    )
                  else
                    for (var i = 0; i < _headerPairs.length; i++) ...[
                      if (i > 0) const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: TextField(
                              key: Key('server-header-key-$i'),
                              controller: _headerPairs[i].keyCtrl,
                              decoration: fieldDecoration('Header name'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 6,
                            child: TextField(
                              key: Key('server-header-val-$i'),
                              controller: _headerPairs[i].valueCtrl,
                              decoration: fieldDecoration('Value'),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove header',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              setState(() {
                                final removed = _headerPairs.removeAt(i);
                                removed.dispose();
                              });
                            },
                            icon: Icon(
                              LucideIcons.x,
                              size: 15,
                              color: c.dim,
                            ),
                          ),
                        ],
                      ),
                    ],
                  if (!kIsWeb) ...[
                    SizedBox(height: fieldGap),
                    SwitchListTile.adaptive(
                      key: const Key('server-self-signed-toggle'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      visualDensity: compact ? VisualDensity.compact : null,
                      title: Text(
                        'Trust self-signed TLS certificate',
                        style: TextStyle(color: c.text, fontSize: 12.5),
                      ),
                      subtitle: Text(
                        'Security note: Only bypasses CA verification for this server\'s configured hostname(s). Enable only for trusted self-hosted servers.',
                        style: TextStyle(color: c.warn, fontSize: 11),
                      ),
                      value: _allowSelfSignedCert,
                      onChanged: (v) =>
                          setState(() => _allowSelfSignedCert = v),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}
