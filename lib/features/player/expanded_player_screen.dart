import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/queue_engine.dart';
import '../../core/downloads/download_manager.dart';
import '../../core/lyrics/lyrics_engine.dart';
import '../../core/theme/ambience.dart';
import '../../core/theme/display_topology.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../sessions/sessions_sheet.dart';
import '../shares/shares_sheet.dart';
import 'cast_sheet.dart';
import 'lyrics_view.dart';
import 'player_widgets.dart';

class ExpandedPlayerOverlay extends ConsumerStatefulWidget {
  const ExpandedPlayerOverlay({super.key});

  @override
  ConsumerState<ExpandedPlayerOverlay> createState() =>
      _ExpandedPlayerOverlayState();
}

class _ExpandedPlayerOverlayState extends ConsumerState<ExpandedPlayerOverlay> {
  static const _inactivityTimeout = Duration(seconds: 3);

  int? _compactSection; // null = cover, 0 = Queue, 1 = Lyrics
  late int _wideRightTab; // 0 = Queue, 1 = Lyrics
  bool _controlsVisible = true;
  Timer? _inactivityTimer;
  final ValueNotifier<double> _dragOffsetY = ValueNotifier(0);

  @override
  void initState() {
    super.initState();
    final defaultTab = ref.read(settingsProvider).expandedDefaultPanelTab;
    _wideRightTab = defaultTab == 'lyrics' ? 1 : 0;
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    _dragOffsetY.dispose();
    super.dispose();
  }

  void _handleVerticalDragUpdate(DragUpdateDetails d) {
    final next = (_dragOffsetY.value + d.delta.dy).clamp(0.0, 420.0);
    _dragOffsetY.value = next;
  }

  void _handleVerticalDragEnd(DragEndDetails d, {required bool isWide}) {
    final dy = _dragOffsetY.value;
    final velocity = d.primaryVelocity ?? 0;
    _dragOffsetY.value = 0;
    if (dy > 105 || velocity > 550) {
      if (!isWide && _compactSection != null) {
        setState(() => _compactSection = null);
      } else {
        ref.read(playerSurfaceProvider.notifier).collapseToMini();
      }
    }
  }

  void _onUserActivity({required bool fullscreen}) {
    if (!fullscreen) {
      if (!_controlsVisible) {
        setState(() => _controlsVisible = true);
      }
      _inactivityTimer?.cancel();
      return;
    }
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer(_inactivityTimeout, () {
      if (mounted && _controlsVisible) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final layoutCfg = ref.watch(
      settingsProvider.select(
        (s) => (
          ambienceStyle: s.ambienceStyle,
          layout: s.expandedPlayerLayout,
          showAudioSpecs: s.expandedShowAudioSpecs,
          showBottomBar: s.expandedShowBottomBar,
          showSidePanel: s.expandedShowSidePanel,
          defaultPanelTab: s.expandedDefaultPanelTab,
          showVisualizer: s.expandedShowVisualizer,
        ),
      ),
    );
    ref.listen<String>(
      settingsProvider.select((s) => s.expandedDefaultPanelTab),
      (prev, next) {
        if (prev != next) {
          setState(() => _wideRightTab = next == 'lyrics' ? 1 : 0);
        }
      },
    );
    ref.listen<PlayerSurfaceMode>(playerSurfaceProvider, (prev, next) {
      if (next != PlayerSurfaceMode.fullscreen) {
        _inactivityTimer?.cancel();
        if (!_controlsVisible) {
          setState(() => _controlsVisible = true);
        }
      }
    });
    final isDockedSpecs = layoutCfg.layout == 'docked_specs';
    final showRightPanel = layoutCfg.showSidePanel;
    final showBottomBar = layoutCfg.showBottomBar;
    final surface = ref.watch(playerSurfaceProvider);
    final fullscreen = surface == PlayerSurfaceMode.fullscreen;
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final lastError = ref.watch(playbackProvider.select((s) => s.lastError));
    final sleepTimerActive = ref.watch(
      playbackProvider.select((s) => s.sleepTimer.isActive),
    );
    final playbackSpeed = ref.watch(
      playbackProvider.select((s) => s.playbackSpeed),
    );
    final isSpeedLocked = ref.watch(
      playbackProvider.select((s) => s.isPlaybackSpeedLockedBySession),
    );
    final paletteAsync = ref.watch(playerAmbiencePaletteProvider);
    final palette =
        paletteAsync.asData?.value ?? AmbiencePalette(c.accent, c.elevated);
    final dynamicAccent =
        paletteAsync.asData?.value?.controlsColor(c.isLight) ?? c.accent;
    final topology = DisplayTopology.of(context);
    final width = topology.screenSize.width;
    final isWide = width >= 720;
    final chromeVisible = !fullscreen || _controlsVisible;
    final showLyricsOptions =
        (topology.isBookMode && _wideRightTab == 1) ||
        (topology.isTabletopMode && _compactSection == 1) ||
        (!topology.isBookMode &&
            !topology.isTabletopMode &&
            ((isWide && _wideRightTab == 1 && showRightPanel) ||
                (!isWide &&
                    isDockedSpecs &&
                    _wideRightTab == 1 &&
                    showRightPanel) ||
                (!isWide && !isDockedSpecs && _compactSection == 1)));

    if (track == null) {
      return const SizedBox.shrink();
    }

    Widget buildHeader({required bool compactDragTarget}) => GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: _handleVerticalDragUpdate,
      onVerticalDragEnd: (d) =>
          _handleVerticalDragEnd(d, isWide: !compactDragTarget),
      onVerticalDragCancel: () => _dragOffsetY.value = 0,
      child: AnimatedOpacity(
        opacity: chromeVisible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 420),
        child: IgnorePointer(
          ignoring: !chromeVisible,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (compactDragTarget)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.text.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              _PlayerHeader(
                track: track,
                fullscreen: fullscreen,
                isWide: isWide && !topology.isTabletopMode,
                compactSection: (isDockedSpecs || topology.isBookMode)
                    ? null
                    : _compactSection,
                showRightPanel: showRightPanel,
                showLyricsOptions: showLyricsOptions,
                sleepTimerActive: sleepTimerActive,
                playbackSpeed: playbackSpeed,
                isSpeedLockedBySession: isSpeedLocked,
                dynamicAccent: dynamicAccent,
                onCollapse: () {
                  if (!isDockedSpecs &&
                      !topology.isBookMode &&
                      _compactSection != null &&
                      (!isWide || topology.isTabletopMode)) {
                    setState(() => _compactSection = null);
                    return;
                  }
                  ref.read(playerSurfaceProvider.notifier).collapseToMini();
                },
                onToggleRightPanel: () => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setExpandedShowSidePanel(!showRightPanel),
                ),
                onToggleFullscreen: () => ref
                    .read(playerSurfaceProvider.notifier)
                    .toggleFullscreen(),
                onOpenLyricsOptions: () =>
                    showLyricsOptionsDialog(context, ref, trackId: track.id),
                onOpenQuality: () => showQualityPicker(context, ref),
                onOpenSleepTimer: () => showSleepAndSpeedSheet(context, ref),
                onOpenLayoutCustomizer: () =>
                    _showLayoutCustomizerSheet(context),
              ),
            ],
          ),
        ),
      ),
    );

    Widget buildErrorBanner() => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.spaceLg,
        vertical: 4,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: c.err.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          border: Border.all(color: c.err.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.circleAlert, size: 16, color: c.err),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                lastError!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: c.text),
              ),
            ),
            IconButton(
              tooltip: 'Dismiss error',
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  ref.read(playbackControllerProvider).dismissError(),
              icon: Icon(LucideIcons.x, size: 15, color: c.dim),
            ),
          ],
        ),
      ),
    );

    final Widget overlayBody = topology.isTabletopMode
        ? _TabletopSplitBody(
            topology: topology,
            header: buildHeader(compactDragTarget: true),
            errorBanner: lastError != null ? buildErrorBanner() : null,
            track: track,
            compactSection: _compactSection,
            dynamicAccent: dynamicAccent,
            showAudioSpecs: layoutCfg.showAudioSpecs,
            showVisualizer: layoutCfg.showVisualizer,
            showBottomBar: showBottomBar,
            controlsVisible: !fullscreen || chromeVisible,
            onToggleQueue: () => setState(
              () => _compactSection = _compactSection == 0 ? null : 0,
            ),
            onToggleLyrics: () => setState(
              () => _compactSection = _compactSection == 1 ? null : 1,
            ),
          )
        : SafeArea(
            child: Column(
              children: [
                buildHeader(compactDragTarget: !isWide && !topology.isBookMode),
                if (lastError != null) buildErrorBanner(),
                Expanded(
                  child: topology.isBookMode
                      ? _BookModeBody(
                          topology: topology,
                          track: track,
                          fullscreen: fullscreen,
                          controlsVisible: chromeVisible,
                          rightTab: _wideRightTab,
                          dynamicAccent: dynamicAccent,
                          showAudioSpecs: layoutCfg.showAudioSpecs,
                          showVisualizer: layoutCfg.showVisualizer,
                          showInlineControls: !showBottomBar,
                          onSelectTab: (tab) =>
                              setState(() => _wideRightTab = tab),
                        )
                      : isWide
                      ? (isDockedSpecs
                            ? _WideDockedSpecsBody(
                                track: track,
                                fullscreen: fullscreen,
                                showRightPanel: showRightPanel,
                                controlsVisible: chromeVisible,
                                rightTab: _wideRightTab,
                                dynamicAccent: dynamicAccent,
                                showAudioSpecs: layoutCfg.showAudioSpecs,
                                showVisualizer: layoutCfg.showVisualizer,
                                showInlineControls: !showBottomBar,
                                onSelectTab: (tab) =>
                                    setState(() => _wideRightTab = tab),
                              )
                            : _WideSplitBody(
                                track: track,
                                fullscreen: fullscreen,
                                showRightPanel: showRightPanel,
                                controlsVisible: chromeVisible,
                                rightTab: _wideRightTab,
                                dynamicAccent: dynamicAccent,
                                showAudioSpecs: layoutCfg.showAudioSpecs,
                                showVisualizer: layoutCfg.showVisualizer,
                                showInlineControls: !showBottomBar,
                                onSelectTab: (tab) =>
                                    setState(() => _wideRightTab = tab),
                              ))
                      : (isDockedSpecs
                            ? _CompactDockedSpecsBody(
                                track: track,
                                showRightPanel: showRightPanel,
                                rightTab: _wideRightTab,
                                dynamicAccent: dynamicAccent,
                                showAudioSpecs: layoutCfg.showAudioSpecs,
                                showVisualizer: layoutCfg.showVisualizer,
                                showInlineControls: !showBottomBar,
                                onSelectTab: (tab) =>
                                    setState(() => _wideRightTab = tab),
                              )
                            : AnimatedSwitcher(
                                duration: const Duration(milliseconds: 280),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, anim) =>
                                    SlideTransition(
                                      position: Tween<Offset>(
                                        begin: const Offset(0, 0.14),
                                        end: Offset.zero,
                                      ).animate(anim),
                                      child: FadeTransition(
                                        opacity: anim,
                                        child: child,
                                      ),
                                    ),
                                child: switch (_compactSection) {
                                  0 => const RepaintBoundary(
                                    key: ValueKey('compact-queue'),
                                    child: QueuePanel(),
                                  ),
                                  1 => const RepaintBoundary(
                                    key: ValueKey('compact-lyrics'),
                                    child: LyricsView(),
                                  ),
                                  _ => GestureDetector(
                                    key: const ValueKey('compact-cover'),
                                    behavior: HitTestBehavior.translucent,
                                    onVerticalDragUpdate:
                                        _handleVerticalDragUpdate,
                                    onVerticalDragEnd: (d) =>
                                        _handleVerticalDragEnd(
                                          d,
                                          isWide: false,
                                        ),
                                    onVerticalDragCancel: () =>
                                        _dragOffsetY.value = 0,
                                    child: _CompactCoverBody(
                                      track: track,
                                      dynamicAccent: dynamicAccent,
                                      showAudioSpecs: layoutCfg.showAudioSpecs,
                                      showVisualizer: layoutCfg.showVisualizer,
                                      showInlineControls: !showBottomBar,
                                      onOpenQueue: () =>
                                          setState(() => _compactSection = 0),
                                      onOpenLyrics: () =>
                                          setState(() => _compactSection = 1),
                                    ),
                                  ),
                                },
                              )),
                ),
                if (showBottomBar)
                  _DockedBottomTransportBar(
                    track: track,
                    isWide: isWide || topology.isBookMode,
                    controlsVisible: !fullscreen || chromeVisible,
                    dynamicAccent: dynamicAccent,
                  ),
              ],
            ),
          );

    return MouseRegion(
      cursor: (fullscreen && !chromeVisible)
          ? SystemMouseCursors.none
          : SystemMouseCursors.basic,
      onEnter: (_) => _onUserActivity(fullscreen: fullscreen),
      onHover: (_) => _onUserActivity(fullscreen: fullscreen),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _onUserActivity(fullscreen: fullscreen),
        child: ValueListenableBuilder<double>(
          valueListenable: _dragOffsetY,
          builder: (context, dragY, overlayChild) => Transform.translate(
            offset: Offset(0, dragY),
            child: overlayChild,
          ),
          child: RepaintBoundary(
            child: Material(
              color: c.bg,
              child: AmbienceBackdrop(
                style: layoutCfg.ambienceStyle,
                palette: palette,
                isDesktop: width > AppLayoutClass.mediumMax,
                fullBleed: true,
                child: overlayBody,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerHeader extends ConsumerWidget {
  const _PlayerHeader({
    required this.track,
    required this.fullscreen,
    required this.isWide,
    required this.compactSection,
    required this.showRightPanel,
    required this.showLyricsOptions,
    required this.sleepTimerActive,
    required this.playbackSpeed,
    required this.isSpeedLockedBySession,
    required this.dynamicAccent,
    required this.onCollapse,
    required this.onToggleRightPanel,
    required this.onToggleFullscreen,
    required this.onOpenLyricsOptions,
    required this.onOpenQuality,
    required this.onOpenSleepTimer,
    required this.onOpenLayoutCustomizer,
  });

  final Track track;
  final bool fullscreen;
  final bool isWide;
  final int? compactSection;
  final bool showRightPanel;
  final bool showLyricsOptions;
  final bool sleepTimerActive;
  final double playbackSpeed;
  final bool isSpeedLockedBySession;
  final Color dynamicAccent;
  final VoidCallback onCollapse;
  final VoidCallback onToggleRightPanel;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onOpenLyricsOptions;
  final VoidCallback onOpenQuality;
  final VoidCallback onOpenSleepTimer;
  final VoidCallback onOpenLayoutCustomizer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final showTrackBanner = !isWide && compactSection != null;
    final playing = showTrackBanner
        ? ref.watch(playbackProvider.select((s) => s.playing))
        : false;
    final offsetActive = showLyricsOptions
        ? ref.watch(lyricsTimingOffsetProvider.select((o) => o != 0))
        : false;
    final (_, isCastConnected, _, castDeviceName) = ref.watch(
      castProvider.select(
        (c) => (
          c.isSupported,
          c.isConnected,
          c.connectionPhase,
          c.connectedDevice?.name,
        ),
      ),
    );
    final (sessionsSupported, isRemoteControlling, sessionHighlightActive) =
        ref.watch(
          sharedSessionProvider.select(
            (s) => (s.supported, s.isRemoteControlling, s.isHighlightActive),
          ),
        );

    final isNarrowHeader = !isWide && MediaQuery.sizeOf(context).width < 480;
    final compactIconConstraints = !isWide
        ? const BoxConstraints(minWidth: 36, minHeight: 36)
        : null;
    final compactIconPadding = !isWide ? EdgeInsets.zero : null;
    final compactIconStyle = !isWide
        ? IconButton.styleFrom(
            minimumSize: const Size(36, 36),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          )
        : null;

    Widget buildNarrowOverflowMenu({required bool includeSleepAndSessions}) {
      return PopupMenuButton<String>(
        tooltip: 'Player options',
        padding: EdgeInsets.zero,
        icon: Icon(
          LucideIcons.ellipsisVertical,
          size: 18,
          color: c.text.withValues(alpha: 0.85),
        ),
        onSelected: (value) {
          switch (value) {
            case 'sleep_speed':
              onOpenSleepTimer();
            case 'sessions':
              unawaited(showSessionsSheet(context, ref));
            case 'quality':
              onOpenQuality();
            case 'layout':
              onOpenLayoutCustomizer();
          }
        },
        itemBuilder: (context) => [
          if (includeSleepAndSessions)
            PopupMenuItem<String>(
              value: 'sleep_speed',
              child: Row(
                children: [
                  Icon(
                    LucideIcons.timer,
                    size: 17,
                    color: (sleepTimerActive || playbackSpeed != 1.0)
                        ? dynamicAccent
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    playbackSpeed != 1.0
                        ? 'Speed (${playbackSpeed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}x) & Sleep timer'
                        : 'Speed & Sleep timer',
                  ),
                ],
              ),
            ),
          if (includeSleepAndSessions && sessionsSupported)
            PopupMenuItem<String>(
              value: 'sessions',
              child: Row(
                children: [
                  Icon(
                    isRemoteControlling
                        ? LucideIcons.monitorSpeaker
                        : LucideIcons.users,
                    size: 17,
                    color: sessionHighlightActive ? dynamicAccent : null,
                  ),
                  const SizedBox(width: 10),
                  const Text('Listening Sessions'),
                ],
              ),
            ),
          const PopupMenuItem<String>(
            value: 'quality',
            child: Row(
              children: [
                Icon(LucideIcons.audioLines, size: 17),
                SizedBox(width: 10),
                Text('Streaming quality'),
              ],
            ),
          ),
          const PopupMenuItem<String>(
            value: 'layout',
            child: Row(
              children: [
                Icon(LucideIcons.slidersHorizontal, size: 17),
                SizedBox(width: 10),
                Text('Customize layout'),
              ],
            ),
          ),
        ],
      );
    }

    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceMd),
        child: showTrackBanner
            ? Row(
                children: [
                  IconButton(
                    tooltip: 'Back to player',
                    constraints: compactIconConstraints,
                    padding: compactIconPadding,
                    style: compactIconStyle,
                    onPressed: onCollapse,
                    icon: Icon(
                      LucideIcons.chevronLeft,
                      size: 22,
                      color: c.text,
                    ),
                  ),
                  CoverArtView(
                    coverIdOrUrl: trackCoverId(track),
                    size: 38,
                    radius: 7,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                        if (track.formattedArtist.isNotEmpty)
                          Text(
                            track.formattedArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: c.text.withValues(alpha: 0.72),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: playing ? 'Pause' : 'Play',
                    visualDensity: VisualDensity.compact,
                    constraints: compactIconConstraints,
                    padding: compactIconPadding,
                    style: compactIconStyle,
                    onPressed: () =>
                        ref.read(playbackControllerProvider).togglePlayPause(),
                    icon: Icon(
                      playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 22,
                      color: c.text,
                    ),
                  ),
                  if (showLyricsOptions)
                    IconButton(
                      tooltip: 'Lyrics timing & options',
                      visualDensity: VisualDensity.compact,
                      constraints: compactIconConstraints,
                      padding: compactIconPadding,
                      style: compactIconStyle,
                      onPressed: onOpenLyricsOptions,
                      icon: Icon(
                        LucideIcons.clock,
                        size: 18,
                        color: offsetActive
                            ? dynamicAccent
                            : c.text.withValues(alpha: 0.8),
                      ),
                    ),
                  if (isNarrowHeader)
                    buildNarrowOverflowMenu(includeSleepAndSessions: false)
                  else ...[
                    IconButton(
                      tooltip: 'Streaming quality',
                      visualDensity: VisualDensity.compact,
                      constraints: compactIconConstraints,
                      padding: compactIconPadding,
                      style: compactIconStyle,
                      onPressed: onOpenQuality,
                      icon: Icon(
                        LucideIcons.audioLines,
                        size: 18,
                        color: c.text.withValues(alpha: 0.8),
                      ),
                    ),
                    Tooltip(
                      message: 'Customize layout',
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: compactIconConstraints,
                        padding: compactIconPadding,
                        style: compactIconStyle,
                        onPressed: onOpenLayoutCustomizer,
                        icon: Icon(
                          LucideIcons.slidersHorizontal,
                          size: 18,
                          color: c.text.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ],
                ],
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: NavigationToolbar(
                  centerMiddle: true,
                  middleSpacing: 8,
                  leading: IconButton(
                    tooltip: 'Collapse player (Esc)',
                    constraints: compactIconConstraints,
                    padding: compactIconPadding,
                    style: compactIconStyle,
                    onPressed: onCollapse,
                    icon: Icon(
                      LucideIcons.chevronDown,
                      size: 22,
                      color: c.text,
                    ),
                  ),
                  middle: InkWell(
                    onTap: isCastConnected
                        ? () => showCastSheet(context, ref)
                        : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: Text(
                        isCastConnected && castDeviceName != null
                            ? 'CASTING · ${castDeviceName.toUpperCase()}'
                            : 'NOW PLAYING',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: isCastConnected
                              ? dynamicAccent
                              : c.text.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showLyricsOptions)
                        IconButton(
                          tooltip: 'Lyrics timing & options',
                          constraints: compactIconConstraints,
                          padding: compactIconPadding,
                          style: compactIconStyle,
                          onPressed: onOpenLyricsOptions,
                          icon: Icon(
                            LucideIcons.clock,
                            size: 18,
                            color: offsetActive
                                ? dynamicAccent
                                : c.text.withValues(alpha: 0.8),
                          ),
                        ),
                      if (isNarrowHeader) ...[
                        if (playbackSpeed != 1.0 || sleepTimerActive)
                          _SpeedPillButton(
                            speed: playbackSpeed,
                            lockedBySession: isSpeedLockedBySession,
                            accentColor: dynamicAccent,
                            onTap: onOpenSleepTimer,
                          ),
                        buildNarrowOverflowMenu(includeSleepAndSessions: true),
                      ] else ...[
                        _SpeedPillButton(
                          speed: playbackSpeed,
                          lockedBySession: isSpeedLockedBySession,
                          accentColor: dynamicAccent,
                          onTap: onOpenSleepTimer,
                        ),
                        const SizedBox(width: 4),
                        _SleepTimerButton(
                          isActive: sleepTimerActive,
                          accentColor: dynamicAccent,
                          compact: !isWide,
                          onTap: onOpenSleepTimer,
                        ),
                        if (sessionsSupported)
                          IconButton(
                            tooltip: 'Listening Sessions',
                            constraints: compactIconConstraints,
                            padding: compactIconPadding,
                            style: compactIconStyle,
                            onPressed: () =>
                                unawaited(showSessionsSheet(context, ref)),
                            icon: Icon(
                              isRemoteControlling
                                  ? LucideIcons.monitorSpeaker
                                  : LucideIcons.users,
                              size: 18,
                              color: sessionHighlightActive
                                  ? dynamicAccent
                                  : c.text.withValues(alpha: 0.8),
                            ),
                          ),
                        IconButton(
                          tooltip: 'Streaming quality',
                          constraints: compactIconConstraints,
                          padding: compactIconPadding,
                          style: compactIconStyle,
                          onPressed: onOpenQuality,
                          icon: Icon(
                            LucideIcons.audioLines,
                            size: 18,
                            color: c.text.withValues(alpha: 0.8),
                          ),
                        ),
                        Tooltip(
                          message: 'Customize layout',
                          child: IconButton(
                            constraints: compactIconConstraints,
                            padding: compactIconPadding,
                            style: compactIconStyle,
                            onPressed: onOpenLayoutCustomizer,
                            icon: Icon(
                              LucideIcons.slidersHorizontal,
                              size: 18,
                              color: c.text.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ],
                      if (isWide) ...[
                        IconButton(
                          tooltip: showRightPanel
                              ? 'Hide right panel'
                              : 'Show right panel',
                          onPressed: onToggleRightPanel,
                          icon: Icon(
                            showRightPanel
                                ? LucideIcons.panelRightClose
                                : LucideIcons.panelRightOpen,
                            size: 18,
                            color: showRightPanel ? c.text : dynamicAccent,
                          ),
                        ),
                        IconButton(
                          tooltip: fullscreen
                              ? 'Exit fullscreen (F)'
                              : 'Fullscreen (F)',
                          onPressed: onToggleFullscreen,
                          icon: Icon(
                            fullscreen
                                ? LucideIcons.minimize2
                                : LucideIcons.maximize2,
                            size: 18,
                            color: c.text,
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

class _WideSplitBody extends ConsumerWidget {
  const _WideSplitBody({
    required this.track,
    required this.fullscreen,
    required this.showRightPanel,
    required this.controlsVisible,
    required this.rightTab,
    required this.dynamicAccent,
    required this.showAudioSpecs,
    required this.showVisualizer,
    required this.showInlineControls,
    required this.onSelectTab,
  });

  final Track track;
  final bool fullscreen;
  final bool showRightPanel;
  final bool controlsVisible;
  final int rightTab;
  final Color dynamicAccent;
  final bool showAudioSpecs;
  final bool showVisualizer;
  final bool showInlineControls;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    final lyricsAsync = ref.watch(trackLyricsProvider(track.id));
    final entries = lyricsAsync.asData?.value;
    final preferredEntry = entries == null
        ? null
        : selectPreferredLyrics(entries);
    final noLyricsLoaded =
        !lyricsAsync.isLoading &&
        (entries == null ||
            entries.isEmpty ||
            preferredEntry == null ||
            prepareLyrics(preferredEntry).mode == LyricsMode.none);
    final isFullscreenLyrics = fullscreen && rightTab == 1;
    final autoHideEmptyFullscreen =
        isFullscreenLyrics && noLyricsLoaded && !controlsVisible;
    final effectiveShowRightPanel = showRightPanel && !autoHideEmptyFullscreen;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        fullscreen ? AppTokens.space2xl : AppTokens.spaceXl,
        AppTokens.spaceSm,
        fullscreen ? AppTokens.space2xl : AppTokens.spaceXl,
        showInlineControls ? AppTokens.spaceXl : AppTokens.spaceMd,
      ),
      child: LayoutBuilder(
        builder: (context, outerBox) {
          final gap = fullscreen ? 32.0 : 28.0;
          const minLeftWidth = 280.0;
          final maxPanelWidth = math.max(
            0.0,
            outerBox.maxWidth - minLeftWidth - gap,
          );
          final canShowSidePanel =
              effectiveShowRightPanel && maxPanelWidth >= 260.0;
          final baseLeftWidth = (outerBox.maxWidth * (fullscreen ? 0.34 : 0.36))
              .clamp(minLeftWidth, 560.0);
          final targetPanelWidth = (outerBox.maxWidth - baseLeftWidth - gap)
              .clamp(260.0, math.max(260.0, maxPanelWidth))
              .toDouble();
          final rightPanelChild = _SplitRightPanel(
            queueCount: queueCount,
            rightTab: rightTab,
            isFullscreenLyrics: isFullscreenLyrics,
            fullscreen: fullscreen,
            controlsVisible: controlsVisible,
            dynamicAccent: dynamicAccent,
            onSelectTab: onSelectTab,
          );

          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final maxCover = fullscreen ? 580.0 : 500.0;
                    final controlsWidth = math.min(
                      box.maxWidth * 0.92,
                      fullscreen ? 560.0 : 500.0,
                    );
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: LayoutBuilder(
                              builder: (context, coverBox) {
                                final coverDim = math
                                    .min(
                                      coverBox.maxHeight,
                                      math.min(
                                        box.maxWidth * 0.84,
                                        maxCover,
                                      ),
                                    )
                                    .clamp(110.0, maxCover);
                                return RepaintBoundary(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.radiusXl,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.48,
                                          ),
                                          blurRadius: 44,
                                          offset: const Offset(0, 18),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.radiusXl,
                                      ),
                                      child: SizedBox(
                                        width: coverDim,
                                        height: coverDim,
                                        child: QueueTrackPager(
                                          emptyBuilder: (_) => CoverArtView(
                                            coverIdOrUrl: trackCoverId(track),
                                            size: coverDim,
                                            radius: AppTokens.radiusXl,
                                          ),
                                          itemBuilder: (_, item) =>
                                              CoverArtView(
                                                coverIdOrUrl: trackCoverId(
                                                  item.track,
                                                ),
                                                size: coverDim,
                                                radius: AppTokens.radiusXl,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: AppTokens.spaceLg),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: controlsWidth,
                            ),
                            child: _TrackMetaAndControls(
                              track: track,
                              showVolume: true,
                              isWide: true,
                              controlsVisible: controlsVisible,
                              dynamicAccent: dynamicAccent,
                              showAudioSpecs: showAudioSpecs,
                              showVisualizer: showVisualizer,
                              showControls: showInlineControls,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  end: canShowSidePanel ? 1.0 : 0.0,
                ),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                child: rightPanelChild,
                builder: (context, t, panelChild) {
                  if (t <= 0.001) return const SizedBox.shrink();
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: gap * t),
                      SizedBox(
                        width: targetPanelWidth * t,
                        child: ClipRect(
                          child: Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            child: OverflowBox(
                              alignment: Alignment.centerLeft,
                              minWidth: targetPanelWidth,
                              maxWidth: targetPanelWidth,
                              child: panelChild,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SplitRightPanel extends StatelessWidget {
  const _SplitRightPanel({
    required this.queueCount,
    required this.rightTab,
    required this.isFullscreenLyrics,
    required this.fullscreen,
    required this.controlsVisible,
    required this.dynamicAccent,
    required this.onSelectTab,
  });

  final int queueCount;
  final int rightTab;
  final bool isFullscreenLyrics;
  final bool fullscreen;
  final bool controlsVisible;
  final Color dynamicAccent;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        border: isFullscreenLyrics
            ? null
            : Border.all(color: c.text.withValues(alpha: 0.14)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!isFullscreenLyrics)
            Positioned.fill(
              child: RepaintBoundary(
                child: ColoredBox(color: c.bg.withValues(alpha: 0.74)),
              ),
            ),
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: (isFullscreenLyrics && !controlsVisible)
                      ? const SizedBox.shrink()
                      : AnimatedOpacity(
                          opacity: controlsVisible ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 420),
                          child: IgnorePointer(
                            ignoring: !controlsVisible,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppTokens.spaceLg,
                                    AppTokens.spaceMd,
                                    AppTokens.spaceLg,
                                    0,
                                  ),
                                  child: Row(
                                    children: [
                                      _PanelTabButton(
                                        label: 'Queue ($queueCount)',
                                        selected: rightTab == 0,
                                        accentColor: dynamicAccent,
                                        onTap: () => onSelectTab(0),
                                      ),
                                      const SizedBox(width: 8),
                                      _PanelTabButton(
                                        label: 'Lyrics',
                                        selected: rightTab == 1,
                                        accentColor: dynamicAccent,
                                        onTap: () => onSelectTab(1),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppTokens.spaceSm),
                                if (!isFullscreenLyrics)
                                  Divider(color: c.line, height: 1),
                              ],
                            ),
                          ),
                        ),
                ),
                Expanded(
                  child: RepaintBoundary(
                    child: rightTab == 0
                        ? const QueuePanel()
                        : LyricsView(
                            hideToolbar:
                                isFullscreenLyrics && !controlsVisible,
                            fullscreen: fullscreen,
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

class _BookModeBody extends ConsumerWidget {
  const _BookModeBody({
    required this.topology,
    required this.track,
    required this.fullscreen,
    required this.controlsVisible,
    required this.rightTab,
    required this.dynamicAccent,
    required this.showAudioSpecs,
    required this.showVisualizer,
    required this.showInlineControls,
    required this.onSelectTab,
  });

  final DisplayTopology topology;
  final Track track;
  final bool fullscreen;
  final bool controlsVisible;
  final int rightTab;
  final Color dynamicAccent;
  final bool showAudioSpecs;
  final bool showVisualizer;
  final bool showInlineControls;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    final leftInset = MediaQuery.paddingOf(context).left;
    final leftPaneWidth = (topology.leftPaneWidth - leftInset).clamp(
      0.0,
      topology.screenSize.width,
    );

    final leftColumn = Padding(
      padding: EdgeInsets.fromLTRB(
        AppTokens.spaceLg,
        AppTokens.spaceSm,
        AppTokens.spaceMd,
        showInlineControls ? AppTokens.spaceLg : AppTokens.spaceMd,
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final reservedHeight =
              (showInlineControls ? 280.0 : 140.0) +
              (showAudioSpecs ? 36.0 : 0.0) +
              (showVisualizer ? 38.0 : 0.0);
          final rawCover = math.min(
            box.maxWidth * 0.88,
            box.maxHeight - reservedHeight,
          );
          final isTight = rawCover < 120 || box.maxHeight < 420;
          final coverDim = rawCover.clamp(96.0, 380.0);

          final column = Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RepaintBoundary(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.42),
                        blurRadius: 32,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                    child: SizedBox(
                      width: coverDim,
                      height: coverDim,
                      child: QueueTrackPager(
                        emptyBuilder: (_) => CoverArtView(
                          coverIdOrUrl: trackCoverId(track),
                          size: coverDim,
                          radius: AppTokens.radiusXl,
                        ),
                        itemBuilder: (_, item) => CoverArtView(
                          coverIdOrUrl: trackCoverId(item.track),
                          size: coverDim,
                          radius: AppTokens.radiusXl,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              _TrackMetaAndControls(
                track: track,
                showVolume: false,
                isWide: false,
                controlsVisible: controlsVisible,
                dynamicAccent: dynamicAccent,
                showAudioSpecs: showAudioSpecs,
                showVisualizer: showVisualizer,
                showControls: showInlineControls,
              ),
            ],
          );

          if (isTight) {
            return SingleChildScrollView(child: column);
          }
          return Center(child: column);
        },
      ),
    );

    final rightPanel = Padding(
      padding: EdgeInsets.fromLTRB(
        AppTokens.spaceMd,
        AppTokens.spaceSm,
        AppTokens.spaceLg,
        showInlineControls ? AppTokens.spaceLg : AppTokens.spaceMd,
      ),
      child: _SplitRightPanel(
        queueCount: queueCount,
        rightTab: rightTab,
        isFullscreenLyrics: fullscreen && rightTab == 1,
        fullscreen: fullscreen,
        controlsVisible: controlsVisible,
        dynamicAccent: dynamicAccent,
        onSelectTab: onSelectTab,
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: leftPaneWidth, child: leftColumn),
        SizedBox(width: topology.verticalHingeWidth),
        Expanded(child: rightPanel),
      ],
    );
  }
}

class _TabletopSplitBody extends ConsumerWidget {
  const _TabletopSplitBody({
    required this.topology,
    required this.header,
    required this.errorBanner,
    required this.track,
    required this.compactSection,
    required this.dynamicAccent,
    required this.showAudioSpecs,
    required this.showVisualizer,
    required this.showBottomBar,
    required this.controlsVisible,
    required this.onToggleQueue,
    required this.onToggleLyrics,
  });

  final DisplayTopology topology;
  final Widget header;
  final Widget? errorBanner;
  final Track track;
  final int? compactSection;
  final Color dynamicAccent;
  final bool showAudioSpecs;
  final bool showVisualizer;
  final bool showBottomBar;
  final bool controlsVisible;
  final VoidCallback onToggleQueue;
  final VoidCallback onToggleLyrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    final castSupported = ref.watch(castProvider.select((s) => s.isSupported));
    final castActive = ref.watch(
      castProvider.select((s) => s.isConnected || s.isConnecting),
    );

    final topVisual = switch (compactSection) {
      0 => const RepaintBoundary(
        key: ValueKey('tabletop-queue'),
        child: QueuePanel(),
      ),
      1 => const RepaintBoundary(
        key: ValueKey('tabletop-lyrics'),
        child: LyricsView(),
      ),
      _ => LayoutBuilder(
        builder: (context, box) {
          final coverDim = math
              .min(box.maxWidth - 48, box.maxHeight - 20)
              .clamp(64.0, 320.0);
          return Center(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.38),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                  child: SizedBox(
                    width: coverDim,
                    height: coverDim,
                    child: QueueTrackPager(
                      emptyBuilder: (_) => CoverArtView(
                        coverIdOrUrl: trackCoverId(track),
                        size: coverDim,
                        radius: AppTokens.radiusXl,
                      ),
                      itemBuilder: (_, item) => CoverArtView(
                        coverIdOrUrl: trackCoverId(item.track),
                        size: coverDim,
                        radius: AppTokens.radiusXl,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: topology.topPaneHeight,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                header,
                ?errorBanner,
                Expanded(child: topVisual),
              ],
            ),
          ),
        ),
        SizedBox(height: topology.horizontalHingeHeight),
        Expanded(
          child: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, box) {
                final bottomBody = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppTokens.spaceLg,
                        AppTokens.spaceSm,
                        AppTokens.spaceLg,
                        AppTokens.spaceXs,
                      ),
                      child: _TrackMetaAndControls(
                        track: track,
                        showVolume: false,
                        isWide: false,
                        controlsVisible: controlsVisible,
                        dynamicAccent: dynamicAccent,
                        showAudioSpecs: showAudioSpecs,
                        showVisualizer: showVisualizer,
                        showControls: !showBottomBar,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(32, 4, 32, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          IconButton(
                            tooltip: 'Queue ($queueCount)',
                            onPressed: () {
                              AppHaptics.light();
                              onToggleQueue();
                            },
                            icon: Icon(
                              LucideIcons.listMusic,
                              size: 21,
                              color: compactSection == 0
                                  ? dynamicAccent
                                  : c.text.withValues(alpha: 0.8),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Lyrics',
                            onPressed: () {
                              AppHaptics.light();
                              onToggleLyrics();
                            },
                            icon: Icon(
                              LucideIcons.micVocal,
                              size: 21,
                              color: compactSection == 1
                                  ? dynamicAccent
                                  : c.text.withValues(alpha: 0.8),
                            ),
                          ),
                          if (ref.watch(
                            sharedSessionProvider.select((s) => s.supported),
                          ))
                            IconButton(
                              tooltip: 'Listening session',
                              onPressed: () {
                                AppHaptics.light();
                                unawaited(showSessionsSheet(context, ref));
                              },
                              icon: Icon(
                                LucideIcons.monitorSpeaker,
                                size: 21,
                                color: ref.watch(
                                  sharedSessionProvider.select(
                                    (s) => s.isHighlightActive,
                                  ),
                                )
                                    ? dynamicAccent
                                    : c.text.withValues(alpha: 0.8),
                              ),
                            ),
                          if (castSupported)
                            IconButton(
                              tooltip: 'Cast',
                              onPressed: () {
                                AppHaptics.light();
                                unawaited(showCastSheet(context, ref));
                              },
                              icon: Icon(
                                LucideIcons.cast,
                                size: 21,
                                color: castActive
                                    ? dynamicAccent
                                    : c.text.withValues(alpha: 0.8),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (showBottomBar)
                      _DockedBottomTransportBar(
                        track: track,
                        isWide: false,
                        controlsVisible: controlsVisible,
                        dynamicAccent: dynamicAccent,
                      ),
                  ],
                );

                if (box.maxHeight < 340) {
                  return SingleChildScrollView(child: bottomBody);
                }
                return Center(child: bottomBody);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _CompactCoverBody extends ConsumerWidget {
  const _CompactCoverBody({
    required this.track,
    required this.dynamicAccent,
    required this.showAudioSpecs,
    required this.showVisualizer,
    required this.showInlineControls,
    required this.onOpenQueue,
    required this.onOpenLyrics,
  });

  final Track track;
  final Color dynamicAccent;
  final bool showAudioSpecs;
  final bool showVisualizer;
  final bool showInlineControls;
  final VoidCallback onOpenQueue;
  final VoidCallback onOpenLyrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    final extraTextHeight =
        (textScale - 1.0) * (showInlineControls ? 110.0 : 75.0);
    return LayoutBuilder(
      builder: (context, box) {
        final reservedHeight =
            (showInlineControls ? 344.0 : 220.0) +
            (showAudioSpecs ? 36.0 : 0.0) +
            (showVisualizer ? 38.0 : 0.0) +
            extraTextHeight;
        final rawCover = math.min(
          box.maxWidth - 44,
          box.maxHeight - reservedHeight,
        );
        final isShortViewport = box.maxHeight < 520 || rawCover < 140;
        final coverDim = rawCover.clamp(110.0, 420.0);
        Widget buildFramedCover(Track t) => Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 24),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.38),
                    blurRadius: 28,
                    spreadRadius: -2,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: CoverArtView(
                coverIdOrUrl: trackCoverId(t),
                size: coverDim,
                radius: AppTokens.radiusXl,
              ),
            ),
          ),
        );

        final content = Column(
          mainAxisSize: isShortViewport ? MainAxisSize.min : MainAxisSize.max,
          children: [
            if (!isShortViewport) const Spacer(),
            RepaintBoundary(
              child: SizedBox(
                height: coverDim + 40,
                child: QueueTrackPager(
                  clipBehavior: Clip.none,
                  emptyBuilder: (_) => buildFramedCover(track),
                  itemBuilder: (_, item) => buildFramedCover(item.track),
                ),
              ),
            ),
            const SizedBox(height: AppTokens.spaceSm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg),
              child: _TrackMetaAndControls(
                track: track,
                showVolume: false,
                isWide: false,
                dynamicAccent: dynamicAccent,
                showAudioSpecs: showAudioSpecs,
                showVisualizer: showVisualizer,
                showControls: showInlineControls,
              ),
            ),
            if (!isShortViewport)
              const Spacer()
            else
              const SizedBox(height: AppTokens.spaceSm),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 4, 32, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  IconButton(
                    tooltip: 'Queue ($queueCount)',
                    onPressed: () {
                      AppHaptics.light();
                      onOpenQueue();
                    },
                    icon: Icon(
                      LucideIcons.listMusic,
                      size: 21,
                      color: c.text.withValues(alpha: 0.8),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Lyrics',
                    onPressed: () {
                      AppHaptics.light();
                      onOpenLyrics();
                    },
                    icon: Icon(
                      LucideIcons.micVocal,
                      size: 21,
                      color: c.text.withValues(alpha: 0.8),
                    ),
                  ),
                  if (ref.watch(
                    sharedSessionProvider.select((s) => s.supported),
                  ))
                    IconButton(
                      tooltip: 'Listening session',
                      onPressed: () {
                        AppHaptics.light();
                        unawaited(showSessionsSheet(context, ref));
                      },
                      icon: Icon(
                        LucideIcons.monitorSpeaker,
                        size: 21,
                        color:
                            ref.watch(
                              sharedSessionProvider.select(
                                (s) => s.isHighlightActive,
                              ),
                            )
                            ? dynamicAccent
                            : c.text.withValues(alpha: 0.8),
                      ),
                    ),
                  if (ref.watch(castProvider.select((s) => s.isSupported)))
                    IconButton(
                      tooltip: 'Cast',
                      onPressed: () {
                        AppHaptics.light();
                        unawaited(showCastSheet(context, ref));
                      },
                      icon: Icon(
                        LucideIcons.cast,
                        size: 21,
                        color:
                            ref.watch(
                              castProvider.select(
                                (s) => s.isConnected || s.isConnecting,
                              ),
                            )
                            ? dynamicAccent
                            : c.text.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
        if (isShortViewport) {
          return SingleChildScrollView(child: content);
        }
        return content;
      },
    );
  }
}

class _TrackMetaAndControls extends ConsumerWidget {
  const _TrackMetaAndControls({
    required this.track,
    required this.showVolume,
    required this.isWide,
    this.controlsVisible = true,
    this.dynamicAccent,
    this.showAudioSpecs = false,
    this.showVisualizer = false,
    this.showControls = true,
  });

  final Track track;
  final bool showVolume;
  final bool isWide;
  final bool controlsVisible;
  final Color? dynamicAccent;
  final bool showAudioSpecs;
  final bool showVisualizer;
  final bool showControls;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        activeSrv != null && !usesPublicShareFor(activeSrv, publicShare, track.id);
    final dynAccent = dynamicAccent ?? c.accent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MarqueeText(
                    track.title,
                    style: (isWide
                            ? Theme.of(context).textTheme.headlineMedium
                            : Theme.of(context).textTheme.titleLarge)
                        ?.copyWith(fontSize: isWide ? 24 : 21),
                  ),
                  const SizedBox(height: 5),
                  _TrackArtistAlbumLine(
                    track: track,
                    accentColor: dynAccent,
                    linksEnabled: hasAccount,
                    onNavigateAway: () => ref
                        .read(playerSurfaceProvider.notifier)
                        .collapseToMini(),
                  ),
                ],
              ),
            ),
            if (hasAccount) ...[
              const SizedBox(width: 6),
              _TrackStarButton(track: track, accentColor: dynAccent),
            ],
            Builder(
              builder: (btnCtx) => IconButton(
                tooltip: 'More track options',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  final box = btnCtx.findRenderObject() as RenderBox?;
                  final pos = box == null
                      ? Offset.zero
                      : box.localToGlobal(
                          Offset(box.size.width / 2, box.size.height),
                        );
                  unawaited(
                    showTrackContextMenuAt(
                      context: context,
                      ref: ref,
                      track: track,
                      globalPos: pos,
                      includePlay: false,
                      includeAlbumAction: track.albumId.isNotEmpty,
                      onNavigateAway: () => ref
                          .read(playerSurfaceProvider.notifier)
                          .collapseToMini(),
                    ),
                  );
                },
                icon: Icon(
                  LucideIcons.moreVertical,
                  size: 19,
                  color: c.text.withValues(alpha: 0.8),
                ),
              ),
            ),
          ],
        ),
        if (showAudioSpecs) ...[
          const SizedBox(height: 8),
          _AudioSpecsBar(
            track: track,
            accentColor: dynAccent,
            compact: !isWide,
          ),
        ],
        if (showVisualizer) ...[
          const SizedBox(height: 10),
          _AmbientVisualizerBar(
            accentColor: dynAccent,
            height: isWide ? 34 : 26,
            barCount: isWide ? 28 : 20,
          ),
        ],
        if (showControls) ...[
          const SizedBox(height: AppTokens.spaceMd),
          _InlineTransportControls(
            track: track,
            showVolume: showVolume,
            controlsVisible: controlsVisible,
            dynamicAccent: dynAccent,
          ),
        ],
      ],
    );
  }
}

class _InlineTransportControls extends ConsumerWidget {
  const _InlineTransportControls({
    required this.track,
    required this.showVolume,
    required this.controlsVisible,
    required this.dynamicAccent,
  });

  final Track track;
  final bool showVolume;
  final bool controlsVisible;
  final Color dynamicAccent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final onDynAccent =
        ThemeData.estimateBrightnessForColor(dynamicAccent) == Brightness.dark
            ? Colors.white
            : Colors.black;
    final playing = ref.watch(playbackProvider.select((s) => s.playing));
    final buffering = ref.watch(playbackProvider.select((s) => s.buffering));
    final shuffled = ref.watch(playbackProvider.select((s) => s.queue.shuffled));
    final repeatMode = ref.watch(
      playbackProvider.select((s) => s.queue.repeatMode),
    );
    final hasNext = ref.watch(playbackProvider.select((s) => s.queue.hasNext));
    final volume = ref.watch(playbackProvider.select((s) => s.volume));
    final ctrl = ref.read(playbackControllerProvider);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ExpandedSeekSection(track: track, dynamicAccent: dynamicAccent),
        const SizedBox(height: AppTokens.spaceMd),
        AnimatedOpacity(
          opacity: controlsVisible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 420),
          child: IgnorePointer(
            ignoring: !controlsVisible,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: shuffled ? 'Shuffle on' : 'Shuffle off',
                      onPressed: () {
                        AppHaptics.selection();
                        unawaited(ctrl.toggleShuffle());
                      },
                      icon: Icon(
                        LucideIcons.shuffle,
                        size: 21,
                        color: shuffled
                            ? dynamicAccent
                            : c.text.withValues(alpha: 0.76),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Previous',
                      onPressed: () {
                        AppHaptics.light();
                        unawaited(ctrl.previous());
                      },
                      icon: Icon(LucideIcons.skipBack, size: 25, color: c.text),
                    ),
                    FilledButton(
                      onPressed: () {
                        AppHaptics.light();
                        unawaited(ctrl.togglePlayPause());
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: dynamicAccent,
                        foregroundColor: onDynAccent,
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(62, 62),
                      ),
                      child: buffering
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: onDynAccent,
                              ),
                            )
                          : Icon(
                              playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 32,
                            ),
                    ),
                    IconButton(
                      tooltip: 'Next',
                      onPressed: hasNext
                          ? () {
                              AppHaptics.light();
                              unawaited(ctrl.next());
                            }
                          : null,
                      icon: Icon(
                        LucideIcons.skipForward,
                        size: 25,
                        color: hasNext
                            ? c.text
                            : c.text.withValues(alpha: 0.36),
                      ),
                    ),
                    IconButton(
                      tooltip: repeatMode.label,
                      onPressed: () {
                        AppHaptics.selection();
                        unawaited(ctrl.cycleRepeatMode());
                      },
                      icon: Icon(
                        repeatMode == RepeatMode.one
                            ? LucideIcons.repeat1
                            : LucideIcons.repeat,
                        size: 21,
                        color: repeatMode != RepeatMode.off
                            ? dynamicAccent
                            : c.text.withValues(alpha: 0.76),
                      ),
                    ),
                  ],
                ),
                if (showVolume) ...[
                  const SizedBox(height: AppTokens.spaceMd),
                  Row(
                    children: [
                      Icon(
                        volume == 0 ? LucideIcons.volumeX : LucideIcons.volume2,
                        size: 16,
                        color: c.text.withValues(alpha: 0.76),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: dynamicAccent,
                            inactiveTrackColor:
                                dynamicAccent.withValues(alpha: 0.24),
                            thumbColor: dynamicAccent,
                          ),
                          child: Semantics(
                            label: 'Volume',
                            child: Slider(
                              value: volume,
                              semanticFormatterCallback: (v) =>
                                  '${(v * 100).round()}%',
                              onChanged: ctrl.setVolume,
                              onChangeEnd: (v) => ref
                                  .read(settingsProvider.notifier)
                                  .setVolume(v),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackArtistAlbumLine extends StatefulWidget {
  const _TrackArtistAlbumLine({
    required this.track,
    required this.accentColor,
    required this.onNavigateAway,
    this.linksEnabled = true,
  });

  final Track track;
  final Color accentColor;
  final VoidCallback onNavigateAway;
  final bool linksEnabled;

  @override
  State<_TrackArtistAlbumLine> createState() => _TrackArtistAlbumLineState();
}

class _TrackArtistAlbumLineState extends State<_TrackArtistAlbumLine> {
  final List<TapGestureRecognizer> _recognizers = [];

  void _clearRecognizers() {
    for (final rec in _recognizers) {
      rec.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();
    final c = context.colors;
    final track = widget.track;
    final sepStyle = TextStyle(
      color: c.text.withValues(alpha: 0.52),
      fontSize: 14.5,
      fontWeight: FontWeight.w500,
    );
    final spans = <InlineSpan>[];
    final artists = track.navigableArtists;
    if (artists.isNotEmpty) {
      for (var i = 0; i < artists.length; i++) {
        final a = artists[i];
        final canTap = widget.linksEnabled && a.id.isNotEmpty;
        TapGestureRecognizer? rec;
        if (canTap) {
          rec = TapGestureRecognizer()
            ..onTap = () {
              widget.onNavigateAway();
              unawaited(context.push('/artist/${a.id}'));
            };
          _recognizers.add(rec);
        }
        spans.add(
          TextSpan(
            text: a.name.isNotEmpty ? a.name : track.formattedArtist,
            style: TextStyle(
              color: canTap
                  ? widget.accentColor
                  : c.text.withValues(alpha: 0.80),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            recognizer: rec,
          ),
        );
        if (i < artists.length - 1) {
          final isSecondToLast = i == artists.length - 2;
          spans.add(
            TextSpan(
              text: isSecondToLast ? ' & ' : ', ',
              style: sepStyle,
            ),
          );
        }
      }
    } else if (track.formattedArtist.isNotEmpty) {
      spans.add(
        TextSpan(
          text: track.formattedArtist,
          style: TextStyle(
            color: c.text.withValues(alpha: 0.80),
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    if (track.album.isNotEmpty) {
      if (spans.isNotEmpty) {
        spans.add(TextSpan(text: ' · ', style: sepStyle));
      }
      final canTapAlbum = widget.linksEnabled && track.albumId.isNotEmpty;
      TapGestureRecognizer? albumRec;
      if (canTapAlbum) {
        albumRec = TapGestureRecognizer()
          ..onTap = () {
            widget.onNavigateAway();
            unawaited(context.push('/album/${track.albumId}'));
          };
        _recognizers.add(albumRec);
      }
      spans.add(
        TextSpan(
          text: track.album,
          style: TextStyle(
            color: c.text.withValues(alpha: 0.78),
            fontSize: 14.5,
          ),
          recognizer: albumRec,
        ),
      );
    }

    if (spans.isEmpty) return const SizedBox.shrink();
    return Text.rich(
      TextSpan(children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
    );
  }
}

class _TrackStarButton extends ConsumerStatefulWidget {
  const _TrackStarButton({required this.track, required this.accentColor});

  final Track track;
  final Color accentColor;

  @override
  ConsumerState<_TrackStarButton> createState() => _TrackStarButtonState();
}

class _TrackStarButtonState extends ConsumerState<_TrackStarButton> {
  bool? _starredOverride;
  bool _pending = false;

  @override
  void didUpdateWidget(covariant _TrackStarButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id ||
        oldWidget.track.starred != widget.track.starred) {
      _starredOverride = null;
    }
  }

  Future<void> _toggle() async {
    if (_pending) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    AppHaptics.medium();
    final current = _starredOverride ?? widget.track.starred.isNotEmpty;
    final next = !current;
    setState(() {
      _starredOverride = next;
      _pending = true;
    });
    try {
      if (next) {
        await client.star(id: widget.track.id);
      } else {
        await client.unstar(id: widget.track.id);
      }
      if (!mounted) return;
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        ref.read(serverCacheProvider).invalidate(srv.id, 'libraryOverview');
        ref.invalidate(libraryOverviewProvider);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _starredOverride = current);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update favorite: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _pending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isStarred = _starredOverride ?? widget.track.starred.isNotEmpty;
    return IconButton(
      tooltip: isStarred ? 'Remove favorite' : 'Favorite track',
      visualDensity: VisualDensity.compact,
      onPressed: _toggle,
      icon: Icon(
        LucideIcons.heart,
        size: 19,
        color: isStarred ? widget.accentColor : c.text.withValues(alpha: 0.8),
      ),
    );
  }
}

class _ExpandedSeekSection extends ConsumerStatefulWidget {
  const _ExpandedSeekSection({required this.track, this.dynamicAccent});

  final Track track;
  final Color? dynamicAccent;

  @override
  ConsumerState<_ExpandedSeekSection> createState() =>
      _ExpandedSeekSectionState();
}

class _ExpandedSeekSectionState extends ConsumerState<_ExpandedSeekSection> {
  double? _dragSeconds;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dynAccent = widget.dynamicAccent ?? c.accent;
    final pos = ref.watch(playbackProvider.select((s) => s.position));
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final buffer = ref.watch(playbackProvider.select((s) => s.buffer));
    final retryAttempt = ref.watch(
      playbackProvider.select((s) => s.retryAttempt),
    );
    final showAudioSpecs = ref.watch(
      settingsProvider.select((s) => s.expandedShowAudioSpecs),
    );
    final ctrl = ref.read(playbackControllerProvider);

    final durSecs = dur.inSeconds > 0
        ? dur.inSeconds.toDouble()
        : widget.track.duration.toDouble();
    final maxSecs = durSecs > 0 ? durSecs : 1.0;
    final posSecs = (_dragSeconds ?? pos.inMilliseconds / 1000.0).clamp(
      0.0,
      maxSecs,
    );
    final bufSecs = (buffer.inMilliseconds / 1000.0).clamp(0.0, maxSecs);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            activeTrackColor: dynAccent,
            secondaryActiveTrackColor: dynAccent.withValues(alpha: 0.44),
            inactiveTrackColor: dynAccent.withValues(alpha: 0.20),
            thumbColor: dynAccent,
          ),
          child: Semantics(
            label: 'Playback position',
            child: Slider(
              padding: EdgeInsets.zero,
              value: durSecs > 0 ? posSecs : 0,
              secondaryTrackValue:
                  durSecs > 0 && bufSecs > posSecs ? bufSecs : null,
              max: maxSecs,
              semanticFormatterCallback: (v) => formatPlayerDuration(
                Duration(milliseconds: (v * 1000).round()),
              ),
              onChangeStart: durSecs > 0 ? (_) => AppHaptics.selection() : null,
              onChanged: durSecs > 0
                  ? (v) => setState(() => _dragSeconds = v)
                  : null,
              onChangeEnd: durSecs > 0
                  ? (v) async {
                      AppHaptics.light();
                      setState(() => _dragSeconds = null);
                      await ctrl.seek(
                        Duration(milliseconds: (v * 1000).round()),
                      );
                    }
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatPlayerDuration(
                Duration(milliseconds: (posSecs * 1000).round()),
              ),
              style: TextStyle(
                fontSize: 11.5,
                color: c.text.withValues(alpha: 0.78),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (retryAttempt > 0)
              Text(
                'Retrying ($retryAttempt/3)…',
                style: TextStyle(fontSize: 11, color: c.warn),
              )
            else if (!showAudioSpecs)
              QualityChip(dense: true, accentColor: dynAccent),
            Text(
              formatPlayerDuration(Duration(seconds: durSecs.round())),
              style: TextStyle(
                fontSize: 11.5,
                color: c.text.withValues(alpha: 0.78),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PanelTabButton extends StatelessWidget {
  const _PanelTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.accentColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final activeColor = accentColor ?? c.accent;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? activeColor : c.dim,
          ),
        ),
      ),
    );
  }
}

class QueuePanel extends ConsumerStatefulWidget {
  const QueuePanel({super.key, this.onClose});

  final VoidCallback? onClose;

  @override
  ConsumerState<QueuePanel> createState() => _QueuePanelState();
}

class _QueuePanelState extends ConsumerState<QueuePanel> {
  static const double _queueItemExtent = 64.0;

  bool _filterOpen = false;
  bool _downloadedOnly = false;
  final TextEditingController _filterCtrl = TextEditingController();
  final FocusNode _filterFocus = FocusNode();
  Timer? _filterDebounce;
  String _query = '';

  List<QueueItem>? _cachedFilterItems;
  String? _cachedFilterQuery;
  bool _cachedFilterDownloadedOnly = false;
  DownloadsState? _cachedDownloadsState;
  List<({int index, QueueItem item})> _cachedFilteredEntries = const [];

  @override
  void dispose() {
    _filterDebounce?.cancel();
    _filterCtrl.dispose();
    _filterFocus.dispose();
    super.dispose();
  }

  void _onFilterChanged(String value) {
    _filterDebounce?.cancel();
    final normalized = value.trim().toLowerCase();
    _filterDebounce = Timer(const Duration(milliseconds: 150), () {
      if (mounted && _query != normalized) {
        setState(() => _query = normalized);
      }
    });
  }

  List<({int index, QueueItem item})> _getFilteredEntries(
    List<QueueItem> items,
    DownloadsState? downloads,
  ) {
    if (_query.isEmpty && !_downloadedOnly) return const [];
    if (identical(_cachedFilterItems, items) &&
        _cachedFilterQuery == _query &&
        _cachedFilterDownloadedOnly == _downloadedOnly &&
        (!_downloadedOnly || identical(_cachedDownloadsState, downloads))) {
      return _cachedFilteredEntries;
    }
    final result = <({int index, QueueItem item})>[
      for (var i = 0; i < items.length; i++)
        if ((!_downloadedOnly ||
                (downloads?.isTrackDownloaded(items[i].track.id) ?? false)) &&
            (_query.isEmpty ||
                items[i].track.title.toLowerCase().contains(_query) ||
                items[i].track.formattedArtist.toLowerCase().contains(_query) ||
                items[i].track.album.toLowerCase().contains(_query)))
          (index: i, item: items[i]),
    ];
    _cachedFilterItems = items;
    _cachedFilterQuery = _query;
    _cachedFilterDownloadedOnly = _downloadedOnly;
    _cachedDownloadsState = _downloadedOnly ? downloads : null;
    _cachedFilteredEntries = result;
    return result;
  }

  void _toggleDownloadedOnly() {
    AppHaptics.selection();
    setState(() => _downloadedOnly = !_downloadedOnly);
  }

  void _toggleFilter() {
    _filterDebounce?.cancel();
    setState(() {
      _filterOpen = !_filterOpen;
      if (!_filterOpen) {
        _filterCtrl.clear();
        _query = '';
      }
    });
    if (_filterOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _filterFocus.requestFocus();
      });
    }
  }

  Widget _buildQueueItemTile({
    required BuildContext context,
    required QueueItem item,
    required int queueIndex,
    required int currentIndex,
    required bool isPlaying,
    required PlaybackController ctrl,
    required bool showDragHandle,
    required bool showDuration,
    required bool isTouchLayout,
  }) {
    final c = context.colors;
    final isCurrent = queueIndex == currentIndex;
    return Material(
      key: ValueKey(item.uid),
      color: isCurrent
          ? c.accentDim.withValues(alpha: 0.45)
          : Colors.transparent,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapDown: (d) => unawaited(
          showQueueItemContextMenu(
            context,
            ref,
            item.track,
            queueIndex,
            currentIndex,
            d.globalPosition,
          ),
        ),
        onLongPressStart: (d) => unawaited(
          showQueueItemContextMenu(
            context,
            ref,
            item.track,
            queueIndex,
            currentIndex,
            d.globalPosition,
          ),
        ),
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: 2,
          ),
          leading: CoverArtView(
            coverIdOrUrl: trackCoverId(item.track),
            size: 46,
            radius: 7,
          ),
          title: Row(
            children: [
              if (isCurrent) ...[
                PlayingIndicator(
                  isPlaying: isPlaying,
                  color: c.accent,
                  size: 13,
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  item.track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                    color: isCurrent ? c.accent : c.text,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Text(
            item.track.formattedArtist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: c.text.withValues(alpha: 0.72),
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showDuration) ...[
                Text(
                  item.track.formattedDuration,
                  style: TextStyle(
                    fontSize: 12,
                    color: c.text.withValues(alpha: 0.65),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Builder(
                builder: (btnCtx) => IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Queue actions',
                  onPressed: () {
                    final box = btnCtx.findRenderObject() as RenderBox?;
                    if (box == null) return;
                    final pos = box.localToGlobal(
                      box.size.center(Offset.zero),
                    );
                    unawaited(
                      showQueueItemContextMenu(
                        context,
                        ref,
                        item.track,
                        queueIndex,
                        currentIndex,
                        pos,
                      ),
                    );
                  },
                  icon: Icon(
                    LucideIcons.moreVertical,
                    size: 15,
                    color: c.text.withValues(alpha: 0.68),
                  ),
                ),
              ),
              if (showDragHandle)
                ReorderableDragStartListener(
                  index: queueIndex,
                  child: SizedBox(
                    width: isTouchLayout ? 48 : 24,
                    height: isTouchLayout ? 48 : 32,
                    child: ColoredBox(
                      color: Colors.transparent,
                      child: Center(
                        child: Icon(
                          LucideIcons.gripVertical,
                          size: 16,
                          color: c.text.withValues(alpha: 0.68),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          onTap: () => ctrl.jumpToQueueIndex(queueIndex),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (
          queue: s.queue,
          playing: s.playing,
          buildingMix: s.buildingMix,
          autoExtendAdded: s.autoExtendAdded,
          sleepTimerActive: s.sleepTimer.isActive,
        ),
      ),
    );
    final queue = pb.queue;
    final ctrl = ref.read(playbackControllerProvider);
    final items = queue.items;
    final hasUpNext =
        queue.currentIndex >= 0 && queue.currentIndex + 1 < items.length;
    final hasQuery = _query.isNotEmpty;
    final isFiltered = hasQuery || _downloadedOnly;
    final downloads = _downloadedOnly ? ref.watch(downloadsProvider) : null;
    final filteredEntries = _getFilteredEntries(items, downloads);

    Future<void> pushQueueToServer() async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        await ctrl.syncQueueToServer(force: true, throwOnError: true);
        messenger.showSnackBar(
          const SnackBar(content: Text('Queue saved to server')),
        );
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text('Failed to save queue: $e')),
        );
      }
    }

    Future<void> pullQueueFromServer() async {
      final messenger = ScaffoldMessenger.of(context);
      try {
        final loaded = await ctrl.loadServerQueueFromServer(force: true);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              loaded
                  ? 'Loaded queue from server'
                  : 'Server queue is empty',
            ),
          ),
        );
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text('Failed to load queue: $e')),
        );
      }
    }

    final isTouchLayout =
        isMobilePlatform ||
        MediaQuery.sizeOf(context).width < AppLayoutClass.mediumMax;

    void saveQueueAsPlaylist() {
      unawaited(
        showSaveAsPlaylistDialog(
          context,
          ref,
          defaultName:
              'Queue · ${DateTime.now().toIso8601String().substring(0, 10)}',
          tracks: [for (final item in items) item.track],
        ),
      );
    }

    void clearUpNextWithUndo() {
      final removed = [for (final item in queue.upNext) item.track];
      final messenger = ScaffoldMessenger.of(context);
      unawaited(ctrl.clearUpNext());
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Cleared ${removed.length} ${removed.length == 1 ? 'track' : 'tracks'} from up next',
            ),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                unawaited(ctrl.addToQueue(removed));
              },
            ),
          ),
        );
    }

    return LayoutBuilder(
      builder: (context, panelBox) {
        final showDuration = panelBox.maxWidth >= 320;
        final compactHeader = panelBox.maxWidth < 420;
        return Column(
          children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.spaceMd,
            vertical: AppTokens.spaceSm,
          ),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 2,
                  runSpacing: 2,
                  children: [
                    Text(
                      queue.shuffled ? 'Shuffled queue' : 'Play queue',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.text.withValues(alpha: 0.75),
                      ),
                    ),
                    if (pb.autoExtendAdded) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: c.accentDim,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Instant mix added',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 2,
                  runSpacing: 2,
                  children: [
                    if (pb.sleepTimerActive)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: ActionChip(
                          avatar: Icon(
                            LucideIcons.moon,
                            size: 14,
                            color: c.accent,
                          ),
                          label: Consumer(
                            builder: (_, timerRef, _) {
                              final remaining = timerRef.watch(
                                playbackProvider.select(
                                  (s) => s.sleepTimer.formattedRemaining,
                                ),
                              );
                              return Text(
                                remaining,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: c.accent,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              );
                            },
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => showSleepAndSpeedSheet(context, ref),
                        ),
                      ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: _filterOpen ? 'Close filter' : 'Filter queue',
                      onPressed: items.isEmpty && !_filterOpen
                          ? null
                          : _toggleFilter,
                      icon: Icon(
                        LucideIcons.search,
                        size: 16,
                        color: (_filterOpen || hasQuery) ? c.accent : null,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: _downloadedOnly
                          ? 'Show all queue tracks'
                          : 'Downloaded only',
                      onPressed: items.isEmpty && !_downloadedOnly
                          ? null
                          : _toggleDownloadedOnly,
                      icon: Icon(
                        LucideIcons.download,
                        size: 16,
                        color: _downloadedOnly ? c.accent : null,
                      ),
                    ),
                    const _AutoExtendToggleButton(),
                    if (compactHeader)
                      PopupMenuButton<String>(
                        tooltip: 'Queue actions',
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(LucideIcons.moreVertical, size: 17),
                        onSelected: (value) {
                          switch (value) {
                            case 'save_playlist':
                              saveQueueAsPlaylist();
                            case 'push_server':
                              unawaited(pushQueueToServer());
                            case 'pull_server':
                              unawaited(pullQueueFromServer());
                            case 'clear_up_next':
                              clearUpNextWithUndo();
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem<String>(
                            value: 'save_playlist',
                            enabled: items.isNotEmpty,
                            child: const ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(LucideIcons.listPlus, size: 16),
                              title: Text('Save queue as playlist'),
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'push_server',
                            enabled: items.isNotEmpty,
                            child: const ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(LucideIcons.cloudUpload, size: 16),
                              title: Text('Save queue to server'),
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'pull_server',
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                LucideIcons.cloudDownload,
                                size: 16,
                              ),
                              title: Text('Get queue from server'),
                            ),
                          ),
                          if (hasUpNext)
                            const PopupMenuItem<String>(
                              value: 'clear_up_next',
                              child: ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(LucideIcons.trash2, size: 16),
                                title: Text('Clear up next'),
                              ),
                            ),
                        ],
                      )
                    else ...[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Save queue as playlist',
                        onPressed: items.isEmpty ? null : saveQueueAsPlaylist,
                        icon: const Icon(LucideIcons.listPlus, size: 16),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Save queue to server',
                        onPressed: items.isEmpty ? null : pushQueueToServer,
                        icon: const Icon(LucideIcons.cloudUpload, size: 16),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Get queue from server',
                        onPressed: pullQueueFromServer,
                        icon: const Icon(LucideIcons.cloudDownload, size: 16),
                      ),
                      if (hasUpNext)
                        TextButton(
                          onPressed: clearUpNextWithUndo,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: isTouchLayout
                                ? const Size(48, 48)
                                : Size.zero,
                            tapTargetSize: isTouchLayout
                                ? MaterialTapTargetSize.padded
                                : MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Clear up next'),
                        ),
                    ],
                    if (widget.onClose != null)
                      IconButton(
                        tooltip: 'Close queue',
                        visualDensity: VisualDensity.compact,
                        onPressed: widget.onClose,
                        icon: const Icon(LucideIcons.x, size: 17),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_filterOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceMd,
              0,
              AppTokens.spaceMd,
              AppTokens.spaceSm,
            ),
            child: Builder(
              builder: (context) {
                final searchField = TextField(
                  controller: _filterCtrl,
                  focusNode: _filterFocus,
                  onChanged: _onFilterChanged,
                  style: TextStyle(fontSize: 13, color: c.text),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Filter queue by title, artist, album…',
                    hintStyle: TextStyle(fontSize: 12.5, color: c.dim),
                    prefixIcon: Icon(
                      LucideIcons.search,
                      size: 15,
                      color: c.dim,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    suffixIcon: hasQuery
                        ? IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Clear filter',
                            onPressed: () {
                              _filterDebounce?.cancel();
                              _filterCtrl.clear();
                              setState(() => _query = '');
                            },
                            icon: Icon(LucideIcons.x, size: 14, color: c.dim),
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    filled: true,
                    fillColor: c.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      borderSide: BorderSide(color: c.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      borderSide: BorderSide(color: c.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                      borderSide: BorderSide(color: c.accent),
                    ),
                  ),
                );
                final downloadedChip = FilterChip(
                  selected: _downloadedOnly,
                  onSelected: (_) => _toggleDownloadedOnly(),
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: Icon(
                    LucideIcons.download,
                    size: 14,
                    color: _downloadedOnly ? c.accent : c.dim,
                  ),
                  label: Text(
                    'Downloaded only',
                    style: TextStyle(
                      fontSize: 12,
                      color: _downloadedOnly ? c.accent : c.text,
                    ),
                  ),
                  selectedColor: c.accentDim,
                  backgroundColor: c.card,
                  side: BorderSide(
                    color: _downloadedOnly ? c.accent : c.line,
                  ),
                );
                if (panelBox.maxWidth >= 380) {
                  return Row(
                    children: [
                      Expanded(child: searchField),
                      const SizedBox(width: 8),
                      downloadedChip,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    searchField,
                    const SizedBox(height: 6),
                    downloadedChip,
                  ],
                );
              },
            ),
          ),
        Divider(color: c.line, height: 1),
        if (pb.buildingMix)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.spaceMd,
              vertical: 8,
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(
                  'Building mix…',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.text.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: isFiltered
              ? (filteredEntries.isEmpty
                    ? Center(
                        child: Text(
                          _downloadedOnly && !hasQuery
                              ? 'No downloaded tracks in queue'
                              : (_downloadedOnly
                                    ? 'No matching downloaded tracks in queue'
                                    : 'No matching tracks in queue'),
                          style: TextStyle(fontSize: 13, color: c.dim),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppTokens.spaceXs,
                        ),
                        itemExtent: _queueItemExtent,
                        itemCount: filteredEntries.length,
                        itemBuilder: (context, idx) {
                          final entry = filteredEntries[idx];
                          return _buildQueueItemTile(
                            context: context,
                            item: entry.item,
                            queueIndex: entry.index,
                            currentIndex: queue.currentIndex,
                            isPlaying: pb.playing,
                            ctrl: ctrl,
                            showDragHandle: false,
                            showDuration: showDuration,
                            isTouchLayout: isTouchLayout,
                          );
                        },
                      ))
              : ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  itemExtent: _queueItemExtent,
                  padding: const EdgeInsets.symmetric(
                    vertical: AppTokens.spaceXs,
                  ),
                  itemCount: items.length,
                  onReorderStart: (_) => AppHaptics.medium(),
                  onReorderEnd: (_) => AppHaptics.light(),
                  onReorderItem: ctrl.reorderQueue,
                  itemBuilder: (context, idx) => _buildQueueItemTile(
                    context: context,
                    item: items[idx],
                    queueIndex: idx,
                    currentIndex: queue.currentIndex,
                    isPlaying: pb.playing,
                    ctrl: ctrl,
                    showDragHandle: true,
                    showDuration: showDuration,
                    isTouchLayout: isTouchLayout,
                  ),
                ),
        ),
      ],
    );
      },
    );
  }
}

class _AutoExtendToggleButton extends ConsumerWidget {
  const _AutoExtendToggleButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final autoExtend = ref.watch(
      settingsProvider.select((s) => s.autoExtendEnabled),
    );
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: autoExtend ? 'Auto-extend queue: ON' : 'Auto-extend queue: OFF',
      onPressed: () => ref
          .read(settingsProvider.notifier)
          .setAutoExtendEnabled(!autoExtend),
      icon: Icon(
        LucideIcons.sparkles,
        size: 16,
        color: autoExtend ? c.accent : c.text.withValues(alpha: 0.55),
      ),
    );
  }
}

Future<void> _showLayoutCustomizerSheet(BuildContext context) async {
  final width = MediaQuery.sizeOf(context).width;
  if (width < AppLayoutClass.compactMax) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => const SafeArea(
        child: SingleChildScrollView(child: _LayoutCustomizerSheet()),
      ),
    );
  } else {
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: context.colors.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: const SingleChildScrollView(child: _LayoutCustomizerSheet()),
        ),
      ),
    );
  }
}

class _LayoutCustomizerSheet extends ConsumerWidget {
  const _LayoutCustomizerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final cfg = ref.watch(
      settingsProvider.select(
        (s) => (
          layout: s.expandedPlayerLayout,
          showAudioSpecs: s.expandedShowAudioSpecs,
          showBottomBar: s.expandedShowBottomBar,
          showSidePanel: s.expandedShowSidePanel,
          defaultPanelTab: s.expandedDefaultPanelTab,
          showVisualizer: s.expandedShowVisualizer,
        ),
      ),
    );
    final notifier = ref.read(settingsProvider.notifier);
    final isWide = MediaQuery.sizeOf(context).width >= 720;
    final isDockedSpecs = cfg.layout == 'docked_specs';
    final supportsWideOrDocked = isWide || isDockedSpecs;

    return Padding(
      padding: const EdgeInsets.all(AppTokens.spaceLg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.slidersHorizontal, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Text(
                'Customize layout',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            'Layout preset',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: c.dim,
            ),
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Row(
            children: [
              Expanded(
                child: _LayoutPresetCard(
                  icon: LucideIcons.disc3,
                  title: 'Immersive',
                  subtitle: 'Centered large artwork',
                  selected: cfg.layout != 'docked_specs',
                  onTap: () {
                    AppHaptics.selection();
                    unawaited(notifier.setExpandedPlayerLayout('immersive'));
                  },
                ),
              ),
              const SizedBox(width: AppTokens.spaceSm),
              Expanded(
                child: _LayoutPresetCard(
                  icon: LucideIcons.layoutGrid,
                  title: 'Docked + Specs',
                  subtitle: 'Horizontal cover & bottom bar',
                  selected: cfg.layout == 'docked_specs',
                  onTap: () {
                    AppHaptics.selection();
                    unawaited(notifier.setExpandedPlayerLayout('docked_specs'));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.spaceMd),
          Divider(color: c.line, height: 1),
          const SizedBox(height: AppTokens.spaceSm),
          _LayoutToggleRow(
            title: 'Inline audio specs',
            subtitle: 'Year, codec, bitrate & file info',
            value: cfg.showAudioSpecs,
            onChanged: (v) {
              AppHaptics.selection();
              unawaited(notifier.setExpandedShowAudioSpecs(v));
            },
          ),
          _LayoutToggleRow(
            title: 'Persistent bottom bar',
            subtitle: supportsWideOrDocked
                ? 'Anchor transport controls at the bottom'
                : 'Available on wide screens or Docked + Specs layout',
            value: cfg.showBottomBar,
            enabled: supportsWideOrDocked,
            onChanged: (v) {
              AppHaptics.selection();
              unawaited(notifier.setExpandedShowBottomBar(v));
            },
          ),
          _LayoutToggleRow(
            title: 'Queue / Lyrics panel',
            subtitle: supportsWideOrDocked
                ? 'Show split Queue & Lyrics panel'
                : 'Available on wide screens or Docked + Specs layout',
            value: cfg.showSidePanel,
            enabled: supportsWideOrDocked,
            onChanged: (v) {
              AppHaptics.selection();
              unawaited(notifier.setExpandedShowSidePanel(v));
            },
          ),
          _LayoutToggleRow(
            title: 'Ambient visualizer',
            subtitle: 'Subtle animated bars synced to playback',
            value: cfg.showVisualizer,
            onChanged: (v) {
              AppHaptics.selection();
              unawaited(notifier.setExpandedShowVisualizer(v));
            },
          ),
          const SizedBox(height: AppTokens.spaceSm),
          Divider(color: c.line, height: 1),
          const SizedBox(height: AppTokens.spaceMd),
          Opacity(
            opacity: supportsWideOrDocked ? 1.0 : 0.48,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Default side panel tab',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                      if (!supportsWideOrDocked) ...[
                        const SizedBox(height: 1),
                        Text(
                          'Wide screens or Docked + Specs only',
                          style: TextStyle(fontSize: 11.5, color: c.dim),
                        ),
                      ],
                    ],
                  ),
                ),
                _DefaultTabChip(
                  icon: LucideIcons.micVocal,
                  label: 'Lyrics',
                  selected: cfg.defaultPanelTab == 'lyrics',
                  onTap: supportsWideOrDocked
                      ? () {
                          AppHaptics.selection();
                          unawaited(
                            notifier.setExpandedDefaultPanelTab('lyrics'),
                          );
                        }
                      : null,
                ),
                const SizedBox(width: 6),
                _DefaultTabChip(
                  icon: LucideIcons.listMusic,
                  label: 'Queue',
                  selected: cfg.defaultPanelTab != 'lyrics',
                  onTap: supportsWideOrDocked
                      ? () {
                          AppHaptics.selection();
                          unawaited(
                            notifier.setExpandedDefaultPanelTab('queue'),
                          );
                        }
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LayoutPresetCard extends StatelessWidget {
  const _LayoutPresetCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.accentDim : c.card,
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            border: Border.all(
              color: selected ? c.accent : c.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: selected ? c.accent : c.dim),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? c.accent : c.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: c.dim),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LayoutToggleRow extends StatelessWidget {
  const _LayoutToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: enabled ? 1.0 : 0.48,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        onTap: enabled ? () => onChanged(!value) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: c.dim),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Switch.adaptive(
                value: value,
                onChanged: enabled ? onChanged : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DefaultTabChip extends StatelessWidget {
  const _DefaultTabChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.accentDim : c.card,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? c.accent : c.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: selected ? c.accent : c.dim),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? c.accent : c.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AudioSpecsBar extends ConsumerWidget {
  const _AudioSpecsBar({
    required this.track,
    required this.accentColor,
    this.compact = false,
  });

  final Track track;
  final Color accentColor;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final streamInfo = ref.watch(
      playbackProvider.select(
        (s) => (
          quality: s.effectiveQuality,
          measuredKbps: s.measuredAudioBitrate,
        ),
      ),
    );
    final eq = streamInfo.quality;
    final isTranscoding =
        eq != null && eq.requestFormat != null && eq.requestFormat!.isNotEmpty;
    final effectiveCodec =
        eq != null &&
                eq.effectiveFormat.isNotEmpty &&
                eq.effectiveFormat != 'raw'
            ? eq.effectiveFormat.toUpperCase()
            : track.suffix.trim().toUpperCase();
    final measured =
        streamInfo.measuredKbps != null && streamInfo.measuredKbps! > 0
            ? streamInfo.measuredKbps!.round()
            : 0;
    final kbps = measured > 0
        ? measured
        : (eq != null && eq.effectiveBitrate > 0
              ? eq.effectiveBitrate
              : track.bitRate);

    final parts = <String>[];
    if (track.year > 0) {
      parts.add('${track.year}');
    }
    if (effectiveCodec.isNotEmpty) {
      if (isTranscoding &&
          track.suffix.trim().isNotEmpty &&
          track.suffix.trim().toUpperCase() != effectiveCodec) {
        parts.add('$effectiveCodec (${track.suffix.trim().toUpperCase()})');
      } else {
        parts.add(effectiveCodec);
      }
    }
    if (kbps > 0) {
      parts.add('$kbps kbps');
    }
    if (!isTranscoding && track.size > 0) {
      final mb = track.size / (1024 * 1024);
      if (mb >= 0.1) {
        parts.add('${mb.toStringAsFixed(1)} MB');
      }
    }
    if (!compact && track.genre.trim().isNotEmpty && parts.length < 4) {
      parts.add(track.genre.trim());
    }

    if (parts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        onTap: () => unawaited(showQualityPicker(context, ref)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.audioLines,
                size: 12,
                color: c.text.withValues(alpha: 0.56),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  parts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 11.5 : 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.15,
                    color: c.text.withValues(alpha: 0.64),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AmbientVisualizerBar extends ConsumerStatefulWidget {
  const _AmbientVisualizerBar({
    required this.accentColor,
    this.height = 26,
    this.barCount = 24,
  });

  final Color accentColor;
  final double height;
  final int barCount;

  @override
  ConsumerState<_AmbientVisualizerBar> createState() =>
      _AmbientVisualizerBarState();
}

class _AmbientVisualizerBarState extends ConsumerState<_AmbientVisualizerBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  final Stopwatch _frameClock = Stopwatch();
  int _lastTickUs = 0;
  late List<double> _displayBands;
  late List<double> _targetBands;
  PlaybackController? _boundController;
  StreamSubscription<List<double>>? _visualizerSub;
  bool _acquiredVisualizer = false;
  bool _disableAnimations = false;
  bool _playing = false;

  // Frame-rate-independent exponential smoothing rates (1/s) tuned for crisp,
  // punchy reactivity across 30-480 Hz / VRR displays: near-instant attack
  // snap-up with musical gravity decay.
  static const double _attackRatePerSec = 180.0;
  static const double _decayRatePerSec = 18.0;

  @override
  void initState() {
    super.initState();
    _displayBands = List<double>.filled(widget.barCount, 0.0);
    _targetBands = List<double>.filled(widget.barCount, 0.0);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addListener(_onFrameTick);
    _bindVisualizer(ref.read(playbackControllerProvider));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _bindVisualizer(ref.read(playbackControllerProvider));
    _syncPlayback(ref.read(playbackProvider).playing);
  }

  @override
  void didUpdateWidget(covariant _AmbientVisualizerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.barCount != widget.barCount) {
      _displayBands = List<double>.filled(widget.barCount, 0.0);
      _targetBands = List<double>.filled(widget.barCount, 0.0);
    }
    _bindVisualizer(ref.read(playbackControllerProvider));
  }

  void _bindVisualizer(PlaybackController ctrl) {
    if (identical(_boundController, ctrl)) {
      if (ctrl.supportsRealVisualizer && !_acquiredVisualizer) {
        _acquiredVisualizer = true;
        unawaited(
          ctrl.acquireVisualizer().then((_) {
            if (mounted && !ctrl.supportsRealVisualizer) {
              setState(() {});
            }
          }),
        );
        _visualizerSub = ctrl.visualizerBandsStream.listen(_onVisualizerBands);
      } else if (!ctrl.supportsRealVisualizer && _acquiredVisualizer) {
        _unbindVisualizer();
      }
      return;
    }
    _unbindVisualizer();
    _boundController = ctrl;
    if (!ctrl.supportsRealVisualizer) return;

    _acquiredVisualizer = true;
    unawaited(
      ctrl.acquireVisualizer().then((_) {
        if (mounted && !ctrl.supportsRealVisualizer) {
          setState(() {});
        }
      }),
    );
    _visualizerSub = ctrl.visualizerBandsStream.listen(_onVisualizerBands);
  }

  void _unbindVisualizer() {
    final hadAcquired = _acquiredVisualizer;
    _acquiredVisualizer = false;
    unawaited(_visualizerSub?.cancel());
    _visualizerSub = null;
    final ctrl = _boundController;
    _boundController = null;
    if (ctrl != null && hadAcquired) {
      unawaited(ctrl.releaseVisualizer());
    }
  }

  void _onVisualizerBands(List<double> incoming) {
    if (!mounted) return;
    if (!_useRealVisualizer) {
      setState(() {});
      return;
    }
    final count = _targetBands.length;
    if (count == 0) return;
    if (incoming.isEmpty) {
      for (var i = 0; i < count; i++) {
        _targetBands[i] = 0.0;
      }
      if (!_useRealVisualizer) {
        setState(() {});
      }
    } else if (incoming.length == count) {
      for (var i = 0; i < count; i++) {
        _targetBands[i] = incoming[i].clamp(0.0, 1.0);
      }
    } else {
      for (var i = 0; i < count; i++) {
        final pos = (i * (incoming.length - 1)) / math.max(1, count - 1);
        final lo = pos.floor().clamp(0, incoming.length - 1);
        final hi = pos.ceil().clamp(0, incoming.length - 1);
        final frac = pos - lo;
        final v = incoming[lo] * (1.0 - frac) + incoming[hi] * frac;
        _targetBands[i] = v.clamp(0.0, 1.0);
      }
    }
    if (_playing && !_disableAnimations && !_controller.isAnimating) {
      _startFrameClock();
      unawaited(_controller.repeat());
    }
  }

  void _startFrameClock() {
    _frameClock
      ..reset()
      ..start();
    _lastTickUs = 0;
  }

  void _stopFrameClock() {
    _frameClock.stop();
    _lastTickUs = 0;
  }

  bool get _useRealVisualizer => _boundController?.supportsRealVisualizer == true;

  void _onFrameTick() {
    if (!_useRealVisualizer) return;
    final nowUs = _frameClock.elapsedMicroseconds;
    final dtSec = _lastTickUs == 0
        ? (1.0 / 60.0)
        : ((nowUs - _lastTickUs) / 1000000.0).clamp(0.0005, 0.1);
    _lastTickUs = nowUs;

    final attackAlpha = 1.0 - math.exp(-_attackRatePerSec * dtSec);
    final decayAlpha = 1.0 - math.exp(-_decayRatePerSec * dtSec);

    var anyActive = false;
    final active = _playing && !_disableAnimations;
    for (var i = 0; i < _displayBands.length; i++) {
      final target = active ? _targetBands[i] : 0.0;
      final current = _displayBands[i];
      var next = target > current
          ? current + (target - current) * attackAlpha
          : current + (target - current) * decayAlpha;
      if (next < 0.004) next = 0.0;
      _displayBands[i] = next;
      if (next > 0.0) anyActive = true;
    }
    if (!active && !anyActive && _controller.isAnimating) {
      _stopFrameClock();
      _controller.stop();
    }
  }

  void _syncPlayback(bool playing) {
    _playing = playing;
    if (!playing && _useRealVisualizer) {
      for (var i = 0; i < _targetBands.length; i++) {
        _targetBands[i] = 0.0;
      }
    }
    if (_disableAnimations) {
      if (_controller.isAnimating) {
        _stopFrameClock();
        _controller.stop();
      }
      for (var i = 0; i < _displayBands.length; i++) {
        _displayBands[i] = 0.0;
      }
      return;
    }
    if (playing) {
      if (!_controller.isAnimating) {
        _startFrameClock();
        unawaited(_controller.repeat());
      }
    } else if (!_useRealVisualizer) {
      if (_controller.isAnimating) {
        _stopFrameClock();
        _controller.stop();
      }
    } else {
      // Keep animating briefly while real bars smoothly decay to baseline.
      final hasResidual = _displayBands.any((v) => v > 0.0);
      if (!hasResidual && _controller.isAnimating) {
        _stopFrameClock();
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _unbindVisualizer();
    _controller.removeListener(_onFrameTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(playbackProvider.select((s) => s.playing));
    ref.watch(activeServerProvider.select((s) => s?.isOnzoku));
    final ctrl = ref.read(playbackControllerProvider);
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _bindVisualizer(ctrl);
    _syncPlayback(playing);

    if (!_useRealVisualizer) {
      if (_controller.isAnimating) {
        _stopFrameClock();
        _controller.stop();
      }
      return const SizedBox.shrink();
    }

    return RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: CustomPaint(
          painter: _AmbientVisualizerPainter(
            animation: _controller,
            accentColor: widget.accentColor,
            barCount: widget.barCount,
            realBands: _displayBands,
          ),
        ),
      ),
    );
  }
}

class _AmbientVisualizerPainter extends CustomPainter {
  _AmbientVisualizerPainter({
    required this.animation,
    required this.accentColor,
    required this.barCount,
    required this.realBands,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color accentColor;
  final int barCount;
  final List<double> realBands;
  final Paint _paint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || barCount <= 0) return;
    if (realBands.length != barCount) return;

    final gap = 3.0;
    final totalGaps = gap * (barCount - 1);
    final barWidth = ((size.width - totalGaps) / barCount).clamp(2.0, 10.0);
    final totalWidth = barWidth * barCount + totalGaps;
    final startX = (size.width - totalWidth) / 2;
    final radius = Radius.circular(barWidth / 2);

    for (var i = 0; i < barCount; i++) {
      final level = realBands[i].clamp(0.0, 1.0);
      _paint.color = accentColor.withValues(
        alpha: (0.28 + level * 0.56).clamp(0.28, 0.84),
      );
      final barHeight = 3.0 + (size.height - 3.0) * level;
      final left = startX + i * (barWidth + gap);
      final top = size.height - barHeight;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, barWidth, barHeight),
          radius,
        ),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientVisualizerPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.barCount != barCount ||
      oldDelegate.animation != animation ||
      oldDelegate.realBands != realBands;
}

class _WideDockedSpecsBody extends ConsumerWidget {
  const _WideDockedSpecsBody({
    required this.track,
    required this.fullscreen,
    required this.showRightPanel,
    required this.controlsVisible,
    required this.rightTab,
    required this.dynamicAccent,
    required this.showAudioSpecs,
    required this.showVisualizer,
    required this.showInlineControls,
    required this.onSelectTab,
  });

  final Track track;
  final bool fullscreen;
  final bool showRightPanel;
  final bool controlsVisible;
  final int rightTab;
  final Color dynamicAccent;
  final bool showAudioSpecs;
  final bool showVisualizer;
  final bool showInlineControls;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        activeSrv != null && !usesPublicShareFor(activeSrv, publicShare, track.id);
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    final lyricsAsync = ref.watch(trackLyricsProvider(track.id));
    final entries = lyricsAsync.asData?.value;
    final preferredEntry = entries == null
        ? null
        : selectPreferredLyrics(entries);
    final noLyricsLoaded =
        !lyricsAsync.isLoading &&
        (entries == null ||
            entries.isEmpty ||
            preferredEntry == null ||
            prepareLyrics(preferredEntry).mode == LyricsMode.none);
    final isFullscreenLyrics = fullscreen && rightTab == 1;
    final autoHideEmptyFullscreen =
        isFullscreenLyrics && noLyricsLoaded && !controlsVisible;
    final effectiveShowRightPanel = showRightPanel && !autoHideEmptyFullscreen;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        fullscreen ? AppTokens.space2xl : AppTokens.spaceXl,
        AppTokens.spaceSm,
        fullscreen ? AppTokens.space2xl : AppTokens.spaceXl,
        showInlineControls ? AppTokens.spaceXl : AppTokens.spaceMd,
      ),
      child: LayoutBuilder(
        builder: (context, outerBox) {
          final gap = fullscreen ? 28.0 : 24.0;
          const minLeftWidth = 280.0;
          final maxPanelWidth = math.max(
            0.0,
            outerBox.maxWidth - minLeftWidth - gap,
          );
          final canShowSidePanel =
              effectiveShowRightPanel && maxPanelWidth >= 260.0;
          final targetPanelWidth = (outerBox.maxWidth * 0.44)
              .clamp(260.0, math.min(560.0, math.max(260.0, maxPanelWidth)))
              .toDouble();
          final rightPanelChild = _SplitRightPanel(
            queueCount: queueCount,
            rightTab: rightTab,
            isFullscreenLyrics: isFullscreenLyrics,
            fullscreen: fullscreen,
            controlsVisible: controlsVisible,
            dynamicAccent: dynamicAccent,
            onSelectTab: onSelectTab,
          );

          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, leftBox) {
                    final horizontalHero = leftBox.maxWidth >= 420;
                    final coverDim = horizontalHero
                        ? (leftBox.maxWidth * (canShowSidePanel ? 0.34 : 0.28))
                              .clamp(136.0, 260.0)
                        : (leftBox.maxWidth * 0.62).clamp(136.0, 240.0);

                    final coverWidget = RepaintBoundary(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusXl,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.42),
                              blurRadius: 34,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusXl,
                          ),
                          child: SizedBox(
                            width: coverDim,
                            height: coverDim,
                            child: QueueTrackPager(
                              emptyBuilder: (_) => CoverArtView(
                                coverIdOrUrl: trackCoverId(track),
                                size: coverDim,
                                radius: AppTokens.radiusXl,
                              ),
                              itemBuilder: (_, item) => CoverArtView(
                                coverIdOrUrl: trackCoverId(item.track),
                                size: coverDim,
                                radius: AppTokens.radiusXl,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );

                    final metaColumn = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  MarqueeText(
                                    track.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(fontSize: 24),
                                  ),
                                  const SizedBox(height: 6),
                                  _TrackArtistAlbumLine(
                                    track: track,
                                    accentColor: dynamicAccent,
                                    linksEnabled: hasAccount,
                                    onNavigateAway: () => ref
                                        .read(playerSurfaceProvider.notifier)
                                        .collapseToMini(),
                                  ),
                                ],
                              ),
                            ),
                            if (hasAccount) ...[
                              const SizedBox(width: 6),
                              _TrackStarButton(
                                track: track,
                                accentColor: dynamicAccent,
                              ),
                            ],
                            Builder(
                              builder: (btnCtx) => IconButton(
                                tooltip: 'More track options',
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  final box =
                                      btnCtx.findRenderObject() as RenderBox?;
                                  final pos = box == null
                                      ? Offset.zero
                                      : box.localToGlobal(
                                          Offset(
                                            box.size.width / 2,
                                            box.size.height,
                                          ),
                                        );
                                  unawaited(
                                    showTrackContextMenuAt(
                                      context: context,
                                      ref: ref,
                                      track: track,
                                      globalPos: pos,
                                      includePlay: false,
                                      includeAlbumAction:
                                          track.albumId.isNotEmpty,
                                      onNavigateAway: () => ref
                                          .read(playerSurfaceProvider.notifier)
                                          .collapseToMini(),
                                    ),
                                  );
                                },
                                icon: Icon(
                                  LucideIcons.moreVertical,
                                  size: 19,
                                  color: c.text.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (showAudioSpecs) ...[
                          const SizedBox(height: 12),
                          _AudioSpecsBar(
                            track: track,
                            accentColor: dynamicAccent,
                          ),
                        ],
                      ],
                    );

                    return Center(
                      child: SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: canShowSidePanel ? 680 : 860,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (horizontalHero)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    coverWidget,
                                    const SizedBox(width: AppTokens.spaceXl),
                                    Expanded(child: metaColumn),
                                  ],
                                )
                              else ...[
                                Center(child: coverWidget),
                                const SizedBox(height: AppTokens.spaceLg),
                                metaColumn,
                              ],
                              if (showVisualizer) ...[
                                const SizedBox(height: AppTokens.spaceLg),
                                _AmbientVisualizerBar(
                                  accentColor: dynamicAccent,
                                  height: 38,
                                  barCount: 32,
                                ),
                              ],
                              if (showInlineControls) ...[
                                const SizedBox(height: AppTokens.spaceLg),
                                _InlineTransportControls(
                                  track: track,
                                  showVolume: true,
                                  controlsVisible: controlsVisible,
                                  dynamicAccent: dynamicAccent,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  end: canShowSidePanel ? 1.0 : 0.0,
                ),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                child: rightPanelChild,
                builder: (context, t, panelChild) {
                  if (t <= 0.001) return const SizedBox.shrink();
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: gap * t),
                      SizedBox(
                        width: targetPanelWidth * t,
                        child: ClipRect(
                          child: Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            child: OverflowBox(
                              alignment: Alignment.centerLeft,
                              minWidth: targetPanelWidth,
                              maxWidth: targetPanelWidth,
                              child: panelChild,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CompactDockedSpecsBody extends ConsumerWidget {
  const _CompactDockedSpecsBody({
    required this.track,
    required this.showRightPanel,
    required this.rightTab,
    required this.dynamicAccent,
    required this.showAudioSpecs,
    required this.showVisualizer,
    required this.showInlineControls,
    required this.onSelectTab,
  });

  final Track track;
  final bool showRightPanel;
  final int rightTab;
  final Color dynamicAccent;
  final bool showAudioSpecs;
  final bool showVisualizer;
  final bool showInlineControls;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        activeSrv != null && !usesPublicShareFor(activeSrv, publicShare, track.id);
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceLg,
            AppTokens.spaceXs,
            AppTokens.spaceLg,
            AppTokens.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  RepaintBoundary(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        child: SizedBox(
                          width: 84,
                          height: 84,
                          child: QueueTrackPager(
                            emptyBuilder: (_) => CoverArtView(
                              coverIdOrUrl: trackCoverId(track),
                              size: 84,
                              radius: AppTokens.radiusMd,
                            ),
                            itemBuilder: (_, item) => CoverArtView(
                              coverIdOrUrl: trackCoverId(item.track),
                              size: 84,
                              radius: AppTokens.radiusMd,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MarqueeText(
                          track.title,
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontSize: 18.5),
                        ),
                        const SizedBox(height: 4),
                        _TrackArtistAlbumLine(
                          track: track,
                          accentColor: dynamicAccent,
                          linksEnabled: hasAccount,
                          onNavigateAway: () => ref
                              .read(playerSurfaceProvider.notifier)
                              .collapseToMini(),
                        ),
                      ],
                    ),
                  ),
                  if (hasAccount)
                    _TrackStarButton(track: track, accentColor: dynamicAccent),
                  Builder(
                    builder: (btnCtx) => IconButton(
                      tooltip: 'More track options',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final box = btnCtx.findRenderObject() as RenderBox?;
                        final pos = box == null
                            ? Offset.zero
                            : box.localToGlobal(
                                Offset(box.size.width / 2, box.size.height),
                              );
                        unawaited(
                          showTrackContextMenuAt(
                            context: context,
                            ref: ref,
                            track: track,
                            globalPos: pos,
                            includePlay: false,
                            includeAlbumAction: track.albumId.isNotEmpty,
                            onNavigateAway: () => ref
                                .read(playerSurfaceProvider.notifier)
                                .collapseToMini(),
                          ),
                        );
                      },
                      icon: Icon(
                        LucideIcons.moreVertical,
                        size: 18,
                        color: c.text.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ],
              ),
              if (showAudioSpecs) ...[
                const SizedBox(height: 8),
                _AudioSpecsBar(
                  track: track,
                  accentColor: dynamicAccent,
                  compact: true,
                ),
              ],
              if (showVisualizer) ...[
                const SizedBox(height: 8),
                _AmbientVisualizerBar(
                  accentColor: dynamicAccent,
                  height: 24,
                  barCount: 22,
                ),
              ],
            ],
          ),
        ),
        if (showRightPanel)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.spaceMd,
                0,
                AppTokens.spaceMd,
                AppTokens.spaceSm,
              ),
              child: _SplitRightPanel(
                queueCount: queueCount,
                rightTab: rightTab,
                isFullscreenLyrics: false,
                fullscreen: false,
                controlsVisible: true,
                dynamicAccent: dynamicAccent,
                onSelectTab: onSelectTab,
              ),
            ),
          )
        else
          const Spacer(),
        if (showInlineControls)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.spaceLg,
              AppTokens.spaceXs,
              AppTokens.spaceLg,
              AppTokens.spaceMd,
            ),
            child: _InlineTransportControls(
              track: track,
              showVolume: false,
              controlsVisible: true,
              dynamicAccent: dynamicAccent,
            ),
          ),
      ],
    );
  }
}

class _DockedBottomTransportBar extends ConsumerWidget {
  const _DockedBottomTransportBar({
    required this.track,
    required this.isWide,
    required this.controlsVisible,
    required this.dynamicAccent,
  });

  final Track track;
  final bool isWide;
  final bool controlsVisible;
  final Color dynamicAccent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final onDynAccent =
        ThemeData.estimateBrightnessForColor(dynamicAccent) == Brightness.dark
            ? Colors.white
            : Colors.black;
    final playing = ref.watch(playbackProvider.select((s) => s.playing));
    final buffering = ref.watch(playbackProvider.select((s) => s.buffering));
    final shuffled = ref.watch(playbackProvider.select((s) => s.queue.shuffled));
    final repeatMode = ref.watch(
      playbackProvider.select((s) => s.queue.repeatMode),
    );
    final hasNext = ref.watch(playbackProvider.select((s) => s.queue.hasNext));
    final volume = ref.watch(playbackProvider.select((s) => s.volume));
    final castInfo = ref.watch(
      castProvider.select(
        (s) => (
          supported: s.isSupported,
          active: s.isConnected || s.isConnecting,
        ),
      ),
    );
    final ctrl = ref.read(playbackControllerProvider);
    final tightCompact = !isWide && MediaQuery.sizeOf(context).width < 420;

    final transportButtons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: shuffled ? 'Shuffle on' : 'Shuffle off',
          visualDensity: VisualDensity.compact,
          onPressed: () {
            AppHaptics.selection();
            unawaited(ctrl.toggleShuffle());
          },
          icon: Icon(
            LucideIcons.shuffle,
            size: 19,
            color: shuffled ? dynamicAccent : c.text.withValues(alpha: 0.76),
          ),
        ),
        if (!tightCompact) const SizedBox(width: 4),
        IconButton(
          tooltip: 'Previous',
          visualDensity: VisualDensity.compact,
          onPressed: () {
            AppHaptics.light();
            unawaited(ctrl.previous());
          },
          icon: Icon(LucideIcons.skipBack, size: 22, color: c.text),
        ),
        SizedBox(width: tightCompact ? 2 : 6),
        FilledButton(
          onPressed: () {
            AppHaptics.light();
            unawaited(ctrl.togglePlayPause());
          },
          style: FilledButton.styleFrom(
            backgroundColor: dynamicAccent,
            foregroundColor: onDynAccent,
            shape: const CircleBorder(),
            padding: EdgeInsets.zero,
            minimumSize: const Size(48, 48),
          ),
          child: buffering
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: onDynAccent,
                  ),
                )
              : Icon(
                  playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 26,
                ),
        ),
        SizedBox(width: tightCompact ? 2 : 6),
        IconButton(
          tooltip: 'Next',
          visualDensity: VisualDensity.compact,
          onPressed: hasNext
              ? () {
                  AppHaptics.light();
                  unawaited(ctrl.next());
                }
              : null,
          icon: Icon(
            LucideIcons.skipForward,
            size: 22,
            color: hasNext ? c.text : c.text.withValues(alpha: 0.36),
          ),
        ),
        if (!tightCompact) const SizedBox(width: 4),
        IconButton(
          tooltip: repeatMode.label,
          visualDensity: VisualDensity.compact,
          onPressed: () {
            AppHaptics.selection();
            unawaited(ctrl.cycleRepeatMode());
          },
          icon: Icon(
            repeatMode == RepeatMode.one
                ? LucideIcons.repeat1
                : LucideIcons.repeat,
            size: 19,
            color: repeatMode != RepeatMode.off
                ? dynamicAccent
                : c.text.withValues(alpha: 0.76),
          ),
        ),
      ],
    );

    return AnimatedOpacity(
      opacity: controlsVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 320),
      child: IgnorePointer(
        ignoring: !controlsVisible,
        child: Container(
          decoration: BoxDecoration(
            color: c.bg.withValues(alpha: 0.74),
            border: Border(
              top: BorderSide(color: c.text.withValues(alpha: 0.14)),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            isWide
                ? AppTokens.spaceXl
                : (tightCompact ? AppTokens.spaceMd : AppTokens.spaceLg),
            AppTokens.spaceSm,
            isWide
                ? AppTokens.spaceXl
                : (tightCompact ? AppTokens.spaceMd : AppTokens.spaceLg),
            AppTokens.spaceMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ExpandedSeekSection(track: track, dynamicAccent: dynamicAccent),
              const SizedBox(height: 6),
              if (isWide)
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          CoverArtView(
                            coverIdOrUrl: trackCoverId(track),
                            size: 38,
                            radius: 7,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                  ),
                                ),
                                if (track.formattedArtist.isNotEmpty)
                                  Text(
                                    track.formattedArtist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.text.withValues(alpha: 0.70),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    transportButtons,
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (ref.watch(
                            sharedSessionProvider.select((s) => s.supported),
                          )) ...[
                            IconButton(
                              tooltip: 'Listening session',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                AppHaptics.light();
                                unawaited(showSessionsSheet(context, ref));
                              },
                              icon: Icon(
                                LucideIcons.monitorSpeaker,
                                size: 18,
                                color: ref.watch(
                                  sharedSessionProvider.select(
                                    (s) => s.isHighlightActive,
                                  ),
                                )
                                    ? dynamicAccent
                                    : c.text.withValues(alpha: 0.76),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          if (castInfo.supported) ...[
                            IconButton(
                              tooltip: 'Cast',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                AppHaptics.light();
                                unawaited(showCastSheet(context, ref));
                              },
                              icon: Icon(
                                LucideIcons.cast,
                                size: 18,
                                color: castInfo.active
                                    ? dynamicAccent
                                    : c.text.withValues(alpha: 0.76),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Icon(
                            volume == 0
                                ? LucideIcons.volumeX
                                : LucideIcons.volume2,
                            size: 16,
                            color: c.text.withValues(alpha: 0.76),
                          ),
                          Flexible(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: dynamicAccent,
                                  inactiveTrackColor:
                                      dynamicAccent.withValues(alpha: 0.24),
                                  thumbColor: dynamicAccent,
                                ),
                                child: Semantics(
                                  label: 'Volume',
                                  child: Slider(
                                    value: volume,
                                    semanticFormatterCallback: (v) =>
                                        '${(v * 100).round()}%',
                                    onChanged: ctrl.setVolume,
                                    onChangeEnd: (v) => ref
                                        .read(settingsProvider.notifier)
                                        .setVolume(v),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      transportButtons,
                      if (castInfo.supported)
                        Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            tooltip: 'Cast',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              AppHaptics.light();
                              unawaited(showCastSheet(context, ref));
                            },
                            icon: Icon(
                              LucideIcons.cast,
                              size: 19,
                              color: castInfo.active
                                  ? dynamicAccent
                                  : c.text.withValues(alpha: 0.76),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Supported playback speed presets (`0.5x`–`2.0x`).
const List<double> kPlaybackSpeedPresets = [
  0.5,
  0.75,
  1.0,
  1.25,
  1.5,
  1.75,
  2.0,
];

/// Formats a playback speed multiplier cleanly (e.g. `1.0x`, `1.25x`, `0.75x`).
String formatPlaybackSpeed(double speed) {
  final tenths = speed * 10;
  if ((tenths - tenths.round()).abs() < 0.01) {
    return '${speed.toStringAsFixed(1)}x';
  }
  return '${speed.toStringAsFixed(2)}x';
}

class _SpeedPillButton extends StatelessWidget {
  const _SpeedPillButton({
    required this.speed,
    required this.accentColor,
    required this.onTap,
    this.lockedBySession = false,
  });

  final double speed;
  final Color accentColor;
  final VoidCallback onTap;
  final bool lockedBySession;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isCustom = !lockedBySession && (speed - 1.0).abs() > 0.01;
    return Tooltip(
      message: lockedBySession
          ? 'Locked to 1.0× during multi-device session'
          : 'Playback speed (${formatPlaybackSpeed(speed)})',
      child: Material(
        color: isCustom
            ? accentColor.withValues(alpha: 0.18)
            : c.text.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: isCustom
                ? accentColor.withValues(alpha: 0.55)
                : c.text.withValues(alpha: 0.16),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            AppHaptics.selection();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (lockedBySession) ...[
                  Icon(
                    LucideIcons.lock,
                    size: 11,
                    color: c.text.withValues(alpha: 0.65),
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  formatPlaybackSpeed(speed),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isCustom
                        ? accentColor
                        : c.text.withValues(
                            alpha: lockedBySession ? 0.65 : 0.85,
                          ),
                    fontFeatures: const [FontFeature.tabularFigures()],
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

class _SleepTimerButton extends StatelessWidget {
  const _SleepTimerButton({
    required this.isActive,
    required this.accentColor,
    required this.onTap,
    this.compact = false,
  });

  final bool isActive;
  final Color accentColor;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (!isActive) {
      return IconButton(
        tooltip: 'Sleep timer & playback speed',
        constraints: compact
            ? const BoxConstraints(minWidth: 36, minHeight: 36)
            : null,
        padding: compact ? EdgeInsets.zero : null,
        style: compact
            ? IconButton.styleFrom(
                minimumSize: const Size(36, 36),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )
            : null,
        onPressed: () {
          AppHaptics.selection();
          onTap();
        },
        icon: Icon(
          LucideIcons.moon,
          size: 19,
          color: c.text.withValues(alpha: 0.8),
        ),
      );
    }

    return Consumer(
      builder: (_, ref, _) {
        final remaining = ref.watch(
          playbackProvider.select((s) => s.sleepTimer.formattedRemaining),
        );
        return Tooltip(
          message: 'Sleep timer ($remaining)',
          child: Material(
            color: accentColor.withValues(alpha: 0.18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
              side: BorderSide(color: accentColor.withValues(alpha: 0.55)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                AppHaptics.selection();
                onTap();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.moon, size: 15, color: accentColor),
                    const SizedBox(width: 4),
                    Text(
                      remaining,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Opens the combined Sleep Timer & Playback Speed bottom sheet.
Future<void> showSleepAndSpeedSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (sheetCtx) => const _SleepAndSpeedSheet(),
  );
}

class _SleepAndSpeedSheet extends ConsumerWidget {
  const _SleepAndSpeedSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (
          sleepTimer: s.sleepTimer,
          playbackSpeed: s.playbackSpeed,
          isSpeedLocked: s.isPlaybackSpeedLockedBySession,
        ),
      ),
    );
    final ctrl = ref.read(playbackControllerProvider);
    final sleepTimer = pb.sleepTimer;
    final speed = pb.playbackSpeed;
    final isSpeedLocked = pb.isSpeedLocked;
    final isCustomSpeed = !isSpeedLocked && (speed - 1.0).abs() > 0.01;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        decoration: BoxDecoration(
          color: c.elevated,
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
          border: Border.all(color: c.line),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: c.text.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Row(
              children: [
                Icon(LucideIcons.gauge, size: 18, color: c.accent),
                const SizedBox(width: 8),
                Text(
                  'Playback Speed',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isCustomSpeed ? c.accentDim : c.card,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isCustomSpeed ? c.accentLine : c.line,
                    ),
                  ),
                  child: Text(
                    formatPlaybackSpeed(speed),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isCustomSpeed ? c.accent : c.dim,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (isCustomSpeed) ...[
                  const SizedBox(width: 6),
                  TextButton(
                    onPressed: () {
                      AppHaptics.selection();
                      unawaited(ctrl.setPlaybackSpeed(1.0));
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Reset', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ],
            ),
            if (isSpeedLocked) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(LucideIcons.lock, size: 13, color: c.dim),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Locked to 1.0× during multi-device session',
                      style: TextStyle(
                        fontSize: 12,
                        color: c.dim,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in kPlaybackSpeedPresets)
                  _SheetOptionChip(
                    label: formatPlaybackSpeed(preset),
                    selected: (speed - preset).abs() < 0.01,
                    enabled: !isSpeedLocked,
                    onTap: () {
                      AppHaptics.selection();
                      unawaited(ctrl.setPlaybackSpeed(preset));
                    },
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Divider(color: c.line, height: 1),
            ),
            Row(
              children: [
                Icon(
                  LucideIcons.moon,
                  size: 18,
                  color: sleepTimer.isActive ? c.accent : c.dim,
                ),
                const SizedBox(width: 8),
                Text(
                  'Sleep Timer',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const Spacer(),
                if (sleepTimer.isActive)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.accentDim,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.accentLine),
                    ),
                    child: Text(
                      sleepTimer.formattedRemaining,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  )
                else
                  Text(
                    'Off',
                    style: TextStyle(fontSize: 12, color: c.dim),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _SheetOptionChip(
                  label: 'Off',
                  selected: !sleepTimer.isActive,
                  onTap: () {
                    AppHaptics.selection();
                    ctrl.cancelSleepTimer();
                  },
                ),
                for (final dur in SleepTimer.presets)
                  _SheetOptionChip(
                    label: '${dur.inMinutes} min',
                    selected:
                        sleepTimer.isTimed && sleepTimer.totalDuration == dur,
                    onTap: () {
                      AppHaptics.selection();
                      ctrl.setSleepTimer(dur);
                    },
                  ),
                _SheetOptionChip(
                  label: 'End of track',
                  selected: sleepTimer.endOfTrack,
                  onTap: () {
                    AppHaptics.selection();
                    ctrl.setSleepEndOfTrack();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetOptionChip extends StatelessWidget {
  const _SheetOptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Opacity(
      opacity: enabled ? 1.0 : 0.45,
      child: Material(
        color: selected ? c.accentDim : c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          side: BorderSide(color: selected ? c.accent : c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? c.accent : c.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
