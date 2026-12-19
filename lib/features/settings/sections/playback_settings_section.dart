import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/audio/equalizer.dart';
import '../../../core/audio/playback_controller.dart';
import '../../../core/audio/playback_quality.dart';
import '../../../core/audio/player_service.dart';
import '../../../core/desktop/desktop_shortcuts.dart';
import '../../../core/mobile/battery_optimization_service.dart';
import '../../../core/sessions/shared_session_controller.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/widgets.dart';
import '../../shares/shares_sheet.dart';
import '../settings_widgets.dart';

class PlaybackSettingsSection extends ConsumerWidget {
  const PlaybackSettingsSection({super.key});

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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final settings = ref.watch(settingsProvider);
    final onzokuProfiles =
        ref.watch(onzokuTranscodeProfilesProvider).asData?.value ?? const [];
    final rawDb = settings.replayGainPreAmpDb.clamp(
      kReplayGainMinPreAmpDb,
      kReplayGainMaxPreAmpDb,
    );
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
          subtitle:
              'Normalize playback loudness using track or album gain tags',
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
                  min: kReplayGainMinPreAmpDb,
                  max: kReplayGainMaxPreAmpDb,
                  divisions: 48,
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
        SettingsToggleRow(
          icon: LucideIcons.cloudDownload,
          title: 'Prioritize server queue',
          subtitle:
              'Prefer the server play queue over the local queue on launch and when returning to the app while paused',
          value: settings.prioritizeServerQueue,
          onChanged: (v) => unawaited(
            ref.read(settingsProvider.notifier).setPrioritizeServerQueue(v),
          ),
        ),
        SettingsActionRow(
          icon: LucideIcons.monitorSpeaker,
          title: 'Device name',
          subtitle: settings.sessionDeviceName.isNotEmpty
              ? settings.sessionDeviceName
              : defaultSessionDeviceName(),
          trailing: Icon(LucideIcons.pencil, size: 15, color: c.faint),
          onTap: () => unawaited(
            _editSessionDeviceName(
              context,
              ref,
              settings.sessionDeviceName.isNotEmpty
                  ? settings.sessionDeviceName
                  : defaultSessionDeviceName(),
            ),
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
          if (!kIsWeb && Platform.isAndroid) const _BatteryOptimizationRow(),
        ],
        if (isDesktopOS)
          SettingsToggleRow(
            icon: LucideIcons.coffee,
            title: 'Prevent sleep while playing',
            subtitle: 'Prevents system sleep during playback',
            value: settings.wakeLockEnabled,
            onChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setWakeLockEnabled(v),
            ),
          ),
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
}

class _BatteryOptimizationRow extends StatefulWidget {
  const _BatteryOptimizationRow();

  @override
  State<_BatteryOptimizationRow> createState() =>
      _BatteryOptimizationRowState();
}

class _BatteryOptimizationRowState extends State<_BatteryOptimizationRow>
    with WidgetsBindingObserver {
  bool? _isExempt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshStatus());
    }
  }

  Future<void> _refreshStatus() async {
    final exempt = await BatteryOptimizationService.isExempt();
    if (!mounted) return;
    setState(() => _isExempt = exempt);
  }

  Future<void> _onTap() async {
    await BatteryOptimizationService.requestExemption();
    await _refreshStatus();
  }

  @override
  Widget build(BuildContext context) {
    final exempt = _isExempt ?? false;
    return SettingsActionRow(
      key: const Key('settings-battery-optimization-row'),
      icon: LucideIcons.batteryCharging,
      title: 'Disable battery optimization',
      subtitle: exempt
          ? 'Unrestricted — protected from background kills'
          : 'Optimized — tap to prevent Android from killing playback in the background',
      onTap: () => unawaited(_onTap()),
    );
  }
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
