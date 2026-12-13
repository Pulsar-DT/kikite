import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' hide RepeatMode;

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/audio/queue_engine.dart';
import '../../core/lyrics/lyrics_engine.dart';
import '../../core/theme/ambience.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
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
  int _wideRightTab = 0; // 0 = Queue, 1 = Lyrics
  bool _showRightPanel = true;
  bool _controlsVisible = true;
  Timer? _inactivityTimer;
  final ValueNotifier<double> _dragOffsetY = ValueNotifier(0);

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

  void _onUserActivity({required bool isWide}) {
    if (!isWide) {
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
    final ambienceStyle = ref.watch(
      settingsProvider.select((s) => s.ambienceStyle),
    );
    final surface = ref.watch(playerSurfaceProvider);
    final fullscreen = surface == PlayerSurfaceMode.fullscreen;
    final track = ref.watch(playbackProvider.select((s) => s.currentTrack));
    final lastError = ref.watch(playbackProvider.select((s) => s.lastError));
    final sleepMode = ref.watch(
      playbackProvider.select((s) => s.sleepTimerMode),
    );
    final paletteAsync = ref.watch(playerAmbiencePaletteProvider);
    final palette =
        paletteAsync.asData?.value ?? AmbiencePalette(c.accent, c.elevated);
    final dynamicAccent =
        paletteAsync.asData?.value?.controlsColor(c.isLight) ?? c.accent;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= AppLayoutClass.compactMax;
    final chromeVisible = !isWide || _controlsVisible;
    final showLyricsOptions =
        (isWide && _wideRightTab == 1 && _showRightPanel) ||
        (!isWide && _compactSection == 1);

    if (track == null) {
      return const SizedBox.shrink();
    }

    return MouseRegion(
      cursor: (fullscreen && !chromeVisible)
          ? SystemMouseCursors.none
          : SystemMouseCursors.basic,
      onEnter: (_) => _onUserActivity(isWide: isWide),
      onHover: (_) => _onUserActivity(isWide: isWide),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _onUserActivity(isWide: isWide),
        child: ValueListenableBuilder<double>(
          valueListenable: _dragOffsetY,
          builder: (context, dragY, overlayChild) => Transform.translate(
            offset: Offset(0, dragY),
            child: overlayChild,
          ),
          child: Material(
            color: c.bg,
            child: AmbienceBackdrop(
              style: ambienceStyle,
              palette: palette,
              isDesktop: width > AppLayoutClass.mediumMax,
              fullBleed: true,
              child: SafeArea(
                child: Column(
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onVerticalDragUpdate: _handleVerticalDragUpdate,
                      onVerticalDragEnd: (d) =>
                          _handleVerticalDragEnd(d, isWide: isWide),
                      onVerticalDragCancel: () => _dragOffsetY.value = 0,
                      child: AnimatedOpacity(
                        opacity: chromeVisible ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 420),
                        child: IgnorePointer(
                          ignoring: !chromeVisible,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!isWide)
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
                                isWide: isWide,
                                compactSection: _compactSection,
                                showRightPanel: _showRightPanel,
                                showLyricsOptions: showLyricsOptions,
                                sleepActive: sleepMode != SleepTimerMode.off,
                                dynamicAccent: dynamicAccent,
                                onCollapse: () {
                                  if (_compactSection != null && !isWide) {
                                    setState(() => _compactSection = null);
                                    return;
                                  }
                                  ref
                                      .read(playerSurfaceProvider.notifier)
                                      .collapseToMini();
                                },
                                onToggleRightPanel: () => setState(
                                  () => _showRightPanel = !_showRightPanel,
                                ),
                                onToggleFullscreen: () => ref
                                    .read(playerSurfaceProvider.notifier)
                                    .toggleFullscreen(),
                                onOpenLyricsOptions: () =>
                                    showLyricsOptionsDialog(
                                      context,
                                      ref,
                                      trackId: track.id,
                                    ),
                                onOpenQuality: () =>
                                    showQualityPicker(context, ref),
                                onOpenSleepTimer: () =>
                                    showSleepTimerDialog(context, ref),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (lastError != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.spaceLg,
                          vertical: 4,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: c.err.withValues(alpha: 0.16),
                            borderRadius:
                                BorderRadius.circular(AppTokens.radiusMd),
                            border: Border.all(
                              color: c.err.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.circleAlert,
                                size: 16,
                                color: c.err,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  lastError,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: c.text),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: () => ref
                                    .read(playbackControllerProvider)
                                    .dismissError(),
                                icon: Icon(
                                  LucideIcons.x,
                                  size: 15,
                                  color: c.dim,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Expanded(
                      child: isWide
                          ? _WideSplitBody(
                              track: track,
                              fullscreen: fullscreen,
                              showRightPanel: _showRightPanel,
                              controlsVisible: chromeVisible,
                              rightTab: _wideRightTab,
                              dynamicAccent: dynamicAccent,
                              onSelectTab: (tab) =>
                                  setState(() => _wideRightTab = tab),
                            )
                          : AnimatedSwitcher(
                              duration: const Duration(milliseconds: 280),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, anim) => SlideTransition(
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
                                0 => RepaintBoundary(
                                  key: const ValueKey('compact-queue'),
                                  child: QueuePanel(
                                    onClose: () =>
                                        setState(() => _compactSection = null),
                                  ),
                                ),
                                1 => const RepaintBoundary(
                                  key: ValueKey('compact-lyrics'),
                                  child: LyricsView(),
                                ),
                                _ => GestureDetector(
                                  key: const ValueKey('compact-cover'),
                                  behavior: HitTestBehavior.translucent,
                                  onVerticalDragUpdate: _handleVerticalDragUpdate,
                                  onVerticalDragEnd: (d) =>
                                      _handleVerticalDragEnd(d, isWide: false),
                                  onVerticalDragCancel: () =>
                                      _dragOffsetY.value = 0,
                                  child: _CompactCoverBody(
                                    track: track,
                                    dynamicAccent: dynamicAccent,
                                    onOpenQueue: () =>
                                        setState(() => _compactSection = 0),
                                    onOpenLyrics: () =>
                                        setState(() => _compactSection = 1),
                                  ),
                                ),
                              },
                            ),
                    ),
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

class _PlayerHeader extends ConsumerWidget {
  const _PlayerHeader({
    required this.track,
    required this.fullscreen,
    required this.isWide,
    required this.compactSection,
    required this.showRightPanel,
    required this.showLyricsOptions,
    required this.sleepActive,
    required this.dynamicAccent,
    required this.onCollapse,
    required this.onToggleRightPanel,
    required this.onToggleFullscreen,
    required this.onOpenLyricsOptions,
    required this.onOpenQuality,
    required this.onOpenSleepTimer,
  });

  final Track track;
  final bool fullscreen;
  final bool isWide;
  final int? compactSection;
  final bool showRightPanel;
  final bool showLyricsOptions;
  final bool sleepActive;
  final Color dynamicAccent;
  final VoidCallback onCollapse;
  final VoidCallback onToggleRightPanel;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onOpenLyricsOptions;
  final VoidCallback onOpenQuality;
  final VoidCallback onOpenSleepTimer;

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
    final castState = ref.watch(castProvider);

    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceMd),
        child: showTrackBanner
            ? Row(
                children: [
                  IconButton(
                    tooltip: 'Back to player',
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
                      onPressed: onOpenLyricsOptions,
                      icon: Icon(
                        LucideIcons.clock,
                        size: 18,
                        color: offsetActive
                            ? dynamicAccent
                            : c.text.withValues(alpha: 0.8),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Streaming quality',
                    visualDensity: VisualDensity.compact,
                    onPressed: onOpenQuality,
                    icon: Icon(
                      LucideIcons.slidersHorizontal,
                      size: 18,
                      color: c.text.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              )
            : Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: 'Collapse player (Esc)',
                      onPressed: onCollapse,
                      icon: Icon(
                        LucideIcons.chevronDown,
                        size: 22,
                        color: c.text,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: castState.isConnected
                            ? () => showCastSheet(context, ref)
                            : null,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          child: Text(
                            castState.isConnected &&
                                    castState.connectedDevice != null
                                ? 'CASTING · ${castState.connectedDevice!.name.toUpperCase()}'
                                : 'NOW PLAYING',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.4,
                              color: castState.isConnected
                                  ? dynamicAccent
                                  : c.text.withValues(alpha: 0.78),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showLyricsOptions)
                          IconButton(
                            tooltip: 'Lyrics timing & options',
                            onPressed: onOpenLyricsOptions,
                            icon: Icon(
                              LucideIcons.clock,
                              size: 18,
                              color: offsetActive
                                  ? dynamicAccent
                                  : c.text.withValues(alpha: 0.8),
                            ),
                          ),
                        IconButton(
                          tooltip: 'Sleep timer',
                          onPressed: onOpenSleepTimer,
                          icon: Icon(
                            LucideIcons.timer,
                            size: 18,
                            color: sleepActive
                                ? dynamicAccent
                                : c.text.withValues(alpha: 0.8),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Streaming quality',
                          onPressed: onOpenQuality,
                          icon: Icon(
                            LucideIcons.slidersHorizontal,
                            size: 18,
                            color: c.text.withValues(alpha: 0.8),
                          ),
                        ),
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
                ],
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
    required this.onSelectTab,
  });

  final Track track;
  final bool fullscreen;
  final bool showRightPanel;
  final bool controlsVisible;
  final int rightTab;
  final Color dynamicAccent;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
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
        AppTokens.spaceXl,
      ),
      child: LayoutBuilder(
        builder: (context, outerBox) {
          final baseLeftWidth = (outerBox.maxWidth * (fullscreen ? 0.34 : 0.36))
              .clamp(300.0, 560.0);
          final gap = fullscreen ? 40.0 : 28.0;
          final targetPanelWidth = math.max(
            320.0,
            outerBox.maxWidth - baseLeftWidth - gap,
          );
              final rightPanelChild = Container(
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
                          child: ColoredBox(
                            color: c.bg.withValues(alpha: 0.74),
                          ),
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
                                              itemBuilder: (_, item) => CoverArtView(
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
                      end: effectiveShowRightPanel ? 1.0 : 0.0,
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

class _CompactCoverBody extends ConsumerWidget {
  const _CompactCoverBody({
    required this.track,
    required this.dynamicAccent,
    required this.onOpenQueue,
    required this.onOpenLyrics,
  });

  final Track track;
  final Color dynamicAccent;
  final VoidCallback onOpenQueue;
  final VoidCallback onOpenLyrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final queueCount = ref.watch(
      playbackProvider.select((s) => s.queue.items.length),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final rawCover = math.min(box.maxWidth - 44, box.maxHeight - 296);
        final coverDim = rawCover.clamp(210.0, 420.0);
        Widget buildFramedCover(Track t) => Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 32),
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

        return Column(
          children: [
            const Spacer(),
            RepaintBoundary(
              child: SizedBox(
                height: coverDim + 48,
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
              ),
            ),
            const Spacer(),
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
  });

  final Track track;
  final bool showVolume;
  final bool isWide;
  final bool controlsVisible;
  final Color? dynamicAccent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final activeSrv = ref.watch(activeServerProvider);
    final publicShare = ref.watch(publicShareSessionProvider);
    final hasAccount =
        activeSrv != null && !usesPublicShareFor(activeSrv, publicShare, track.id);
    final dynAccent = dynamicAccent ?? c.accent;
    final onDynAccent =
        ThemeData.estimateBrightnessForColor(dynAccent) == Brightness.dark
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
        const SizedBox(height: AppTokens.spaceMd),
        _ExpandedSeekSection(track: track, dynamicAccent: dynAccent),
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
                            ? dynAccent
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
                        backgroundColor: dynAccent,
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
                            ? dynAccent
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
                            activeTrackColor: dynAccent,
                            inactiveTrackColor:
                                dynAccent.withValues(alpha: 0.24),
                            thumbColor: dynAccent,
                          ),
                          child: Slider(
                            value: volume,
                            onChanged: ctrl.setVolume,
                            onChangeEnd: (v) =>
                                ref.read(settingsProvider.notifier).setVolume(v),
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

class _TrackArtistAlbumLine extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final c = context.colors;
    final sepStyle = TextStyle(
      color: c.text.withValues(alpha: 0.52),
      fontSize: 14.5,
      fontWeight: FontWeight.w500,
    );
    final segments = <MarqueeSegment>[];
    final artists = track.navigableArtists;
    if (artists.isNotEmpty) {
      for (var i = 0; i < artists.length; i++) {
        final a = artists[i];
        final canTap = linksEnabled && a.id.isNotEmpty;
        segments.add(
          MarqueeSegment(
            text: a.name.isNotEmpty ? a.name : track.formattedArtist,
            style: TextStyle(
              color: canTap ? accentColor : c.text.withValues(alpha: 0.80),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            onTap: canTap
                ? () {
                    onNavigateAway();
                    unawaited(context.push('/artist/${a.id}'));
                  }
                : null,
          ),
        );
        if (i < artists.length - 1) {
          final isSecondToLast = i == artists.length - 2;
          segments.add(
            MarqueeSegment(
              text: isSecondToLast ? ' & ' : ', ',
              style: sepStyle,
            ),
          );
        }
      }
    } else if (track.formattedArtist.isNotEmpty) {
      segments.add(
        MarqueeSegment(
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
      if (segments.isNotEmpty) {
        segments.add(MarqueeSegment(text: ' · ', style: sepStyle));
      }
      final canTapAlbum = linksEnabled && track.albumId.isNotEmpty;
      segments.add(
        MarqueeSegment(
          text: track.album,
          style: TextStyle(
            color: c.text.withValues(alpha: 0.78),
            fontSize: 14.5,
          ),
          onTap: canTapAlbum
              ? () {
                  onNavigateAway();
                  unawaited(context.push('/album/${track.albumId}'));
                }
              : null,
        ),
      );
    }

    if (segments.isEmpty) return const SizedBox.shrink();
    return InteractiveMarquee(segments: segments);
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
    AppHaptics.medium();
    final current = _starredOverride ?? widget.track.starred.isNotEmpty;
    final next = !current;
    setState(() {
      _starredOverride = next;
      _pending = true;
    });
    final client = ref.read(subsonicClientProvider);
    if (client == null) {
      setState(() => _pending = false);
      return;
    }
    try {
      if (next) {
        await client.star(id: widget.track.id);
      } else {
        await client.unstar(id: widget.track.id);
      }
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
          child: Slider(
            padding: EdgeInsets.zero,
            value: durSecs > 0 ? posSecs : 0,
            secondaryTrackValue:
                durSecs > 0 && bufSecs > posSecs ? bufSecs : null,
            max: maxSecs,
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
            else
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

class QueuePanel extends ConsumerWidget {
  const QueuePanel({super.key, this.onClose});

  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final pb = ref.watch(
      playbackProvider.select(
        (s) => (
          queue: s.queue,
          buildingMix: s.buildingMix,
          autoExtendAdded: s.autoExtendAdded,
          sleepMode: s.sleepTimerMode,
          sleepRemaining: s.sleepRemaining,
        ),
      ),
    );
    final queue = pb.queue;
    final ctrl = ref.read(playbackControllerProvider);
    final items = queue.items;
    final hasUpNext = queue.upNext.isNotEmpty;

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
                    if (pb.sleepMode != SleepTimerMode.off)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: ActionChip(
                          avatar: Icon(
                            LucideIcons.timer,
                            size: 13,
                            color: c.accent,
                          ),
                          label: Text(
                            pb.sleepMode == SleepTimerMode.endOfTrack
                                ? 'End track'
                                : '${(pb.sleepRemaining?.inMinutes ?? 0) + 1}m',
                            style: TextStyle(fontSize: 11, color: c.accent),
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => showSleepTimerDialog(context, ref),
                        ),
                      ),
                    const _AutoExtendToggleButton(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Save queue as playlist',
                      onPressed: items.isEmpty
                          ? null
                          : () => showSaveAsPlaylistDialog(
                                context,
                                ref,
                                defaultName:
                                    'Queue · ${DateTime.now().toIso8601String().substring(0, 10)}',
                                tracks: [for (final item in items) item.track],
                              ),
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
                        onPressed: ctrl.clearUpNext,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('Clear up next'),
                      ),
                    if (onClose != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: onClose,
                        icon: const Icon(LucideIcons.x, size: 17),
                      ),
                  ],
                ),
              ],
            ),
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
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
            itemCount: items.length,
            onReorderStart: (_) => AppHaptics.medium(),
            onReorderEnd: (_) => AppHaptics.light(),
            onReorderItem: ctrl.reorderQueue,
            itemBuilder: (context, idx) {
              final item = items[idx];
              final isCurrent = idx == queue.currentIndex;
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
                      idx,
                      queue.currentIndex,
                      d.globalPosition,
                    ),
                  ),
                  onLongPressStart: (d) => unawaited(
                    showQueueItemContextMenu(
                      context,
                      ref,
                      item.track,
                      idx,
                      queue.currentIndex,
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
                    title: Text(
                      item.track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            isCurrent ? FontWeight.w700 : FontWeight.w500,
                        color: isCurrent ? c.accent : c.text,
                      ),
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
                        Text(
                          item.track.formattedDuration,
                          style: TextStyle(
                            fontSize: 12,
                            color: c.text.withValues(alpha: 0.65),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Builder(
                          builder: (btnCtx) => IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Queue actions',
                            onPressed: () {
                              final box =
                                  btnCtx.findRenderObject() as RenderBox?;
                              if (box == null) return;
                              final pos = box.localToGlobal(
                                box.size.center(Offset.zero),
                              );
                              unawaited(
                                showQueueItemContextMenu(
                                  context,
                                  ref,
                                  item.track,
                                  idx,
                                  queue.currentIndex,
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
                        ReorderableDragStartListener(
                          index: idx,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              LucideIcons.gripVertical,
                              size: 16,
                              color: c.text.withValues(alpha: 0.68),
                            ),
                          ),
                        ),
                      ],
                    ),
                    onTap: () => ctrl.jumpToQueueIndex(idx),
                  ),
                ),
              );
            },
          ),
        ),
      ],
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
