import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/audio/equalizer.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';

bool _isDesktopPlatform() =>
    !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

bool _isLinuxPlatform() => !kIsWeb && Platform.isLinux;

bool _isIosPlatform() => !kIsWeb && Platform.isIOS;

bool _isAndroidPlatform() => !kIsWeb && Platform.isAndroid;

String _formatSignedDb(double db) {
  if (db.abs() < 0.05) return '0 dB';
  final rounded = (db * 2).round() / 2;
  final text = rounded == rounded.roundToDouble()
      ? rounded.round().toString()
      : rounded.toStringAsFixed(1);
  return rounded > 0 ? '+$text dB' : '$text dB';
}

String _formatBandDb(double db) {
  if (db.abs() < 0.05) return '0';
  final rounded = (db * 2).round() / 2;
  final text = rounded == rounded.roundToDouble()
      ? rounded.round().toString()
      : rounded.toStringAsFixed(1);
  return rounded > 0 ? '+$text' : text;
}

String _formatBalance(AppLocalizations l10n, double balance) {
  if (balance.abs() < 0.02) return l10n.plrBalanceCenter;
  final pct = (balance.abs() * 100).round();
  return balance < 0 ? l10n.plrBalanceLeft(pct) : l10n.plrBalanceRight(pct);
}

String _formatSemitones(double semitones) {
  if (semitones.abs() < 0.05) return '0 st';
  final rounded = (semitones * 2).round() / 2;
  final text = rounded == rounded.roundToDouble()
      ? rounded.round().toString()
      : rounded.toStringAsFixed(1);
  return rounded > 0 ? '+$text st' : '$text st';
}

/// Opens the full 10-band Equalizer, Preamp, Custom Presets, and Audiophile DSP
/// sheet right from the player or workspace.
Future<void> showEqualizerSheet(BuildContext context, WidgetRef ref) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 680),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (ctx, scrollController) => _EqualizerSheetContent(
        scrollController: scrollController,
      ),
    ),
  );
}

class _EqualizerSheetContent extends ConsumerWidget {
  const _EqualizerSheetContent({required this.scrollController});

  final ScrollController scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return SafeArea(
      top: false,
      child: ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
        children: [
          Row(
            children: [
              Icon(LucideIcons.slidersVertical, size: 20, color: c.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.l10n.eqTitle,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.commonClose,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(LucideIcons.x, size: 18, color: c.dim),
              ),
            ],
          ),
          const SizedBox(height: 6),
          EqualizerEditorPanel(
            config: settings.equalizerConfig,
            customPresets: settings.customEqualizerPresets,
            onChanged: (cfg) => unawaited(notifier.setEqualizerConfig(cfg)),
            onSaveCustomPreset: (name) => unawaited(
              notifier.saveCustomEqualizerPreset(
                name,
                bandGainsDb: settings.equalizerConfig.bandGainsDb,
                preampDb: settings.equalizerConfig.preampDb,
              ),
            ),
            onDeleteCustomPreset: (name) =>
                unawaited(notifier.deleteCustomEqualizerPreset(name)),
            horizontalPadding: 0,
          ),
          const SizedBox(height: 16),
          Divider(color: c.line.withValues(alpha: 0.6), height: 1),
          const SizedBox(height: 14),
          AudioDspControlsPanel(
            dspConfig: settings.audioDspConfig,
            onExclusiveModeChanged: (v) =>
                unawaited(notifier.setAudioExclusiveMode(v)),
            onSkipSilenceChanged: (v) => unawaited(notifier.setSkipSilence(v)),
            onMonoDownmixChanged: (v) => unawaited(notifier.setMonoDownmix(v)),
            onStereoBalanceChanged: (v) =>
                unawaited(notifier.setStereoBalance(v)),
            onPitchSemitonesChanged: (v) =>
                unawaited(notifier.setPitchSemitones(v)),
            horizontalPadding: 0,
          ),
        ],
      ),
    );
  }
}

/// Reusable 10-band equalizer editor with Preamp slider and custom named
/// presets (Save / Delete / Reset), used in both [showEqualizerSheet] and
/// Playback Settings.
class EqualizerEditorPanel extends StatelessWidget {
  const EqualizerEditorPanel({
    super.key,
    required this.config,
    required this.customPresets,
    required this.onChanged,
    required this.onSaveCustomPreset,
    required this.onDeleteCustomPreset,
    this.horizontalPadding = 16,
  });

  final EqualizerConfig config;
  final List<EqualizerPreset> customPresets;
  final ValueChanged<EqualizerConfig> onChanged;
  final ValueChanged<String> onSaveCustomPreset;
  final ValueChanged<String> onDeleteCustomPreset;
  final double horizontalPadding;

  bool _isCustomPresetName(String name) => customPresets.any(
    (p) => p.name.toLowerCase() == name.toLowerCase(),
  );

  Future<void> _promptSavePreset(BuildContext context) async {
    final initialName = _isCustomPresetName(config.presetName)
        ? config.presetName
        : '';
    final savedName = await showDialog<String>(
      context: context,
      builder: (_) => _SaveEqualizerPresetDialog(initialName: initialName),
    );
    if (savedName != null && savedName.trim().isNotEmpty) {
      onSaveCustomPreset(savedName.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final customNames = <String>[
      for (final p in customPresets) p.name,
    ];
    final presetOptions = <String>[
      ...EqualizerPresets.names,
      for (final name in customNames)
        if (!EqualizerPresets.names.contains(name) &&
            name != EqualizerPresets.custom)
          name,
      EqualizerPresets.custom,
    ];
    final currentPreset = presetOptions.contains(config.presetName)
        ? config.presetName
        : EqualizerPresets.custom;
    final selectedIsCustom = _isCustomPresetName(currentPreset);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.slidersVertical,
                size: 18,
                color: config.enabled ? c.accent : c.dim,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.eq10Band,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      config.enabled
                          ? (config.preampDb.abs() >= 0.05
                                ? context.l10n.plrEqActivePresetWithPreamp(
                                    localizedEqualizerPresetName(
                                      context.l10n,
                                      currentPreset,
                                    ),
                                    _formatSignedDb(config.preampDb),
                                  )
                                : context.l10n.plrEqActivePreset(
                                    localizedEqualizerPresetName(
                                      context.l10n,
                                      currentPreset,
                                    ),
                                  ))
                          : context.l10n.plrEqOffSummary,
                      style: TextStyle(color: c.dim, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Switch(
                key: const Key('eq-enable-switch'),
                value: config.enabled,
                onChanged: (enabled) {
                  AppHaptics.selection();
                  onChanged(config.copyWith(enabled: enabled));
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 210,
                child: DropdownButtonFormField<String>(
                  key: ValueKey('eq-preset-$currentPreset-${customPresets.length}'),
                  initialValue: currentPreset,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.l10n.eqPreset,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: [
                    for (final name in presetOptions)
                      DropdownMenuItem<String>(
                        value: name,
                        child: Text(
                          localizedEqualizerPresetName(context.l10n, name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (preset) {
                    if (preset == null) return;
                    AppHaptics.selection();
                    if (preset == EqualizerPresets.custom) {
                      onChanged(
                        config.copyWith(presetName: EqualizerPresets.custom),
                      );
                    } else {
                      onChanged(
                        EqualizerConfig.fromPreset(
                          preset,
                          enabled: config.enabled,
                          customPresets: customPresets,
                        ),
                      );
                    }
                  },
                ),
              ),
              OutlinedButton.icon(
                key: const Key('eq-save-preset-btn'),
                onPressed: () => unawaited(_promptSavePreset(context)),
                icon: const Icon(LucideIcons.save, size: 14),
                label: Text(context.l10n.eqSavePreset),
              ),
              if (selectedIsCustom)
                OutlinedButton.icon(
                  key: const Key('eq-delete-preset-btn'),
                  onPressed: () {
                    AppHaptics.selection();
                    onDeleteCustomPreset(currentPreset);
                  },
                  icon: Icon(LucideIcons.trash2, size: 14, color: c.err),
                  label: Text(
                    context.l10n.commonDelete,
                    style: TextStyle(color: c.err),
                  ),
                ),
              OutlinedButton.icon(
                key: const Key('eq-reset-btn'),
                onPressed: () {
                  AppHaptics.selection();
                  onChanged(EqualizerConfig.flat(enabled: config.enabled));
                },
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
                label: Text(context.l10n.commonReset),
              ),
            ],
          ),
          if (customPresets.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final preset in customPresets)
                  InputChip(
                    label: Text(preset.name),
                    selected:
                        config.presetName.toLowerCase() ==
                        preset.name.toLowerCase(),
                    onSelected: (_) {
                      AppHaptics.selection();
                      onChanged(
                        EqualizerConfig.fromPreset(
                          preset.name,
                          enabled: config.enabled,
                          customPresets: customPresets,
                        ),
                      );
                    },
                    onDeleted: () {
                      AppHaptics.selection();
                      onDeleteCustomPreset(preset.name);
                    },
                    deleteIcon: const Icon(LucideIcons.x, size: 14),
                    deleteButtonTooltipMessage: context.l10n
                        .plrEqDeletePresetTooltip(preset.name),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Opacity(
            opacity: config.enabled ? 1.0 : 0.45,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      context.l10n.eqPreamp,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _formatSignedDb(config.preampDb),
                      style: TextStyle(
                        color: config.preampDb.abs() >= 0.05 ? c.accent : c.dim,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (config.preampDb.abs() >= 0.05) ...[
                      const SizedBox(width: 6),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: config.enabled
                            ? () => onChanged(config.withPreampDb(0.0))
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          child: Icon(
                            LucideIcons.rotateCcw,
                            size: 13,
                            color: c.dim,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                  ),
                  child: Slider(
                    key: const Key('eq-preamp-slider'),
                    value: config.preampDb.clamp(
                      kEqualizerMinPreampDb,
                      kEqualizerMaxPreampDb,
                    ),
                    min: kEqualizerMinPreampDb,
                    max: kEqualizerMaxPreampDb,
                    divisions: 48,
                    label: _formatSignedDb(config.preampDb),
                    onChanged: config.enabled
                        ? (v) => onChanged(config.withPreampDb(v))
                        : null,
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 158,
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: math.max(constraints.maxWidth, 440),
                        height: 158,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < kEqualizerBandCount; i++)
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      _formatBandDb(config.bandGainsDb[i]),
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable Audiophile DSP & Playback Power Tools panel.
class AudioDspControlsPanel extends StatelessWidget {
  const AudioDspControlsPanel({
    super.key,
    required this.dspConfig,
    required this.onExclusiveModeChanged,
    required this.onSkipSilenceChanged,
    required this.onMonoDownmixChanged,
    required this.onStereoBalanceChanged,
    required this.onPitchSemitonesChanged,
    this.horizontalPadding = 16,
  });

  final AudioDspConfig dspConfig;
  final ValueChanged<bool> onExclusiveModeChanged;
  final ValueChanged<bool> onSkipSilenceChanged;
  final ValueChanged<bool> onMonoDownmixChanged;
  final ValueChanged<double> onStereoBalanceChanged;
  final ValueChanged<double> onPitchSemitonesChanged;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDesktop = _isDesktopPlatform();
    final isAndroid = _isAndroidPlatform();
    final isIos = _isIosPlatform();
    final supportsSkipSilence = isDesktop || isAndroid;
    final supportsMonoAndBalance = isDesktop || kIsWeb || isIos;
    final supportsPitch = isDesktop || isAndroid || isIos;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.eqAudiophileDsp,
            style: TextStyle(
              color: c.dim,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          if (isDesktop) ...[
            _DspSwitchTile(
              key: const Key('dsp-exclusive-mode-switch'),
              icon: LucideIcons.cpu,
              title: context.l10n.eqExclusiveMode,
              subtitle: context.l10n.eqExclusiveModeSubtitle,
              value: dspConfig.audioExclusiveMode,
              onChanged: onExclusiveModeChanged,
            ),
            if (dspConfig.audioExclusiveMode) ...[
              const SizedBox(height: 6),
              Container(
                key: const Key('dsp-exclusive-mode-notice'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: c.accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.accent.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        LucideIcons.info,
                        size: 15,
                        color: c.accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.eqExclusiveModeBypassNotice,
                            style: TextStyle(
                              color: c.text,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                          if (_isLinuxPlatform()) ...[
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.eqExclusiveModeLinuxHint,
                              style: TextStyle(
                                color: c.dim,
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
            ],
          ],
          AnimatedOpacity(
            duration: const Duration(milliseconds: 160),
            opacity: isDesktop && dspConfig.audioExclusiveMode ? 0.55 : 1.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
          if (supportsSkipSilence)
            _DspSwitchTile(
              key: const Key('dsp-skip-silence-switch'),
              icon: LucideIcons.fastForward,
              title: context.l10n.eqSkipSilence,
              subtitle: isDesktop
                  ? context.l10n.plrEqSkipSilenceSubtitleActive
                  : context.l10n.plrEqSkipSilenceSubtitleInactive,
              value: dspConfig.skipSilence,
              onChanged: onSkipSilenceChanged,
            ),
          if (supportsMonoAndBalance) ...[
            _DspSwitchTile(
              key: const Key('dsp-mono-downmix-switch'),
              icon: LucideIcons.audioWaveform,
              title: context.l10n.eqMonoDownmix,
              subtitle: context.l10n.eqMonoDownmixSubtitle,
              value: dspConfig.monoDownmix,
              onChanged: onMonoDownmixChanged,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  LucideIcons.scale,
                  size: 16,
                  color: dspConfig.stereoBalance.abs() >= 0.02
                      ? c.accent
                      : c.dim,
                ),
                const SizedBox(width: 8),
                Text(
                  context.l10n.eqStereoBalance,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Text(
                  _formatBalance(context.l10n, dspConfig.stereoBalance),
                  style: TextStyle(
                    color: dspConfig.stereoBalance.abs() >= 0.02
                        ? c.accent
                        : c.dim,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (dspConfig.stereoBalance.abs() >= 0.02) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => onStereoBalanceChanged(0.0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Icon(
                        LucideIcons.rotateCcw,
                        size: 13,
                        color: c.dim,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Slider(
              key: const Key('dsp-stereo-balance-slider'),
              value: dspConfig.stereoBalance.clamp(-1.0, 1.0),
              min: -1.0,
              max: 1.0,
              divisions: 40,
              label: _formatBalance(context.l10n, dspConfig.stereoBalance),
              onChanged: onStereoBalanceChanged,
            ),
          ],
          if (supportsPitch) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  LucideIcons.music2,
                  size: 16,
                  color: dspConfig.pitchSemitones.abs() >= 0.05
                      ? c.accent
                      : c.dim,
                ),
                const SizedBox(width: 8),
                Text(
                  context.l10n.eqPitchShift,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Text(
                  _formatSemitones(dspConfig.pitchSemitones),
                  style: TextStyle(
                    color: dspConfig.pitchSemitones.abs() >= 0.05
                        ? c.accent
                        : c.dim,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (dspConfig.pitchSemitones.abs() >= 0.05) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => onPitchSemitonesChanged(0.0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      child: Icon(
                        LucideIcons.rotateCcw,
                        size: 13,
                        color: c.dim,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            Slider(
              key: const Key('dsp-pitch-slider'),
              value: dspConfig.pitchSemitones.clamp(
                kMinPitchSemitones,
                kMaxPitchSemitones,
              ),
              min: kMinPitchSemitones,
              max: kMaxPitchSemitones,
              divisions: 24,
              label: _formatSemitones(dspConfig.pitchSemitones),
              onChanged: onPitchSemitonesChanged,
            ),
          ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DspSwitchTile extends StatelessWidget {
  const _DspSwitchTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 17, color: value ? c.accent : c.dim),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(color: c.dim, fontSize: 11.5),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: (v) {
              AppHaptics.selection();
              onChanged(v);
            },
          ),
        ],
      ),
    );
  }
}

class _SaveEqualizerPresetDialog extends StatefulWidget {
  const _SaveEqualizerPresetDialog({required this.initialName});

  final String initialName;

  @override
  State<_SaveEqualizerPresetDialog> createState() =>
      _SaveEqualizerPresetDialogState();
}

class _SaveEqualizerPresetDialogState
    extends State<_SaveEqualizerPresetDialog> {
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
      title: Text(context.l10n.eqSavePresetTitle),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        maxLength: 36,
        decoration: InputDecoration(
          hintText: context.l10n.plrEqPresetNameHint,
          helperText: context.l10n.eqSavePresetSubtitle,
        ),
        onSubmitted: (v) {
          final trimmed = v.trim();
          if (trimmed.isNotEmpty) {
            Navigator.of(context).pop(trimmed);
          }
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final trimmed = _ctrl.text.trim();
            if (trimmed.isNotEmpty) {
              Navigator.of(context).pop(trimmed);
            }
          },
          child: Text(context.l10n.commonSave),
        ),
      ],
    );
  }
}
