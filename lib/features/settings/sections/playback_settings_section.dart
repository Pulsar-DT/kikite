import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/audio/playback_controller.dart';
import '../../../core/audio/playback_quality.dart';
import '../../../core/audio/player_service.dart';
import '../../../core/desktop/desktop_shortcuts.dart';
import '../../../core/mobile/battery_optimization_service.dart';
import '../../../core/sessions/shared_session_controller.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/widgets.dart';
import '../../../l10n/l10n.dart';
import '../../player/equalizer_sheet.dart';
import '../../shares/shares_sheet.dart';
import '../settings_widgets.dart';

class PlaybackSettingsSection extends ConsumerWidget {
  const PlaybackSettingsSection({super.key});

  Widget _buildQualityDropdown({
    required AppLocalizations l10n,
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
          child: Text(AudioQualityPreset.max.localizedLabel(l10n)),
        ),
      ];
      final seenValues = <String>{'preset:${AudioQualityPreset.max.id}'};
      final profileById = <String, OnzokuTranscodeProfileItem>{};
      for (final p in onzokuProfiles) {
        final val = 'profile:${p.id}';
        if (!seenValues.add(val)) continue;
        profileById[p.id] = p;
        final label = p.bitRate > 0
            ? l10n.setBFormatBitrateKbps(p.format.toUpperCase(), p.bitRate)
            : l10n.setBFormatLossless(p.format.toUpperCase());
        items.add(DropdownMenuItem(value: val, child: Text(label)));
      }

      final currentValue = serverProfile != null
          ? 'profile:${serverProfile.id}'
          : 'preset:${preset.id}';
      if (!seenValues.contains(currentValue)) {
        items.add(
          DropdownMenuItem(
            value: currentValue,
            child: Text(
              serverProfile?.localizedLabel(l10n) ??
                  preset.localizedLabel(l10n),
            ),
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
            child: Text(serverProfile.localizedLabel(l10n)),
          ),
          for (final p in AudioQualityPreset.values)
            DropdownMenuItem(
              value: 'preset:${p.id}',
              child: Text(p.localizedLabel(l10n)),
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
          DropdownMenuItem(value: p, child: Text(p.localizedLabel(l10n))),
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
    final l10n = context.l10n;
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
              ? l10n.setBStreamingQualityWifi
              : l10n.setBStreamingQuality,
          subtitle: l10n.setBQualityAppliesNextTrack(
            settings.serverTranscodeProfile?.localizedSubtitle(l10n) ??
                settings.audioQuality.localizedSubtitle(l10n),
          ),
          desktopControlWidth: 280,
          control: _buildQualityDropdown(
            l10n: l10n,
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
          title: l10n.settingsReplayGain,
          subtitle: l10n.settingsReplayGainSubtitle,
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
                    child: Text(
                      switch (rg) {
                        ReplayGainMode.off => l10n.ambienceOff,
                        ReplayGainMode.track => l10n.setBReplayGainTrack,
                        ReplayGainMode.album => l10n.librarySortAlbum,
                        ReplayGainMode.auto => l10n.commonAuto,
                      },
                      maxLines: 1,
                    ),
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
                      l10n.settingsReplayGainPreAmp,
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
                  l10n.setBReplayGainPreAmpHint,
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
              ],
            ),
          ),
        SettingsToggleRow(
          icon: LucideIcons.infinity,
          title: l10n.settingsGaplessPlayback,
          subtitle: l10n.settingsGaplessPlaybackSubtitle,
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
                children: [
                  Icon(LucideIcons.search, size: 17, color: c.dim),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Search song tap behavior',
                          style: TextStyle(
                            color: c.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Choose what gets queued when tapping a song in search results',
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SegmentedButton<SearchSongTapBehavior>(
                key: const Key('settings-search-song-tap-behavior'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: SearchSongTapBehavior.singleTrack,
                    label: Text('Only this song'),
                  ),
                  ButtonSegment(
                    value: SearchSongTapBehavior.songMix,
                    label: Text('Song mix'),
                  ),
                  ButtonSegment(
                    value: SearchSongTapBehavior.searchResults,
                    label: Text('All results'),
                  ),
                ],
                selected: {settings.searchSongTapBehavior},
                onSelectionChanged: (sel) {
                  if (sel.isEmpty) return;
                  unawaited(
                    ref
                        .read(settingsProvider.notifier)
                        .setSearchSongTapBehavior(sel.first),
                  );
                },
              ),
            ],
          ),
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
                    l10n.settingsCrossfade,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    settings.crossfadeSeconds == 0
                        ? l10n.ambienceOff
                        : l10n.setBSecondsShort(settings.crossfadeSeconds),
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
                    ? l10n.ambienceOff
                    : l10n.setBSecondsShort(settings.crossfadeSeconds),
                onChanged: (v) => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setCrossfadeSeconds(v.round()),
                ),
              ),
              Text(
                l10n.setBCrossfadeHint,
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
            ],
          ),
        ),
        if (isDesktopOS)
          _AudioOutputDeviceTile(
            selectedDeviceId: settings.audioDeviceId,
            onSelected: (id) => unawaited(
              ref.read(settingsProvider.notifier).setAudioDeviceId(id),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
          child: EqualizerEditorPanel(
            config: settings.equalizerConfig,
            customPresets: settings.customEqualizerPresets,
            onChanged: (cfg) => unawaited(
              ref.read(settingsProvider.notifier).setEqualizerConfig(cfg),
            ),
            onSaveCustomPreset: (name) => unawaited(
              ref.read(settingsProvider.notifier).saveCustomEqualizerPreset(
                name,
                bandGainsDb: settings.equalizerConfig.bandGainsDb,
                preampDb: settings.equalizerConfig.preampDb,
              ),
            ),
            onDeleteCustomPreset: (name) => unawaited(
              ref.read(settingsProvider.notifier).deleteCustomEqualizerPreset(
                name,
              ),
            ),
            horizontalPadding: hPad,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceSm),
          child: AudioDspControlsPanel(
            dspConfig: settings.audioDspConfig,
            onExclusiveModeChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setAudioExclusiveMode(v),
            ),
            onSkipSilenceChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setSkipSilence(v),
            ),
            onMonoDownmixChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setMonoDownmix(v),
            ),
            onStereoBalanceChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setStereoBalance(v),
            ),
            onPitchSemitonesChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setPitchSemitones(v),
            ),
            horizontalPadding: hPad,
          ),
        ),
        SettingsToggleRow(
          icon: LucideIcons.listPlus,
          title: l10n.settingsAutoExtendQueue,
          subtitle: l10n.settingsAutoExtendQueueSubtitle,
          value: settings.autoExtendEnabled,
          onChanged: (v) =>
              ref.read(settingsProvider.notifier).setAutoExtendEnabled(v),
        ),
        SettingsToggleRow(
          icon: LucideIcons.cloudDownload,
          title: l10n.settingsPrioritizeServerQueue,
          subtitle: l10n.settingsPrioritizeServerQueueSubtitle,
          value: settings.prioritizeServerQueue,
          onChanged: (v) => unawaited(
            ref.read(settingsProvider.notifier).setPrioritizeServerQueue(v),
          ),
        ),
        SettingsToggleRow(
          key: const Key('settings-mini-player-swipe-down-switch'),
          icon: LucideIcons.arrowDownToLine,
          title: l10n.settingsSwipeDownMiniPlayer,
          subtitle: l10n.settingsSwipeDownMiniPlayerSubtitle,
          value: settings.miniPlayerSwipeDownToDismiss,
          onChanged: (v) => unawaited(
            ref
                .read(settingsProvider.notifier)
                .setMiniPlayerSwipeDownToDismiss(v),
          ),
        ),
        SettingsActionRow(
          icon: LucideIcons.monitorSpeaker,
          title: l10n.settingsDeviceName,
          subtitle: localizedSessionDeviceName(
            l10n,
            settings.sessionDeviceName.isNotEmpty
                ? settings.sessionDeviceName
                : defaultSessionDeviceName(),
          ),
          trailing: Icon(LucideIcons.pencil, size: 15, color: c.faint),
          onTap: () => unawaited(
            _editSessionDeviceName(
              context,
              ref,
              localizedSessionDeviceName(
                l10n,
                settings.sessionDeviceName.isNotEmpty
                    ? settings.sessionDeviceName
                    : defaultSessionDeviceName(),
              ),
            ),
          ),
        ),
        if (isMobilePlatform) ...[
          SettingsToggleRow(
            icon: LucideIcons.signal,
            title: l10n.settingsNetworkAdaptiveQuality,
            subtitle: l10n.setBAdaptiveQualitySubtitle(
              settings.mobileServerTranscodeProfile?.localizedLabel(l10n) ??
                  settings.mobileAudioQuality.localizedLabel(l10n),
            ),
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
                    l10n.settingsMobileDataQuality,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildQualityDropdown(
                    l10n: l10n,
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
                    l10n.setBMobileQualityAutoApplied(
                      settings.mobileServerTranscodeProfile
                              ?.localizedSubtitle(l10n) ??
                          settings.mobileAudioQuality.localizedSubtitle(l10n),
                    ),
                    style: TextStyle(color: c.dim, fontSize: 12),
                  ),
                  const SizedBox(height: AppTokens.spaceSm),
                  Text(
                    settings.networkCondition == NetworkCondition.offline
                        ? l10n.setBNetworkOffline
                        : settings.networkCondition == NetworkCondition.cellular
                        ? l10n.setBNetworkMobileData(
                            settings.mobileServerTranscodeProfile
                                    ?.localizedLabel(l10n) ??
                                settings.mobileAudioQuality.localizedLabel(
                                  l10n,
                                ),
                          )
                        : l10n.setBNetworkWifiEthernet(
                            settings.serverTranscodeProfile
                                    ?.localizedLabel(l10n) ??
                                settings.audioQuality.localizedLabel(l10n),
                          ),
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
            title: l10n.settingsKeepScreenOn,
            subtitle: l10n.settingsKeepScreenOnSubtitle,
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
            title: l10n.settingsPreventSleep,
            subtitle: l10n.settingsPreventSleepSubtitle,
            value: settings.wakeLockEnabled,
            onChanged: (v) => unawaited(
              ref.read(settingsProvider.notifier).setWakeLockEnabled(v),
            ),
          ),
        SettingsActionRow(
          icon: LucideIcons.timer,
          title: l10n.playerSleepTimer,
          subtitle: switch (ref.watch(
            playbackProvider.select((s) => s.sleepTimerMode),
          )) {
            SleepTimerMode.off => l10n.ambienceOff,
            SleepTimerMode.endOfTrack => l10n.setBSleepTimerPauseEndOfTrack,
            SleepTimerMode.endOfAlbum => 'End of album',
            SleepTimerMode.timed => l10n.setBSleepTimerMinutesRemaining(
              (ref.watch(
                    playbackProvider.select((s) => s.sleepRemaining?.inMinutes),
                  ) ??
                  0) +
                  1,
            ),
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
    final l10n = context.l10n;
    final exempt = _isExempt ?? false;
    return SettingsActionRow(
      key: const Key('settings-battery-optimization-row'),
      icon: LucideIcons.batteryCharging,
      title: l10n.settingsDisableBatteryOptimization,
      subtitle: exempt
          ? l10n.setBBatteryUnrestricted
          : l10n.setBBatteryOptimized,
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

        final l10n = context.l10n;
        return SettingsControlRow(
          title: l10n.settingsAudioOutputDevice,
          subtitle: l10n.settingsAudioOutputDeviceSubtitle,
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
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.settingsDeviceName),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: 48,
        decoration: InputDecoration(
          hintText: localizedSessionDeviceName(
            l10n,
            defaultSessionDeviceName(),
          ),
          helperText: l10n.setBDeviceNameHelper,
        ),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
