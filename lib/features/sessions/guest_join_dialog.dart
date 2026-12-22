import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/routing/deep_link.dart';
import '../../core/sessions/shared_session_controller.dart';
import '../../core/sessions/shared_session_models.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';

/// Resolves the best default display name for Temporary Guest Listen-Along Mode:
/// 1. Last used guest display name
/// 2. Active server username (if any)
/// 3. Configured session device name / OS device name
String resolveDefaultGuestDisplayName({
  required SettingsState settings,
  required ServerConfig? activeServer,
}) {
  final lastGuest = settings.guestDisplayName.trim();
  if (lastGuest.isNotEmpty) return lastGuest;
  final username = activeServer?.username.trim() ?? '';
  if (username.isNotEmpty) return username;
  final devName = settings.sessionDeviceName.trim();
  if (devName.isNotEmpty) return devName;
  return defaultSessionDeviceName();
}

/// Strategy selected by [resolveSessionJoinStrategy] for joining a Listen-Along
/// session with `(code, serverUrl)`.
enum SessionJoinMode {
  /// Join directly using an authenticated saved Onzoku server matching [serverUrl]
  /// (or the active Onzoku server when [serverUrl] is omitted).
  authenticatedDirect,

  /// Join via the active Onzoku server's federation bridge to [remoteServerUrl].
  federated,

  /// Join via Temporary Guest Listen-Along Mode (`guestToken`, in-memory only).
  temporaryGuest,
}

@immutable
class SessionJoinResolution {
  const SessionJoinResolution({
    required this.mode,
    this.matchedServerId,
    this.remoteServerUrl,
  });

  final SessionJoinMode mode;
  final String? matchedServerId;
  final String? remoteServerUrl;
}

/// Evaluates the exact Listen-Along join fallback decision tree:
/// 1. Saved Onzoku server matching [serverUrl] -> [SessionJoinMode.authenticatedDirect]
/// 2. Saved Onzoku server on a different host with federation enabled -> [SessionJoinMode.federated]
/// 3. No Onzoku server configured OR active Onzoku server does not have federation enabled
///    -> [SessionJoinMode.temporaryGuest]
SessionJoinResolution resolveSessionJoinStrategy({
  required List<ServerConfig> savedServers,
  required ServerConfig? activeServer,
  required String? serverUrl,
}) {
  final rawServer = serverUrl?.trim() ?? '';
  final normalizedTarget =
      rawServer.isEmpty ? '' : normalizeServerUrl(rawServer);

  if (normalizedTarget.isNotEmpty) {
    // 1. Saved Onzoku server matching <url> -> authenticated direct join.
    for (final s in savedServers) {
      if (s.supportsSharedSessions &&
          normalizeServerUrl(s.baseUrl) == normalizedTarget) {
        return SessionJoinResolution(
          mode: SessionJoinMode.authenticatedDirect,
          matchedServerId: s.id,
        );
      }
    }
    // 2. Saved Onzoku server on a different host with federation enabled -> federated join.
    if (activeServer != null &&
        activeServer.supportsSharedSessions &&
        activeServer.supportsFederatedSessions) {
      return SessionJoinResolution(
        mode: SessionJoinMode.federated,
        remoteServerUrl: normalizedTarget,
      );
    }
    // 3. No Onzoku server configured OR active Onzoku server lacks federation -> temporary guest.
    return SessionJoinResolution(
      mode: SessionJoinMode.temporaryGuest,
      remoteServerUrl: normalizedTarget,
    );
  }

  // No server URL provided: use active Onzoku server if available, else guest prompt.
  if (activeServer != null && activeServer.supportsSharedSessions) {
    return SessionJoinResolution(
      mode: SessionJoinMode.authenticatedDirect,
      matchedServerId: activeServer.id,
    );
  }
  return const SessionJoinResolution(mode: SessionJoinMode.temporaryGuest);
}

/// Executes the full Listen-Along join flow (direct -> federated -> temporary guest)
/// for a deep link or manual remote join.
///
/// Returns `true` when the session was joined successfully.
Future<bool> executeListenAlongJoin({
  required BuildContext? Function() getContext,
  required WidgetRef? widgetRef,
  required Ref? providerRef,
  required String code,
  String? serverUrl,
  VoidCallback? onJoinedNavigate,
}) async {
  bool isStillMounted() {
    if (widgetRef != null) return widgetRef.context.mounted;
    return providerRef!.mounted;
  }

  final srvState = widgetRef != null
      ? widgetRef.read(serversProvider)
      : providerRef!.read(serversProvider);
  final resolution = resolveSessionJoinStrategy(
    savedServers: srvState.servers,
    activeServer: srvState.activeServer,
    serverUrl: serverUrl,
  );

  switch (resolution.mode) {
    case SessionJoinMode.authenticatedDirect:
      if (resolution.matchedServerId != null &&
          resolution.matchedServerId != srvState.activeServer?.id) {
        final notifier = widgetRef != null
            ? widgetRef.read(serversProvider.notifier)
            : providerRef!.read(serversProvider.notifier);
        await notifier.switchServer(resolution.matchedServerId!);
      }
      if (!isStillMounted()) return false;
      onJoinedNavigate?.call();
      final ctrl = widgetRef != null
          ? widgetRef.read(sharedSessionControllerProvider)
          : providerRef!.read(sharedSessionControllerProvider);
      final ok = await ctrl.joinByCode(code);
      if (!isStillMounted()) return ok;
      final err = widgetRef != null
          ? widgetRef.read(sharedSessionProvider).lastError
          : providerRef!.read(sharedSessionProvider).lastError;
      _showJoinFeedback(
        getContext(),
        ok: ok,
        code: code,
        error: err,
      );
      return ok;

    case SessionJoinMode.federated:
      onJoinedNavigate?.call();
      final ctrl = widgetRef != null
          ? widgetRef.read(sharedSessionControllerProvider)
          : providerRef!.read(sharedSessionControllerProvider);
      final ok = await ctrl.joinByCode(
        code,
        remoteServer: resolution.remoteServerUrl,
      );
      if (!isStillMounted()) return ok;
      final err = widgetRef != null
          ? widgetRef.read(sharedSessionProvider).lastError
          : providerRef!.read(sharedSessionProvider).lastError;
      _showJoinFeedback(
        getContext(),
        ok: ok,
        code: code,
        error: err,
      );
      return ok;

    case SessionJoinMode.temporaryGuest:
      final ctx = getContext();
      if (ctx == null || !ctx.mounted) return false;
      final joined = await showGuestListenAlongDialog(
        ctx,
        initialServerUrl: resolution.remoteServerUrl ?? serverUrl,
        initialCode: code,
      );
      if (joined) {
        onJoinedNavigate?.call();
      }
      return joined;
  }
}

void _showJoinFeedback(
  BuildContext? ctx, {
  required bool ok,
  required String code,
  String? error,
}) {
  if (ctx == null || !ctx.mounted) return;
  final l10n = ctx.l10n;
  ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
    SnackBar(
      content: Text(
        ok
            ? l10n.miscSessionJoinedCode(code)
            : (error ?? l10n.miscSessionCouldNotJoinCode(code)),
      ),
    ),
  );
}

/// Shows either:
/// - A 1-tap Guest Display Name prompt when both [initialServerUrl] and [initialCode]
///   are already known (e.g. from a `kikite://session/<CODE>?server=<url>` deep link), or
/// - A full Guest Listen-Along dialog asking for Server URL, Join Code, and Display Name
///   (e.g. from Onboarding, Add Server, or Sessions Sheet).
///
/// Returns `true` if the guest session was joined successfully.
Future<bool> showGuestListenAlongDialog(
  BuildContext context, {
  String? initialServerUrl,
  String? initialCode,
}) async {
  final result = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (_) => _GuestListenAlongDialog(
      initialServerUrl: initialServerUrl,
      initialCode: initialCode,
    ),
  );
  return result == true;
}

class _GuestListenAlongDialog extends ConsumerStatefulWidget {
  const _GuestListenAlongDialog({
    this.initialServerUrl,
    this.initialCode,
  });

  final String? initialServerUrl;
  final String? initialCode;

  @override
  ConsumerState<_GuestListenAlongDialog> createState() =>
      _GuestListenAlongDialogState();
}

class _GuestListenAlongDialogState
    extends ConsumerState<_GuestListenAlongDialog> {
  late final TextEditingController _serverCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  bool _submitting = false;
  String? _error;

  bool get _isOneTapMode =>
      (widget.initialServerUrl?.trim().isNotEmpty ?? false) &&
      (widget.initialCode?.trim().isNotEmpty ?? false);

  @override
  void initState() {
    super.initState();
    _serverCtrl = TextEditingController(
      text: widget.initialServerUrl?.trim() ?? '',
    );
    _codeCtrl = TextEditingController(
      text: (widget.initialCode ?? '').trim().toUpperCase(),
    );
    final defaultName = resolveDefaultGuestDisplayName(
      settings: ref.read(settingsProvider),
      activeServer: ref.read(activeServerProvider),
    );
    _nameCtrl = TextEditingController(text: defaultName);
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _maybeParsePastedInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme) {
      final action = parseDeepLinkUri(uri);
      if (action is JoinSessionDeepLink) {
        _codeCtrl.text = action.code;
        if (action.server != null && action.server!.isNotEmpty) {
          _serverCtrl.text = action.server!;
        }
        return;
      }
    }
    if (trimmed.contains('@')) {
      final parsed = parseJoinCodeInput(trimmed);
      if (parsed.code.isNotEmpty) {
        _codeCtrl.text = parsed.code;
      }
      if (parsed.remoteServer != null && parsed.remoteServer!.isNotEmpty) {
        _serverCtrl.text = parsed.remoteServer!;
      }
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final l10n = context.l10n;
    _maybeParsePastedInput(_codeCtrl.text);
    final serverUrl = _serverCtrl.text.trim();
    final code = _codeCtrl.text.trim().toUpperCase();
    final displayName = _nameCtrl.text.trim();

    if (serverUrl.isEmpty) {
      setState(() => _error = l10n.miscGuestEnterServerUrl);
      return;
    }
    if (code.isEmpty) {
      setState(() => _error = l10n.miscGuestEnterJoinCode);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    AppHaptics.medium();

    if (displayName.isNotEmpty) {
      unawaited(
        ref.read(settingsProvider.notifier).setGuestDisplayName(displayName),
      );
    }

    final ok = await ref.read(sharedSessionControllerProvider).joinGuestSession(
      serverUrl: serverUrl,
      joinCode: code,
      displayName: displayName,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = false;
      _error =
          ref.read(sharedSessionProvider).lastError ??
          l10n.miscGuestCouldNotJoin;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final parsedHost = () {
      final raw = _serverCtrl.text.trim();
      final uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
      if (uri != null && uri.host.isNotEmpty) {
        return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
      }
      return raw;
    }();

    return AlertDialog(
      backgroundColor: c.elevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        side: BorderSide(color: c.line),
      ),
      title: Row(
        children: [
          Icon(LucideIcons.headphones, size: 18, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.sessionJoinAsGuestTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isOneTapMode) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                    border: Border.all(color: c.line),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.globe, size: 15, color: c.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          parsedHost,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusSm,
                          ),
                        ),
                        child: Text(
                          _codeCtrl.text.trim().toUpperCase(),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.5,
                            color: c.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
              ] else ...[
                TextField(
                  key: const Key('guest-join-server-url-field'),
                  controller: _serverCtrl,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.onboardingServerUrl,
                    hintText: 'https://music.example.com',
                    isDense: true,
                  ),
                  onChanged: (v) {
                    if (v.contains('/session/') || v.startsWith('kikite://')) {
                      _maybeParsePastedInput(v);
                    }
                  },
                ),
                const SizedBox(height: AppTokens.spaceSm),
                TextField(
                  key: const Key('guest-join-code-field'),
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.sessionJoinCode,
                    hintText: 'K7M9P2',
                    isDense: true,
                  ),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                  onChanged: (v) {
                    if (v.contains('@') || v.contains('://')) {
                      _maybeParsePastedInput(v);
                    }
                  },
                ),
                const SizedBox(height: AppTokens.spaceSm),
              ],
              TextField(
                key: const Key('guest-join-display-name-field'),
                controller: _nameCtrl,
                autofocus: _isOneTapMode,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.sessionDisplayName,
                  hintText: l10n.miscGuestDisplayNameHint,
                  isDense: true,
                ),
                onSubmitted: (_) => unawaited(_submit()),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Text(
                l10n.sessionGuestNotice,
                style: TextStyle(fontSize: 12, color: c.dim),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppTokens.spaceSm),
                Text(
                  _error!,
                  style: TextStyle(fontSize: 12.5, color: c.err),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          key: const Key('guest-join-submit-button'),
          onPressed: _submitting ? null : () => unawaited(_submit()),
          child: _submitting
              ? const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.sessionJoinAsGuestAction),
        ),
      ],
    );
  }
}
