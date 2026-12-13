import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';

/// Multi-server selector & manager screen.
class ServerListScreen extends ConsumerWidget {
  const ServerListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(serversProvider);
    final serverLocked = ref.watch(webSettingsProvider.select((w) => w.serverLock));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: const Text('Servers'),
        actions: [
          IconButton(
            tooltip: 'Settings',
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
                    'Connect to a music server',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppTokens.spaceXs),
                  Text(
                    'Works with Onzoku or any OpenSubsonic-compatible server.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppTokens.spaceXl),
                  FilledButton.icon(
                    onPressed: () => context.push('/auth/add'),
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: const Text('Add server'),
                  ),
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
                              child: ServerBrandIcon(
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
                                if (s.isOnzoku) ...[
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
                                      'Onzoku',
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
                              '${s.baseUrl} · ${s.authMode.label}',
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
                                  IconButton(
                                    tooltip: 'Edit server',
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
                                    tooltip: 'Remove server',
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
                                          title: const Text('Remove server?'),
                                          content: Text(
                                            'Remove "${s.name}" (${s.baseUrl}) from your saved servers?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.of(ctx).pop(false),
                                              child: const Text('Cancel'),
                                            ),
                                            FilledButton(
                                              style: FilledButton.styleFrom(
                                                backgroundColor: c.err,
                                                foregroundColor: Colors.white,
                                              ),
                                              onPressed: () =>
                                                  Navigator.of(ctx).pop(true),
                                              child: const Text('Remove'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed == true) {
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
                    const SizedBox(height: AppTokens.spaceMd),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/auth/add'),
                      icon: const Icon(LucideIcons.plus, size: 18),
                      label: const Text('Add server'),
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
    final webCfg = ref.watch(webSettingsProvider);
    final serverLocked =
        webCfg.serverLock && webCfg.effectiveServerUrl.isNotEmpty;
    final compact = MediaQuery.sizeOf(context).height < 860;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(LucideIcons.settings, size: 20),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            compact ? AppTokens.spaceSm : AppTokens.spaceLg,
            AppTokens.spaceLg,
            bottomInset + 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: KikiteLogo(size: compact ? 44 : 56)),
                SizedBox(height: compact ? AppTokens.spaceSm : AppTokens.spaceMd),
                Text(
                  serverLocked
                      ? 'Sign in to ${webCfg.serverName}'
                      : 'Connect to a music server',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                SizedBox(height: compact ? 4 : 6),
                Text(
                  serverLocked
                      ? 'Enter your credentials to start listening.'
                      : 'Add Onzoku or any OpenSubsonic-compatible server to start browsing.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                SizedBox(height: compact ? AppTokens.spaceMd : AppTokens.spaceXl),
                Material(
                  color: c.elevated,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                    side: BorderSide(color: c.line),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(
                      compact ? AppTokens.spaceMd : AppTokens.spaceLg,
                    ),
                    child: const _ServerConnectForm(),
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
    final compact = MediaQuery.sizeOf(context).height < 860;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        title: Text(existing == null ? 'Add server' : 'Edit server'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              compact ? AppTokens.spaceMd : AppTokens.spaceLg,
              AppTokens.spaceLg,
              bottomInset + 24,
            ),
            child: _ServerConnectForm(existing: existing),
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

class _ServerConnectFormState extends ConsumerState<_ServerConnectForm> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _userCtrl;
  late final TextEditingController _credCtrl;
  late bool _useApiToken;
  late bool _legacyPlaintext;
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
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _credCtrl.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final name = _nameCtrl.text.trim();
    final url = _urlCtrl.text.trim();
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
    final draft = ServerConfig(
      id: id,
      name: name.isEmpty ? Uri.tryParse(url)?.host ?? 'Music Server' : name,
      baseUrl: url,
      authMode: authMode,
      username: username,
      credential: cred,
    );

    try {
      await ref.read(serversProvider.notifier).saveAndConnect(draft);
      if (mounted) {
        context.go('/');
      }
    } on SubsonicException catch (e) {
      setState(() => _errorText = e.toString());
    } catch (e) {
      setState(() => _errorText = 'Connection failed: $e');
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
    final webCfg = ref.watch(webSettingsProvider);
    final serverLocked = webCfg.serverLock && webCfg.effectiveServerUrl.isNotEmpty;
    final compact = MediaQuery.sizeOf(context).height < 860;
    final fieldGap = compact ? 10.0 : AppTokens.spaceMd;
    final labelGap = compact ? 4.0 : 6.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!serverLocked) ...[
          Text('NAME', style: Theme.of(context).textTheme.labelSmall),
          SizedBox(height: labelGap),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(hintText: 'Onzoku Home'),
          ),
          SizedBox(height: fieldGap),
          Text('URL', style: Theme.of(context).textTheme.labelSmall),
          SizedBox(height: labelGap),
          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: 'https://music.example.com',
            ),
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
        SizedBox(height: compact ? 6 : 8),
        Text(
          _useApiToken
              ? 'Recommended. Create an API key in your server settings; works across all endpoints.'
              : 'Uses OpenSubsonic salted token auth (MD5) unless legacy u/p is enabled below.',
          style: TextStyle(color: c.faint, fontSize: 11.5),
        ),
        SizedBox(height: fieldGap),
        if (!_useApiToken) ...[
          Text(
            'USERNAME',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          SizedBox(height: labelGap),
          TextField(
            controller: _userCtrl,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(hintText: 'username'),
          ),
          SizedBox(height: fieldGap),
        ],
        Text(
          _useApiToken ? 'API TOKEN' : 'PASSWORD',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        SizedBox(height: labelGap),
        TextField(
          controller: _credCtrl,
          obscureText: true,
          autofillHints: _useApiToken ? null : const [AutofillHints.password],
          decoration: InputDecoration(
            hintText: _useApiToken ? 'Paste API key' : '••••••••',
          ),
          onSubmitted: (_) => _submitting ? null : _connect(),
        ),
        if (!_useApiToken) ...[
          SizedBox(height: compact ? 4 : AppTokens.spaceSm),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            dense: true,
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
        SizedBox(height: compact ? AppTokens.spaceMd : AppTokens.spaceXl),
        FilledButton(
          onPressed: _submitting ? null : _connect,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Connect'),
        ),
      ],
    );
  }
}
