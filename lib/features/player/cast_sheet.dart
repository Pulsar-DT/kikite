import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kikite/l10n/l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/cast/cast_bridge.dart';
import '../../core/cast/cast_controller.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import 'airplay_route_picker.dart';

Future<void> showCastSheet(BuildContext context, WidgetRef ref) {
  final isWide = MediaQuery.sizeOf(context).width >= AppLayoutClass.compactMax;
  if (isWide) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: ctx.colors.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440, maxHeight: 540),
          child: const _CastSheetBody(isDialog: true),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.colors.elevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTokens.radiusXl),
      ),
    ),
    builder: (ctx) => const SafeArea(child: _CastSheetBody(isDialog: false)),
  );
}

class _CastSheetBody extends ConsumerStatefulWidget {
  const _CastSheetBody({required this.isDialog});

  final bool isDialog;

  @override
  ConsumerState<_CastSheetBody> createState() => _CastSheetBodyState();
}

class _CastSheetBodyState extends ConsumerState<_CastSheetBody> {
  late final CastController _castCtrl;

  @override
  void initState() {
    super.initState();
    _castCtrl = ref.read(castControllerProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_castCtrl.startDiscovery());
    });
  }

  @override
  void dispose() {
    unawaited(_castCtrl.stopDiscovery());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final platform = defaultTargetPlatform;
    final showAirPlay = isAirPlaySupported(platformOverride: platform);
    final castState = ref.watch(castProvider);
    final playbackCtrl = ref.read(playbackControllerProvider);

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
              Icon(LucideIcons.cast, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.plrCastTitle,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (castState.discovering)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              if (widget.isDialog) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: context.l10n.commonClose,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, size: 16),
                ),
              ],
            ],
          ),
          if (castState.lastError != null) ...[
            const SizedBox(height: AppTokens.spaceSm),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.err.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              ),
              child: Text(
                castState.lastError!,
                style: TextStyle(color: c.err, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: AppTokens.spaceMd),
          if (showAirPlay) ...[
            _AirPlaySection(platform: platform),
            const SizedBox(height: AppTokens.spaceMd),
          ],
          if (castState.connectedDevice != null &&
              (castState.isConnected || castState.isConnecting)) ...[
            Container(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              decoration: BoxDecoration(
                color: c.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: c.accent.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.speaker, size: 18, color: c.accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              castState.connectedDevice!.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              castState.isConnecting
                                  ? context.l10n.plrCastConnecting
                                  : (castState.relayUri != null
                                        ? context.l10n.plrCastConnectedRelay
                                        : context.l10n.settingsConnected),
                              style: TextStyle(color: c.dim, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () async {
                          AppHaptics.medium();
                          await playbackCtrl.disconnectCast();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        child: Text(context.l10n.plrCastStopCasting),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  Row(
                    children: [
                      Icon(LucideIcons.volume2, size: 16, color: c.dim),
                      Expanded(
                        child: Slider(
                          value: castState.remoteVolume.clamp(0.0, 1.0),
                          onChanged: (v) => unawaited(playbackCtrl.setVolume(v)),
                        ),
                      ),
                      Text(
                        '${(castState.remoteVolume * 100).round()}%',
                        style: TextStyle(color: c.dim, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ] else if (!castState.isSupported) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceLg),
              child: Text(
                context.l10n.plrCastMobileOnlyNotice,
                style: TextStyle(color: c.dim, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
          ] else if (castState.devices.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceLg),
              child: Column(
                children: [
                  Icon(LucideIcons.tv, size: 28, color: c.faint),
                  const SizedBox(height: 8),
                  Text(
                    castState.discovering
                        ? context.l10n.plrCastSearching
                        : context.l10n.plrCastNoDevicesFound,
                    style: TextStyle(color: c.dim, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ] else ...[
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: castState.devices.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, idx) {
                  final device = castState.devices[idx];
                  return _DeviceTile(
                    device: device,
                    onTap: () async {
                      AppHaptics.medium();
                      final connected = await playbackCtrl.connectCastDevice(
                        device,
                      );
                      if (connected && context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AirPlaySection extends StatelessWidget {
  const _AirPlaySection({required this.platform});

  final TargetPlatform platform;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final subtitle = platform == TargetPlatform.macOS
        ? context.l10n.plrCastAirplayMacSubtitle
        : context.l10n.plrCastAirplayIosSubtitle;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceMd,
        vertical: AppTokens.spaceSm,
      ),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.airplay, size: 18, color: c.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'AirPlay',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: c.dim, fontSize: 12),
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
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({required this.device, required this.onTap});

  final CastDeviceInfo device;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListTile(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        side: BorderSide(color: c.line),
      ),
      tileColor: c.card,
      leading: Icon(LucideIcons.cast, size: 18, color: c.text),
      title: Text(
        device.name,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
      ),
      subtitle: device.modelName != null && device.modelName!.isNotEmpty
          ? Text(device.modelName!, style: TextStyle(color: c.dim, fontSize: 12))
          : null,
      trailing: const Icon(LucideIcons.chevronRight, size: 16),
      onTap: onTap,
    );
  }
}
