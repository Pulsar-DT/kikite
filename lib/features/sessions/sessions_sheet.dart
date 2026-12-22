import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/routing/deep_link.dart';
import '../../core/sessions/shared_session_controller.dart';
import '../../core/sessions/shared_session_models.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../player/airplay_route_picker.dart';
import '../player/cast_sheet.dart';
import '../settings/qr_code_widget.dart';
import 'guest_join_dialog.dart';

/// Resolves an opaque, high-contrast [ThemeData] for the Listening Sessions
/// modal so opening it from a transparent/ambient modular workspace or
/// tile-themed context never inherits a translucent `AppColors.elevated` or
/// `AppColors.card` surface.
ThemeData _resolveSessionsModalTheme(BuildContext context) {
  final rootContext =
      Navigator.maybeOf(context, rootNavigator: true)?.context ?? context;
  final baseTheme = Theme.of(rootContext);
  final baseColors = baseTheme.extension<AppColors>() ?? context.colors;
  final fallbackSurface = baseColors.isLight
      ? const Color(0xFFF6F6FA)
      : const Color(0xFF17181E);
  final fallbackCard = baseColors.isLight
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF1F2028);

  Color opaqueColor(Color color, Color fallback) {
    if (color.a >= 0.99) return color;
    if (color.a <= 0.01) return fallback;
    return Color.alphaBlend(color, fallback).withValues(alpha: 1.0);
  }

  final opaqueElevated = opaqueColor(baseColors.elevated, fallbackSurface);
  final opaqueCard = opaqueColor(baseColors.card, fallbackCard);
  final opaqueBg = opaqueColor(baseColors.bg, fallbackSurface);
  final opaqueLine = baseColors.line.a < 0.12
      ? (baseColors.isLight ? Colors.black : Colors.white).withValues(
          alpha: 0.14,
        )
      : baseColors.line;

  final modalColors = baseColors.copyWith(
    bg: opaqueBg,
    elevated: opaqueElevated,
    card: opaqueCard,
    line: opaqueLine,
  );
  return baseTheme.copyWith(extensions: [modalColors]);
}

/// Opens the Listening Sessions modal dialog (desktop/wide) or bottom sheet (mobile).
Future<void> showSessionsSheet(BuildContext context, WidgetRef ref) {
  final isWide = MediaQuery.sizeOf(context).width >= AppLayoutClass.compactMax;
  final modalTheme = _resolveSessionsModalTheme(context);
  final modalColors = modalTheme.extension<AppColors>()!;
  if (isWide) {
    return showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => Theme(
        data: modalTheme,
        child: Dialog(
          backgroundColor: modalColors.elevated,
          surfaceTintColor: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusXl),
            side: BorderSide(color: modalColors.line),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 620),
            child: const _SessionsSheetBody(isDialog: true),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: modalColors.elevated,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTokens.radiusXl),
      ),
    ),
    builder: (ctx) => Theme(
      data: modalTheme,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: const SafeArea(child: _SessionsSheetBody(isDialog: false)),
      ),
    ),
  );
}

/// Subtle strip attached above the mini-player / desktop player bar.
/// Completely hidden during normal solo listening.
class SessionStatusStrip extends ConsumerWidget {
  const SessionStatusStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sharedSessionProvider);
    if ((!s.supported && !s.isGuestSession) || !s.shouldShowStatusStrip) {
      return const SizedBox.shrink();
    }
    final c = context.colors;
    final l10n = context.l10n;
    final ctrl = ref.read(sharedSessionControllerProvider);
    final isRemote = s.isRemoteControlling;
    final isGuest = s.isGuestSession;
    final session = s.session;
    final rawRemoteName = s.primaryRemoteOutputDevice?.name ?? session?.name;
    final remoteName = rawRemoteName != null && rawRemoteName.isNotEmpty
        ? localizedSessionDeviceName(l10n, rawRemoteName)
        : l10n.miscDeviceFallback;
    final count = session?.totalListenerCount ?? 0;
    final isFederated = session?.isFederated ?? false;
    final remoteServerHost = isGuest ? s.guestServerHost : session?.remoteServerHost;
    final countLabel = l10n.miscListenerCount(count);

    return Material(
      color: c.accent.withValues(alpha: 0.12),
      child: InkWell(
        onTap: () => unawaited(showSessionsSheet(context, ref)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: c.accent.withValues(alpha: 0.28)),
            ),
          ),
          child: Row(
            children: [
              Icon(
                isGuest
                    ? LucideIcons.headphones
                    : (isRemote
                        ? LucideIcons.monitorSpeaker
                        : (isFederated ? LucideIcons.globe : LucideIcons.users)),
                size: 14,
                color: c.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        isGuest
                            ? l10n.miscGuestListenAlongCount(countLabel)
                            : (isRemote
                                ? l10n.miscControllingDevice(remoteName)
                                : l10n.miscListeningTogetherCount(countLabel)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                        ),
                      ),
                    ),
                    if ((isFederated || isGuest) && remoteServerHost != null) ...[
                      const SizedBox(width: 8),
                      _FederatedHostBadge(host: remoteServerHost),
                    ],
                  ],
                ),
              ),
              if (isRemote || isGuest)
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 26),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: c.accent,
                  ),
                  onPressed: () {
                    AppHaptics.light();
                    unawaited(ctrl.leaveSession());
                  },
                  child: Text(
                    context.l10n.sessionLeave,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.miscSessionLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.accent,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(LucideIcons.chevronRight, size: 14, color: c.accent),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionsSheetBody extends ConsumerStatefulWidget {
  const _SessionsSheetBody({required this.isDialog});

  final bool isDialog;

  @override
  ConsumerState<_SessionsSheetBody> createState() => _SessionsSheetBodyState();
}

class _SessionsSheetBodyState extends ConsumerState<_SessionsSheetBody> {
  final TextEditingController _codeCtrl = TextEditingController();
  bool _joiningCode = false;
  bool _copiedCode = false;
  bool _copiedLink = false;
  bool _showJoinQr = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(playbackControllerProvider)
            .ensureAutoSessionForLocalPlayback(requirePlaying: false)
            .whenComplete(() {
              if (!mounted) return;
              unawaited(
                ref.read(sharedSessionControllerProvider).refreshSessions(),
              );
            }),
      );
    });
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitJoinCode() async {
    if (_joiningCode) return;
    final raw = _codeCtrl.text.trim();
    if (raw.isEmpty) return;

    String code;
    String? remoteServer;
    final maybeUri = Uri.tryParse(raw);
    final deepLink =
        (maybeUri != null && maybeUri.hasScheme) ? parseDeepLinkUri(maybeUri) : null;
    if (deepLink is JoinSessionDeepLink) {
      code = deepLink.code;
      remoteServer = deepLink.server;
    } else {
      final parsed = parseJoinCodeInput(raw);
      code = parsed.code;
      remoteServer = parsed.remoteServer;
    }
    if (code.isEmpty) return;

    setState(() => _joiningCode = true);
    AppHaptics.medium();
    final ok = await executeListenAlongJoin(
      getContext: () => context.mounted ? context : null,
      widgetRef: ref,
      providerRef: null,
      code: code,
      serverUrl: remoteServer,
    );
    if (!mounted) return;
    setState(() => _joiningCode = false);
    if (ok) {
      _codeCtrl.clear();
    }
  }

  Future<void> _copyJoinCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    AppHaptics.light();
    if (!mounted) return;
    setState(() => _copiedCode = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedCode = false);
    });
  }

  String _joinLinkForCode(String code) {
    final rawBase = ref.read(activeServerProvider)?.baseUrl ?? '';
    final serverUrl = rawBase.isEmpty ? null : normalizeServerUrl(rawBase);
    return buildKikiteSessionDeepLinkUri(
      code,
      serverUrl: serverUrl,
    ).toString();
  }

  Future<void> _copyJoinLink(String code) async {
    final link = _joinLinkForCode(code);
    await Clipboard.setData(ClipboardData(text: link));
    AppHaptics.light();
    if (!mounted) return;
    setState(() => _copiedLink = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedLink = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final state = ref.watch(sharedSessionProvider);
    final supportsFederated = ref.watch(
      activeServerProvider.select((s) => s?.supportsFederatedSessions ?? false),
    );
    final ctrl = ref.read(sharedSessionControllerProvider);
    final playbackCtrl = ref.read(playbackControllerProvider);
    final playbackTrack = ref.watch(
      playbackProvider.select((s) => s.currentTrack),
    );
    final platform = defaultTargetPlatform;
    final showAirPlay = isAirPlaySupported(platformOverride: platform);
    final castState = ref.watch(castProvider);
    final showCast = castState.isSupported;
    final session = state.session;
    final myDevice = state.myDevice;
    final sessionTrackId = session?.currentTrackId;
    final cachedSessionTrack = sessionTrackId == null
        ? null
        : ctrl.cachedTrack(sessionTrackId);
    final resolvedSessionTrack = cachedSessionTrack ??
        (playbackTrack != null &&
                (sessionTrackId == null || playbackTrack.id == sessionTrackId)
            ? playbackTrack
            : null);
    final currentTrackSubtitle = resolvedSessionTrack == null
        ? null
        : '${resolvedSessionTrack.title}${resolvedSessionTrack.formattedArtist.isNotEmpty ? ' · ${resolvedSessionTrack.formattedArtist}' : ''}';
    final otherSessions = [
      for (final s in state.availableSessions)
        if (s.id != session?.id) s,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.spaceLg,
        AppTokens.spaceMd,
        AppTokens.spaceLg,
        AppTokens.spaceLg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.monitorSpeaker, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            l10n.sessionTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (session != null && session.totalListenerCount > 1) ...[
                          const SizedBox(width: 8),
                          Text(
                            l10n.miscListeningCount(session.totalListenerCount),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: c.dim,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (session != null &&
                        ((session.isFederated && session.remoteServerHost != null) ||
                            (state.isGuestSession &&
                                state.guestServerHost != null))) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          _FederatedHostBadge(
                            host: state.isGuestSession
                                ? l10n.miscGuestHostLabel(
                                    state.guestServerHost!,
                                  )
                                : session.remoteServerHost!,
                          ),
                          if (!state.isGuestSession &&
                              session.remoteDeviceCount > 0) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                l10n.miscRemoteDeviceCount(
                                  session.remoteDeviceCount,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: c.dim),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (state.loadingSessions)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  tooltip: l10n.sessionRefresh,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => unawaited(ctrl.refreshSessions()),
                  icon: Icon(LucideIcons.refreshCw, size: 15, color: c.dim),
                ),
              if (widget.isDialog)
                IconButton(
                  tooltip: l10n.commonClose,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, size: 16),
                ),
            ],
          ),
          if (state.lastError != null) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Text(
              state.lastError!,
              style: TextStyle(color: c.err, fontSize: 12.5),
            ),
          ],
          const SizedBox(height: AppTokens.spaceSm),
          Divider(height: 1, color: c.line),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: AppTokens.spaceMd),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (session != null) ...[
                    _SectionLabel(l10n.miscCurrentSession),
                    const SizedBox(height: 6),
                    _CurrentSessionCard(
                      session: session,
                      trackSubtitle: currentTrackSubtitle,
                    ),
                    const SizedBox(height: AppTokens.spaceMd),
                    _SectionLabel(l10n.miscDevices),
                    const SizedBox(height: 6),
                    for (var i = 0; i < session.devices.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: c.line),
                      Builder(
                        builder: (context) {
                          final dev = session.devices[i];
                          final canSwitch = state.canSwitchOutputFor(
                            dev.deviceId,
                          );
                          return _SessionDeviceRow(
                            device: dev,
                            isSelf: dev.deviceId == state.deviceId,
                            myUsername: myDevice?.username ?? '',
                            onSelectDevice: canSwitch
                                ? () {
                                    AppHaptics.medium();
                                    unawaited(
                                      ctrl.selectOutputDevice(dev.deviceId),
                                    );
                                  }
                                : null,
                          );
                        },
                      ),
                    ],
                    if (myDevice != null &&
                        (session.devices.length > 1 || !myDevice.isOutputActive)) ...[
                      Divider(height: 1, color: c.line),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: myDevice.isOutputActive,
                        secondary: Icon(
                          LucideIcons.headphones,
                          size: 16,
                          color: myDevice.isOutputActive ? c.accent : c.dim,
                        ),
                        title: Text(
                          l10n.sessionListenHere,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          l10n.sessionListenHereSubtitle,
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                        onChanged: (_) {
                          AppHaptics.light();
                          unawaited(ctrl.toggleListenHere());
                        },
                      ),
                    ],
                    if (state.isRemoteControlling &&
                        state.primaryRemoteOutputDevice != null) ...[
                      Divider(height: 1, color: c.line),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Icon(LucideIcons.volume2, size: 16, color: c.dim),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Slider(
                                value: state.remoteVolume.clamp(0.0, 1.0),
                                onChanged: (v) =>
                                    unawaited(playbackCtrl.setVolume(v)),
                              ),
                            ),
                            SizedBox(
                              width: 36,
                              child: Text(
                                '${(state.remoteVolume * 100).round()}%',
                                textAlign: TextAlign.end,
                                style: TextStyle(fontSize: 12, color: c.dim),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (state.isOwner) ...[
                      Divider(height: 1, color: c.line),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: session.allowOthers,
                        secondary: Icon(
                          LucideIcons.share2,
                          size: 16,
                          color: session.allowOthers ? c.accent : c.dim,
                        ),
                        title: Text(
                          l10n.sessionShareTitle,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          l10n.sessionShareSubtitle,
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                        onChanged: (v) {
                          AppHaptics.light();
                          unawaited(ctrl.setShareable(v));
                        },
                      ),
                      if (session.allowOthers && session.joinCode.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    l10n.sessionJoinCode,
                                    style: TextStyle(fontSize: 12.5, color: c.dim),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    session.joinCode,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 2.5,
                                      color: c.text,
                                    ),
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    onPressed: () =>
                                        _copyJoinCode(session.joinCode),
                                    icon: Icon(
                                      _copiedCode
                                          ? LucideIcons.check
                                          : LucideIcons.copy,
                                      size: 14,
                                    ),
                                    label: Text(
                                      _copiedCode
                                          ? l10n.commonCopied
                                          : l10n.miscCopyCode,
                                    ),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    onPressed: () =>
                                        _copyJoinLink(session.joinCode),
                                    icon: Icon(
                                      _copiedLink
                                          ? LucideIcons.check
                                          : LucideIcons.link,
                                      size: 14,
                                    ),
                                    label: Text(
                                      _copiedLink
                                          ? l10n.commonCopied
                                          : l10n.miscCopyLink,
                                    ),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    onPressed: () {
                                      AppHaptics.light();
                                      setState(() => _showJoinQr = !_showJoinQr);
                                    },
                                    icon: Icon(
                                      LucideIcons.qrCode,
                                      size: 14,
                                      color: _showJoinQr ? c.accent : null,
                                    ),
                                    label: Text(
                                      _showJoinQr
                                          ? l10n.miscHideQr
                                          : l10n.miscQrShort,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (_showJoinQr)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: c.card,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusMd,
                                ),
                                border: Border.all(color: c.line),
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.radiusMd,
                                      ),
                                    ),
                                    child: QrCodeWidget(
                                      data: _joinLinkForCode(session.joinCode),
                                      size: 168,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    l10n.miscScanWithKikiteJoin(
                                      session.joinCode,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.dim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.sessionGuestAccess,
                                style: TextStyle(fontSize: 12, color: c.dim),
                              ),
                              const SizedBox(height: 6),
                              SegmentedButton<SessionGuestAccess>(
                                showSelectedIcon: false,
                                style: SegmentedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  textStyle: const TextStyle(fontSize: 12),
                                ),
                                segments: [
                                  ButtonSegment(
                                    value: SessionGuestAccess.listenOnly,
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        l10n.sessionListenOnly,
                                        maxLines: 1,
                                      ),
                                    ),
                                  ),
                                  ButtonSegment(
                                    value: SessionGuestAccess.control,
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        l10n.sessionControl,
                                        maxLines: 1,
                                      ),
                                    ),
                                  ),
                                  ButtonSegment(
                                    value: SessionGuestAccess.fullQueue,
                                    label: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        l10n.sessionFullQueue,
                                        maxLines: 1,
                                      ),
                                    ),
                                  ),
                                ],
                                selected: {session.guestAccess},
                                onSelectionChanged: (sel) {
                                  if (sel.isEmpty) return;
                                  AppHaptics.light();
                                  unawaited(
                                    ctrl.setShareable(
                                      true,
                                      guestAccess: sel.first,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                      SwitchListTile(
                        key: const Key('session-show-in-discord-rpc-switch'),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: session.showInDiscordRpc,
                        secondary: Icon(
                          LucideIcons.radio,
                          size: 16,
                          color: session.showInDiscordRpc ? c.accent : c.dim,
                        ),
                        title: Text(
                          l10n.sessionShowInDiscord,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          l10n.miscShowInDiscordRpcSubtitle,
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                        onChanged: (v) {
                          AppHaptics.light();
                          unawaited(ctrl.setShowInDiscordRpc(v));
                        },
                      ),
                    ],
                    if (session.devices.length > 1 ||
                        state.isRemoteControlling ||
                        session.isFederated ||
                        state.isGuestSession) ...[
                      Divider(height: 1, color: c.line),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: c.err,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            ),
                          ),
                          onPressed: () async {
                            AppHaptics.medium();
                            await ctrl.leaveSession();
                            if (context.mounted) Navigator.of(context).pop();
                          },
                          icon: const Icon(LucideIcons.logOut, size: 15),
                          label: Text(l10n.sessionLeaveFull),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTokens.spaceMd),
                    Divider(height: 1, color: c.line),
                    const SizedBox(height: AppTokens.spaceMd),
                  ],
                  if (showAirPlay || showCast) ...[
                    _SectionLabel(l10n.miscCastAndAirPlay),
                    const SizedBox(height: 6),
                    if (showAirPlay) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.spaceMd,
                          vertical: AppTokens.spaceSm,
                        ),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusMd,
                          ),
                          border: Border.all(color: c.line),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.airplay, size: 17, color: c.accent),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'AirPlay',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    l10n.miscStreamToAirPlaySubtitle,
                                    style: TextStyle(fontSize: 12, color: c.dim),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            AirPlayRoutePicker(
                              tintColor: c.text,
                              activeTintColor: c.accent,
                            ),
                          ],
                        ),
                      ),
                      if (showCast) const SizedBox(height: 8),
                    ],
                    if (showCast)
                      InkWell(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        onTap: () {
                          AppHaptics.light();
                          unawaited(showCastSheet(context, ref));
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTokens.spaceMd,
                            vertical: AppTokens.spaceSm,
                          ),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                            border: Border.all(
                              color:
                                  castState.isConnected ||
                                      castState.isConnecting
                                  ? c.accent.withValues(alpha: 0.4)
                                  : c.line,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.cast,
                                size: 17,
                                color:
                                    castState.isConnected ||
                                        castState.isConnecting
                                    ? c.accent
                                    : c.dim,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      castState.connectedDevice?.name ??
                                          'Chromecast',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            castState.isConnected ||
                                                castState.isConnecting
                                            ? c.accent
                                            : c.text,
                                      ),
                                    ),
                                    Text(
                                      castState.isConnected
                                          ? l10n.miscConnectedTapToManage
                                          : (castState.isConnecting
                                                ? l10n.miscConnectingEllipsis
                                                : l10n.miscCastPlaybackSubtitle),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: c.dim,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                LucideIcons.chevronRight,
                                size: 15,
                                color: c.dim,
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: AppTokens.spaceMd),
                    Divider(height: 1, color: c.line),
                    const SizedBox(height: AppTokens.spaceMd),
                  ],
                  if (otherSessions.isNotEmpty) ...[
                    _SectionLabel(
                      session != null
                          ? l10n.miscOtherActiveSessions
                          : l10n.miscActiveSessions,
                    ),
                    const SizedBox(height: 6),
                    for (var i = 0; i < otherSessions.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: c.line),
                      _AvailableSessionRow(
                        session: otherSessions[i],
                        ctrl: ctrl,
                        onJoin: () async {
                          AppHaptics.medium();
                          final ok = await ctrl.joinSession(
                            sessionId: otherSessions[i].id,
                          );
                          if (ok && context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                      ),
                    ],
                    const SizedBox(height: AppTokens.spaceMd),
                    Divider(height: 1, color: c.line),
                    const SizedBox(height: AppTokens.spaceMd),
                  ] else if (session == null && !state.loadingSessions) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.spaceMd),
                      child: Text(
                        l10n.miscNoActiveSessionsHint,
                        style: TextStyle(fontSize: 12.5, color: c.dim),
                      ),
                    ),
                    Divider(height: 1, color: c.line),
                    const SizedBox(height: AppTokens.spaceMd),
                  ],
                  _SectionLabel(l10n.miscJoinWithCode),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          textCapitalization: TextCapitalization.none,
                          decoration: InputDecoration(
                            hintText: state.supported
                                ? l10n.miscJoinCodeHintFederated
                                : 'K7M9P2@server.example.com',
                            counterText: '',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                          ),
                          onSubmitted: (_) => unawaited(_submitJoinCode()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: _joiningCode
                            ? null
                            : () => unawaited(_submitJoinCode()),
                        child: _joiningCode
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(l10n.sessionJoin),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    supportsFederated
                        ? l10n.miscJoinCodeHelpFederated
                        : l10n.miscJoinCodeHelpGuest,
                    style: TextStyle(fontSize: 11.5, color: c.dim),
                  ),
                  if (!state.supported || !supportsFederated) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('sessions-sheet-join-guest-button'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                        ),
                        onPressed: () async {
                          final joined = await showGuestListenAlongDialog(
                            context,
                          );
                          if (joined && context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                        icon: const Icon(LucideIcons.headphones, size: 14),
                        label: Text(l10n.sessionJoinRemoteGuest),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FederatedHostBadge extends StatelessWidget {
  const _FederatedHostBadge({required this.host});

  final String host;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: c.accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.accent.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.globe, size: 11, color: c.accent),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              host,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: c.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentSessionCard extends StatelessWidget {
  const _CurrentSessionCard({
    required this.session,
    required this.trackSubtitle,
  });

  final SharedSession session;
  final String? trackSubtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final isSolo = session.totalListenerCount <= 1;
    final sessionName = session.name.isNotEmpty
        ? localizedSessionDeviceName(l10n, session.name)
        : l10n.sessionTitle;
    final listenerLabel = isSolo
        ? l10n.miscSolo
        : l10n.miscListenerCount(session.totalListenerCount);
    final playbackLabel = session.playing
        ? l10n.miscStatusPlaying
        : l10n.miscStatusPaused;

    return Container(
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(
          color: session.playing
              ? c.accent.withValues(alpha: 0.32)
              : c.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.radio,
                size: 16,
                color: session.playing ? c.accent : c.dim,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  sessionName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _SessionStatusChip(
                icon: isSolo ? LucideIcons.user : LucideIcons.users,
                label: listenerLabel,
                highlighted: !isSolo,
              ),
              _SessionStatusChip(
                icon: session.playing ? LucideIcons.play : LucideIcons.pause,
                label: playbackLabel,
                highlighted: session.playing,
              ),
            ],
          ),
          if (trackSubtitle != null && trackSubtitle!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(LucideIcons.music, size: 12, color: c.dim),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    trackSubtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: c.dim),
                  ),
                ),
              ],
            ),
          ],
          if (isSolo) ...[
            const SizedBox(height: 6),
            Text(
              l10n.miscImplicitSessionHint,
              style: TextStyle(fontSize: 11.5, color: c.dim),
            ),
          ],
        ],
      ),
    );
  }
}

class _SessionStatusChip extends StatelessWidget {
  const _SessionStatusChip({
    required this.icon,
    required this.label,
    required this.highlighted,
  });

  final IconData icon;
  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = highlighted ? c.accent : c.dim;
    final bg = highlighted
        ? c.accent.withValues(alpha: 0.14)
        : c.elevated;
    final borderColor = highlighted
        ? c.accent.withValues(alpha: 0.3)
        : c.line;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.9,
        color: context.colors.dim,
      ),
    );
  }
}

class _SessionDeviceRow extends StatelessWidget {
  const _SessionDeviceRow({
    required this.device,
    required this.isSelf,
    required this.myUsername,
    required this.onSelectDevice,
  });

  final SessionDevice device;
  final bool isSelf;
  final String myUsername;
  final VoidCallback? onSelectDevice;

  IconData _platformIcon(String platform) => switch (platform.toLowerCase()) {
    'android' || 'ios' => LucideIcons.smartphone,
    'web' => LucideIcons.globe,
    'macos' || 'windows' || 'linux' => LucideIcons.monitor,
    _ => LucideIcons.speaker,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final showUser =
        device.username.isNotEmpty &&
        myUsername.isNotEmpty &&
        device.username != myUsername;
    final subtitleParts = <String>[
      if (isSelf) l10n.miscThisDevice,
      if (showUser) '@${device.username}',
      if (device.isOutputActive)
        l10n.miscPlayingAudio
      else
        l10n.miscRemoteControl,
    ];

    return InkWell(
      onTap: onSelectDevice,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(
              _platformIcon(device.platform),
              size: 18,
              color: device.isOutputActive ? c.accent : c.dim,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    localizedSessionDeviceName(l10n, device.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: device.isOutputActive
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: device.isOutputActive ? c.accent : c.text,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitleParts.join(' · '),
                    style: TextStyle(fontSize: 12, color: c.dim),
                  ),
                ],
              ),
            ),
            if (device.isOutputActive)
              Icon(LucideIcons.volume2, size: 16, color: c.accent),
          ],
        ),
      ),
    );
  }
}

class _AvailableSessionRow extends StatelessWidget {
  const _AvailableSessionRow({
    required this.session,
    required this.ctrl,
    required this.onJoin,
  });

  final SharedSession session;
  final SharedSessionController ctrl;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final trackId = session.currentTrackId;
    final cached = trackId == null ? null : ctrl.cachedTrack(trackId);
    final statusText = cached != null
        ? '${cached.title}${cached.formattedArtist.isNotEmpty ? ' · ${cached.formattedArtist}' : ''}'
        : (session.playing ? l10n.miscStatusPlaying : l10n.miscStatusPaused);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(LucideIcons.monitorSpeaker, size: 17, color: c.dim),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.name.isNotEmpty
                      ? localizedSessionDeviceName(l10n, session.name)
                      : l10n.sessionTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: c.dim),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: onJoin,
            child: Text(context.l10n.sessionJoin),
          ),
        ],
      ),
    );
  }
}
