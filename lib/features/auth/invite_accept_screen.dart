import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';

/// Public screen for redeeming a one-time Onzoku invite or password-reset link
/// (`/invite/:token?server=...`).
class InviteAcceptScreen extends ConsumerStatefulWidget {
  const InviteAcceptScreen({
    super.key,
    required this.token,
    this.serverUrl,
  });

  final String token;
  final String? serverUrl;

  @override
  ConsumerState<InviteAcceptScreen> createState() => _InviteAcceptScreenState();
}

class _InviteAcceptScreenState extends ConsumerState<InviteAcceptScreen> {
  final TextEditingController _serverCtrl = TextEditingController();
  final TextEditingController _userCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();

  bool _loading = true;
  bool _submitting = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;
  String? _loadError;
  bool _missingServerUrl = false;
  String? _submitError;
  OnzokuInviteInfo? _info;
  String _effectiveServerUrl = '';

  @override
  void initState() {
    super.initState();
    _effectiveServerUrl = _resolveInitialServerUrl();
    _serverCtrl.text = _effectiveServerUrl;
    unawaited(_loadInviteInfo());
  }

  @override
  void didUpdateWidget(covariant InviteAcceptScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token ||
        oldWidget.serverUrl != widget.serverUrl) {
      _effectiveServerUrl = _resolveInitialServerUrl();
      _serverCtrl.text = _effectiveServerUrl;
      unawaited(_loadInviteInfo());
    }
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    _userCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  String _resolveInitialServerUrl() {
    final webCfg = ref.read(webSettingsProvider);
    if (webCfg.serverLock) {
      return normalizeServerUrl(webCfg.effectiveServerUrl);
    }
    final param = widget.serverUrl?.trim() ?? '';
    if (param.isNotEmpty) return normalizeServerUrl(param);
    if (kIsWeb) {
      final origin = Uri.base.origin;
      if (origin.startsWith('http://') || origin.startsWith('https://')) {
        return normalizeServerUrl(origin);
      }
    }
    final webDefault = webCfg.effectiveServerUrl.trim();
    if (webDefault.isNotEmpty) return normalizeServerUrl(webDefault);
    return '';
  }

  Future<void> _loadInviteInfo({String? overrideServer}) async {
    final webCfg = ref.read(webSettingsProvider);
    final targetServer = webCfg.serverLock
        ? normalizeServerUrl(webCfg.effectiveServerUrl)
        : normalizeServerUrl(overrideServer ?? _effectiveServerUrl);
    if (targetServer.isEmpty) {
      setState(() {
        _loading = false;
        _info = null;
        _loadError = null;
        _missingServerUrl = true;
      });
      return;
    }

    setState(() {
      _effectiveServerUrl = targetServer;
      _loading = true;
      _loadError = null;
      _missingServerUrl = false;
      _submitError = null;
    });

    try {
      final info = await SubsonicClient.fetchOnzokuInviteInfo(
        targetServer,
        widget.token,
      );
      if (!mounted) return;
      _userCtrl.text = info.username;
      _emailCtrl.text = info.email;
      setState(() {
        _info = info;
        _loading = false;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _info = null;
        _loading = false;
        _loadError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _info = null;
        _loading = false;
        _loadError = context.l10n.miscInviteLoadError('$e');
      });
    }
  }

  Future<void> _submit() async {
    final l10n = context.l10n;
    final info = _info;
    if (info == null) return;
    final newUsername = _userCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;
    final confirm = _confirmCtrl.text;

    if (newUsername.isEmpty) {
      setState(() => _submitError = l10n.miscInviteUsernameEmpty);
      return;
    }
    if (password.isEmpty) {
      setState(() => _submitError = l10n.miscInviteEnterNewPassword);
      return;
    }
    if (password != confirm) {
      setState(() => _submitError = l10n.miscInvitePasswordsMismatch);
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final webCfg = ref.read(webSettingsProvider);
      final targetServerUrl = webCfg.serverLock
          ? normalizeServerUrl(webCfg.effectiveServerUrl)
          : _effectiveServerUrl;
      final account = await SubsonicClient.acceptOnzokuInvite(
        targetServerUrl,
        token: widget.token,
        password: password,
        newUsername: newUsername != info.username ? newUsername : null,
        email: email != info.email ? email : null,
      );
      if (!mounted) return;

      final finalUsername = account.username.isNotEmpty
          ? account.username
          : newUsername;
      final normalizedUrl = normalizeServerUrl(targetServerUrl);
      final existingServers = ref.read(serversProvider).servers;
      ServerConfig? existingMatch;
      for (final s in existingServers) {
        if (normalizeServerUrl(s.baseUrl) == normalizedUrl) {
          existingMatch = s;
          break;
        }
      }

      final uri = Uri.tryParse(normalizedUrl);
      final defaultName = info.serverName.isNotEmpty
          ? info.serverName
          : (uri?.host.isNotEmpty == true ? uri!.host : 'Onzoku');
      final draft = existingMatch != null
          ? existingMatch.copyWith(
              baseUrl: normalizedUrl,
              authMode: AuthMode.token,
              username: finalUsername,
              credential: password,
            )
          : ServerConfig(
              id: _generateId(),
              name: defaultName,
              baseUrl: normalizedUrl,
              authMode: AuthMode.token,
              username: finalUsername,
              credential: password,
            );

      await ref.read(serversProvider.notifier).saveAndConnect(draft);
      if (!mounted) return;
      context.go('/');
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitError = l10n.miscInviteSetupFailed('$e'));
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
    final info = _info;
    final isReset = info?.isReset == true;
    final isServerLocked = ref.watch(webSettingsProvider).serverLock;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppTokens.spaceLg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                padding: const EdgeInsets.all(AppTokens.spaceXl),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                  border: Border.all(color: c.line),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.accentDim,
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                          ),
                          child: Icon(
                            isReset ? LucideIcons.keyRound : LucideIcons.userCheck,
                            size: 20,
                            color: c.accent,
                          ),
                        ),
                        const SizedBox(width: AppTokens.spaceMd),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _loading
                                    ? l10n.miscInviteChecking
                                    : (info == null
                                          ? l10n.miscInviteUnavailable
                                          : (isReset
                                                ? l10n.miscInviteResetPasswordTitle
                                                : l10n.miscInviteSetupAccountTitle)),
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      color: c.text,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              if (_effectiveServerUrl.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  info != null && info.serverName.isNotEmpty
                                      ? '${info.serverName} · $_effectiveServerUrl'
                                      : _effectiveServerUrl,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: c.dim, fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.spaceLg),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (info == null) ...[
                      Container(
                        padding: const EdgeInsets.all(AppTokens.spaceMd),
                        decoration: BoxDecoration(
                          color: c.err.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          border: Border.all(
                            color: c.err.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          _missingServerUrl
                              ? l10n.miscInviteServerUrlMissing
                              : (_loadError ?? l10n.miscInviteInvalidDefault),
                          style: TextStyle(color: c.err, fontSize: 13),
                        ),
                      ),
                      if (_effectiveServerUrl.isEmpty && !isServerLocked) ...[
                        const SizedBox(height: AppTokens.spaceMd),
                        TextField(
                          controller: _serverCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: l10n.onboardingServerUrl,
                            hintText: 'https://music.example.com',
                          ),
                        ),
                        const SizedBox(height: AppTokens.spaceMd),
                        FilledButton(
                          onPressed: () => _loadInviteInfo(
                            overrideServer: _serverCtrl.text.trim(),
                          ),
                          child: Text(l10n.commonContinue),
                        ),
                      ] else ...[
                        const SizedBox(height: AppTokens.spaceMd),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => _loadInviteInfo(),
                              child: Text(l10n.commonRetry),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () => context.go('/'),
                              child: Text(l10n.miscGoToKikite),
                            ),
                          ],
                        ),
                      ],
                    ] else ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.spaceMd,
                          vertical: AppTokens.spaceSm,
                        ),
                        decoration: BoxDecoration(
                          color: c.elevated,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          border: Border.all(color: c.line),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.user, size: 15, color: c.accent),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isReset
                                    ? l10n.miscInvitePasswordResetFor(
                                        info.username,
                                      )
                                    : l10n.miscInviteAssignedAccount(
                                        info.username,
                                      ),
                                style: TextStyle(
                                  color: c.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceMd),
                      TextField(
                        controller: _userCtrl,
                        enabled: !_submitting,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: l10n.onboardingUsername,
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      TextField(
                        controller: _emailCtrl,
                        enabled: !_submitting,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: l10n.miscEmailOptional,
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      TextField(
                        controller: _passCtrl,
                        enabled: !_submitting,
                        obscureText: _obscurePass,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: l10n.miscNewPassword,
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscurePass = !_obscurePass),
                            icon: Icon(
                              _obscurePass
                                  ? LucideIcons.eye
                                  : LucideIcons.eyeOff,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTokens.spaceSm),
                      TextField(
                        controller: _confirmCtrl,
                        enabled: !_submitting,
                        obscureText: _obscureConfirm,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          if (!_submitting) unawaited(_submit());
                        },
                        decoration: InputDecoration(
                          labelText: l10n.miscConfirmPassword,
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
                      if (_submitError != null) ...[
                        const SizedBox(height: AppTokens.spaceMd),
                        Text(
                          _submitError!,
                          style: TextStyle(color: c.err, fontSize: 12.5),
                        ),
                      ],
                      const SizedBox(height: AppTokens.spaceLg),
                      FilledButton(
                        onPressed: _submitting ? null : () => unawaited(_submit()),
                        child: _submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                isReset
                                    ? l10n.miscResetPasswordAndSignIn
                                    : l10n.miscCompleteSetupAndSignIn,
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
