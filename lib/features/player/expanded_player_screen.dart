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
import '../../core/desktop/window_controls.dart';
import '../../core/downloads/download_manager.dart';
import '../../core/lyrics/lyrics_engine.dart';
import '../../core/mobile/android_output_switcher.dart';
import '../../core/theme/ambience.dart';
import '../../core/theme/display_topology.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/widgets.dart';
import '../../l10n/l10n.dart';
import '../../shared/desktop_window_chrome.dart';
import '../../shared/widgets/star_rating.dart';
import '../media/bookmarks_screen.dart';
import '../sessions/sessions_sheet.dart';
import '../shares/shares_sheet.dart';
import '../workspace/modular_workspace_screen.dart';
import '../workspace/workspace_layout.dart';
import 'ambient_visualizer.dart';
import 'cast_sheet.dart';
import 'equalizer_sheet.dart';
import 'lyrics_view.dart';
import 'player_widgets.dart';
import 'shared_queue_list.dart';
import 'track_info_sheet.dart';

class ExpandedPlayerOverlay extends ConsumerStatefulWidget {
  const ExpandedPlayerOverlay({super.key});

  @override
  ConsumerState<ExpandedPlayerOverlay> createState() =>
      _ExpandedPlayerOverlayState();
}

class _ExpandedPlayerOverlayState extends ConsumerState<ExpandedPlayerOverlay> {
  static const _inactivityTimeout = Duration(seconds: 3);
  static const _maxLayoutSwapDepth = 5;

  int? _compactSection; // null = cover, 0 = Queue, 1 = Lyrics
  late int _wideRightTab; // 0 = Queue, 1 = Lyrics
  final List<String> _swappedLayoutStack = <String>[];
  bool _usesCompactSections = false;
  bool _controlsVisible = true;
  Timer? _inactivityTimer;
  final ValueNotifier<double> _dragOffsetY = ValueNotifier(0);

  bool get _hasInternalBackState =>
      _swappedLayoutStack.isNotEmpty ||
      (_usesCompactSections && _compactSection != null);

  bool _popInternalBackState({bool withHaptics = true}) {
    if (_swappedLayoutStack.isNotEmpty) {
      if (withHaptics) AppHaptics.selection();
      setState(() {
        _swappedLayoutStack.removeLast();
        _compactSection = null;
      });
      return true;
    }
    if (_usesCompactSections && _compactSection != null) {
      if (withHaptics) AppHaptics.selection();
      setState(() => _compactSection = null);
      return true;
    }
    return false;
  }

  Future<bool> _handleBackButtonPressed() async {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
      return false;
    }
    return _popInternalBackState();
  }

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
          desktopCustomTitleBar: s.effectiveDesktopCustomTitleBar,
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
    final isSwappedLayout = _swappedLayoutStack.isNotEmpty;
    final primaryLayoutId = layoutCfg.layout == 'immersive'
        ? 'saved:preset_immersive'
        : layoutCfg.layout;
    final rawEffectiveLayoutId = isSwappedLayout
        ? _swappedLayoutStack.last
        : primaryLayoutId;
    final effectiveLayoutId = rawEffectiveLayoutId == 'immersive'
        ? 'saved:preset_immersive'
        : rawEffectiveLayoutId;
    final isModularLayout = isModularPlayerLayout(effectiveLayoutId);
    final modularStyle = isModularLayout
        ? ref.watch(
            workspaceLayoutProvider.select(
              (s) => s.activeStyleFor(effectiveLayoutId),
            ),
          )
        : const WorkspaceStyleConfig();
    final modularHeaderStyle = isModularLayout
        ? modularStyle.headerStyle
        : WorkspaceHeaderStyle.standard;
    final isHiddenModularHeader =
        isModularLayout && modularHeaderStyle == WorkspaceHeaderStyle.hidden;
    final isMinimalModularHeader =
        isModularLayout && modularHeaderStyle == WorkspaceHeaderStyle.minimal;
    final isDockedSpecs = effectiveLayoutId == 'docked_specs';
    final showRightPanel = !isModularLayout && layoutCfg.showSidePanel;
    final showBottomBar = !isModularLayout && layoutCfg.showBottomBar;
    final surface = ref.watch(playerSurfaceProvider);
    final fullscreen = surface == PlayerSurfaceMode.fullscreen;
    final customTitleBar =
        layoutCfg.desktopCustomTitleBar &&
        DesktopWindow.isSupported &&
        !fullscreen;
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
    final coverImageAsync = ref.watch(playerCoverImageProvider);
    final coverImageProvider =
        coverImageAsync.asData?.value ??
        paletteAsync.asData?.value?.coverImageProvider;
    final palette =
        paletteAsync.asData?.value ?? AmbiencePalette(c.accent, c.elevated);
    final resolvedHeaderTheme = isModularLayout
        ? resolveWorkspaceTheme(
            base: c,
            style: modularStyle,
            palette: paletteAsync.asData?.value,
          )
        : null;
    final resolvedDrawerTheme = isModularLayout
        ? resolveWorkspaceDrawerTheme(
            base: c,
            style: modularStyle,
            palette: paletteAsync.asData?.value,
          )
        : null;
    final headerColors = resolvedHeaderTheme?.colors ?? c;
    final dynamicAccent =
        resolvedHeaderTheme?.colors.accent ??
        paletteAsync.asData?.value?.controlsColor(c.isLight) ??
        c.accent;
    final topology = DisplayTopology.of(context);
    final activeModularHasQueueAccess =
        isModularLayout &&
        ref.watch(
          workspaceLayoutProvider.select((s) {
            final bucket = WorkspaceAspectBucket.fromSize(
              topology.screenSize.width,
              topology.screenSize.height,
            );
            return s
                .activeBucketLayoutFor(effectiveLayoutId, bucket)
                .hasQueueAccess;
          }),
        );
    final showModularBottomDrawer =
        isModularLayout &&
        switch (modularStyle.bottomDrawerMode) {
          WorkspaceBottomDrawerMode.never => false,
          WorkspaceBottomDrawerMode.always => true,
          WorkspaceBottomDrawerMode.auto => !activeModularHasQueueAccess,
        };
    final width = topology.screenSize.width;
    final isWide = width >= 720;
    final usesCompactSections =
        !isModularLayout &&
        !isDockedSpecs &&
        !topology.isBookMode &&
        (!isWide || topology.isTabletopMode);
    _usesCompactSections = usesCompactSections;
    final chromeVisible = !fullscreen || _controlsVisible;
    final activeModularHasLyrics =
        isModularLayout &&
        ref.watch(
          workspaceLayoutProvider.select((s) {
            final bucket = WorkspaceAspectBucket.fromSize(
              topology.screenSize.width,
              topology.screenSize.height,
            );
            return s
                .activeBucketLayoutFor(effectiveLayoutId, bucket)
                .tiles
                .any((t) => t.type == WorkspaceModuleType.lyrics);
          }),
        );
    final hasCollapsiblePanel =
        isModularLayout &&
        ref.watch(
          workspaceLayoutProvider.select((s) {
            final bucket = WorkspaceAspectBucket.fromSize(
              topology.screenSize.width,
              topology.screenSize.height,
            );
            return s
                .activeBucketLayoutFor(effectiveLayoutId, bucket)
                .tiles
                .any((t) => t.collapsiblePanel);
          }),
        );
    final showLyricsOptions =
        (topology.isBookMode && _wideRightTab == 1) ||
        (topology.isTabletopMode && _compactSection == 1) ||
        activeModularHasLyrics ||
        (!isModularLayout &&
            !topology.isBookMode &&
            !topology.isTabletopMode &&
            ((isWide && _wideRightTab == 1 && showRightPanel) ||
                (!isWide &&
                    isDockedSpecs &&
                    _wideRightTab == 1 &&
                    showRightPanel) ||
                (!isWide && !isDockedSpecs && _compactSection == 1)));

    if (track == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            !ref.read(playbackProvider).hasTrack &&
            ref.read(playerSurfaceProvider) != PlayerSurfaceMode.mini) {
          ref.read(playerSurfaceProvider.notifier).collapseToMini();
        }
      });
      return const SizedBox.shrink();
    }

    Widget buildHeader({required bool compactDragTarget}) {
      Widget headerContent = AnimatedOpacity(
        opacity: chromeVisible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 420),
        child: IgnorePointer(
          ignoring: !chromeVisible,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (compactDragTarget &&
                  !customTitleBar &&
                  !isMinimalModularHeader)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: headerColors.text.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              if (isMinimalModularHeader)
                _MinimalModularHeader(
                  customTitleBar: customTitleBar,
                  isWide: isWide && !topology.isTabletopMode,
                  fullscreen: fullscreen,
                  sleepTimerActive: sleepTimerActive,
                  playbackSpeed: playbackSpeed,
                  dynamicAccent: dynamicAccent,
                  isSwappedLayout: isSwappedLayout,
                  primaryLayoutLabel: isSwappedLayout
                      ? playerLayoutLabel(
                          layoutCfg.layout,
                          savedPresets: ref.watch(
                            workspaceLayoutProvider.select(
                              (s) => s.savedPresets,
                            ),
                          ),
                        )
                      : '',
                  onCollapse: () {
                    if (_popInternalBackState(withHaptics: false)) {
                      return;
                    }
                    ref.read(playerSurfaceProvider.notifier).collapseToMini();
                  },
                  onReturnToPrimaryLayout: () {
                    AppHaptics.selection();
                    setState(() {
                      _swappedLayoutStack.clear();
                      _compactSection = null;
                    });
                  },
                  onToggleFullscreen: () => ref
                      .read(playerSurfaceProvider.notifier)
                      .toggleFullscreen(),
                  onOpenQuality: () => showQualityPicker(context, ref),
                  onOpenSleepTimer: () => showSleepAndSpeedSheet(context, ref),
                )
              else
                _PlayerHeader(
                track: track,
                fullscreen: fullscreen,
                customTitleBar: customTitleBar,
                isWide: isWide && !topology.isTabletopMode,
                showRightPanelToggle:
                    isWide &&
                    !topology.isTabletopMode &&
                    (!isModularLayout || hasCollapsiblePanel),
                compactSection:
                    (isModularLayout || isDockedSpecs || topology.isBookMode)
                    ? null
                    : _compactSection,
                showRightPanel: layoutCfg.showSidePanel,
                showLyricsOptions: showLyricsOptions,
                sleepTimerActive: sleepTimerActive,
                playbackSpeed: playbackSpeed,
                isSpeedLockedBySession: isSpeedLocked,
                dynamicAccent: dynamicAccent,
                onCollapse: () {
                  if (_popInternalBackState(withHaptics: false)) {
                    return;
                  }
                  ref.read(playerSurfaceProvider.notifier).collapseToMini();
                },
                isSwappedLayout: isSwappedLayout,
                primaryLayoutLabel: isSwappedLayout
                    ? playerLayoutLabel(
                        layoutCfg.layout,
                        savedPresets: ref.watch(
                          workspaceLayoutProvider.select((s) => s.savedPresets),
                        ),
                      )
                    : '',
                onReturnToPrimaryLayout: () {
                  AppHaptics.selection();
                  setState(() {
                    _swappedLayoutStack.clear();
                    _compactSection = null;
                  });
                },
                onToggleRightPanel: () => unawaited(
                  ref
                      .read(settingsProvider.notifier)
                      .setExpandedShowSidePanel(!layoutCfg.showSidePanel),
                ),
                onToggleFullscreen: () => ref
                    .read(playerSurfaceProvider.notifier)
                    .toggleFullscreen(),
                onOpenLyricsOptions: () =>
                    showLyricsOptionsDialog(context, ref, trackId: track.id),
                onOpenQuality: () => showQualityPicker(context, ref),
                onOpenSleepTimer: () => showSleepAndSpeedSheet(context, ref),
              ),
            ],
          ),
        ),
      );
      if (resolvedHeaderTheme != null) {
        headerContent = Theme(
          data: Theme.of(context).copyWith(extensions: [headerColors]),
          child: headerContent,
        );
      }
      if (customTitleBar) {
        return headerContent;
      }
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragUpdate: _handleVerticalDragUpdate,
        onVerticalDragEnd: (d) =>
            _handleVerticalDragEnd(d, isWide: !compactDragTarget),
        onVerticalDragCancel: () => _dragOffsetY.value = 0,
        child: headerContent,
      );
    }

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
              tooltip: context.l10n.plrDismissError,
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
            top: !isHiddenModularHeader,
            child: Column(
              children: [
                if (!isHiddenModularHeader)
                  buildHeader(
                    compactDragTarget: !isWide && !topology.isBookMode,
                  ),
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
                      : isModularLayout
                      ? GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onVerticalDragUpdate: isHiddenModularHeader
                              ? _handleVerticalDragUpdate
                              : null,
                          onVerticalDragEnd: isHiddenModularHeader
                              ? (d) =>
                                    _handleVerticalDragEnd(d, isWide: isWide)
                              : null,
                          onVerticalDragCancel: isHiddenModularHeader
                              ? () => _dragOffsetY.value = 0
                              : null,
                          child: ModularWorkspaceScreen(
                            key: ValueKey('modular-$effectiveLayoutId'),
                            embeddedInPlayer: true,
                            hasExternalTitleBar: !isHiddenModularHeader,
                            paintOwnBackdrop: false,
                            fullscreen: fullscreen,
                            controlsVisible: !fullscreen || chromeVisible,
                            showSidePanel: layoutCfg.showSidePanel,
                            layoutIdOverride: effectiveLayoutId,
                          onSwitchLayout: (targetId, {int backSteps = 1}) {
                            setState(() {
                              if (targetId == kLayoutSwitchBackTarget) {
                                if (backSteps <= 0 ||
                                    backSteps >= _swappedLayoutStack.length) {
                                  _swappedLayoutStack.clear();
                                } else {
                                  _swappedLayoutStack.removeRange(
                                    _swappedLayoutStack.length - backSteps,
                                    _swappedLayoutStack.length,
                                  );
                                }
                                return;
                              }
                              final normalizedTarget = targetId == 'immersive'
                                  ? 'saved:preset_immersive'
                                  : targetId;
                              if (normalizedTarget == primaryLayoutId) {
                                _swappedLayoutStack.clear();
                                return;
                              }
                              if (_swappedLayoutStack.isNotEmpty &&
                                  _swappedLayoutStack.last ==
                                      normalizedTarget) {
                                _swappedLayoutStack.removeLast();
                                return;
                              }
                              _swappedLayoutStack.add(normalizedTarget);
                              while (_swappedLayoutStack.length >
                                    _maxLayoutSwapDepth) {
                                  _swappedLayoutStack.removeAt(0);
                                }
                              });
                            },
                          ),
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
                if (showModularBottomDrawer)
                  _ModularBottomDrawerBar(
                    drawerTheme: resolvedDrawerTheme,
                    onOpenQueueDrawer: () => unawaited(
                      _showPulloutQueueDrawer(
                        context,
                        drawerTheme: resolvedDrawerTheme,
                      ),
                    ),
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

    final usesModularBackdrop = isModularLayout && resolvedHeaderTheme != null;
    final hasActiveFullBleedAmbience = usesModularBackdrop
        ? (resolvedHeaderTheme.ambienceStyle != null ||
              (modularStyle.bgMode == WorkspaceBgMode.theme &&
                  layoutCfg.ambienceStyle != AmbienceStyle.none))
        : layoutCfg.ambienceStyle != AmbienceStyle.none;
    // Only skip the outer Material fill when WorkspaceStyleBackdrop itself
    // paints a solid background (i.e. not delegating to semi-transparent
    // AmbienceBackdrop), or when the desktop window is translucent so full-
    // bleed ambience blends straight over the desktop without double-stacking.
    final workspacePaintsSolidBg =
        usesModularBackdrop &&
        resolvedHeaderTheme.ambienceStyle == null &&
        !(modularStyle.bgMode == WorkspaceBgMode.theme &&
            layoutCfg.ambienceStyle != AmbienceStyle.none) &&
        resolvedHeaderTheme.solidBackgroundColor != null;
    final skipOuterSolidFill =
        workspacePaintsSolidBg ||
        (c.bg.a < 0.999 && hasActiveFullBleedAmbience);

    final hasInternalBackState = _hasInternalBackState;
    final Widget popHandledBody = PopScope(
      canPop: !hasInternalBackState,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _popInternalBackState();
        }
      },
      child: MouseRegion(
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
                color: skipOuterSolidFill
                    ? Colors.transparent
                    : (resolvedHeaderTheme?.solidBackgroundColor ?? c.bg),
                child: usesModularBackdrop
                    ? WorkspaceStyleBackdrop(
                        baseColors: c,
                        style: modularStyle,
                        resolvedTheme: resolvedHeaderTheme,
                        palette: paletteAsync.asData?.value,
                        coverImageProvider: coverImageProvider,
                        isDesktopLayout: width > AppLayoutClass.mediumMax,
                        fallbackAmbienceStyle: layoutCfg.ambienceStyle,
                        child: overlayBody,
                      )
                    : AmbienceBackdrop(
                        style: layoutCfg.ambienceStyle,
                        palette: palette,
                        coverImageProvider: coverImageProvider,
                        isDesktop: width > AppLayoutClass.mediumMax,
                        fullBleed: true,
                        child: overlayBody,
                      ),
              ),
            ),
          ),
        ),
      ),
    );

    if (Router.maybeOf(context)?.backButtonDispatcher != null) {
      return BackButtonListener(
        onBackButtonPressed: _handleBackButtonPressed,
        child: popHandledBody,
      );
    }
    return popHandledBody;
  }
}

/// Clean transparent minimal header used when a modular layout configures
/// [WorkspaceHeaderStyle.minimal].
class _MinimalModularHeader extends ConsumerWidget {
  const _MinimalModularHeader({
    required this.customTitleBar,
    required this.isWide,
    required this.fullscreen,
    required this.sleepTimerActive,
    required this.playbackSpeed,
    required this.dynamicAccent,
    required this.onCollapse,
    required this.onToggleFullscreen,
    required this.onOpenQuality,
    required this.onOpenSleepTimer,
    this.isSwappedLayout = false,
    this.primaryLayoutLabel = '',
    this.onReturnToPrimaryLayout,
  });

  final bool customTitleBar;
  final bool isWide;
  final bool fullscreen;
  final bool sleepTimerActive;
  final double playbackSpeed;
  final Color dynamicAccent;
  final VoidCallback onCollapse;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onOpenQuality;
  final VoidCallback onOpenSleepTimer;
  final bool isSwappedLayout;
  final String primaryLayoutLabel;
  final VoidCallback? onReturnToPrimaryLayout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = AppScale.of(context);
    final sessionsSupported = ref.watch(
      sharedSessionProvider.select((st) => st.supported),
    );
    final (isCastConnected, castDeviceName) = ref.watch(
      castProvider.select(
        (st) => (st.isConnected, st.connectedDevice?.name),
      ),
    );

    return DesktopWindowDragArea(
      enabled: customTitleBar,
      child: SizedBox(
        height: (52 * s).roundToDouble(),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            0,
            customTitleBar ? 0 : AppTokens.spaceMd,
            0,
          ),
          child: NavigationToolbar(
            centerMiddle: true,
            middleSpacing: 8,
            leading: IconButton(
              tooltip: '${context.l10n.playerCollapse} (Esc)',
              onPressed: onCollapse,
              icon: Icon(
                LucideIcons.chevronDown,
                size: 22 * s,
                color: c.text.withValues(alpha: 0.9),
              ),
            ),
            middle: InkWell(
              onTap: isCastConnected ? () => showCastSheet(context, ref) : null,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Text(
                  isCastConnected && castDeviceName != null
                      ? context.l10n.plrCastingToDevice(
                          castDeviceName.toUpperCase(),
                        )
                      : context.l10n.navNowPlaying.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5 * s,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: isCastConnected
                        ? dynamicAccent
                        : c.text.withValues(alpha: 0.72),
                  ),
                ),
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSwappedLayout && onReturnToPrimaryLayout != null)
                  Tooltip(
                    message: context.l10n.plrBackToLayout(primaryLayoutLabel),
                    child: IconButton(
                      onPressed: onReturnToPrimaryLayout,
                      icon: Icon(
                        LucideIcons.undo2,
                        size: 18 * s,
                        color: dynamicAccent,
                      ),
                    ),
                  ),
                Builder(
                  builder: (context) {
                    final abStart = ref.watch(
                      playbackProvider.select((s) => s.abLoopStart),
                    );
                    final abEnd = ref.watch(
                      playbackProvider.select((s) => s.abLoopEnd),
                    );
                    if (abStart == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: _AbLoopPillButton(
                        start: abStart,
                        end: abEnd,
                        accentColor: dynamicAccent,
                        compact: !isWide,
                        onTap: () => ref
                            .read(playbackControllerProvider)
                            .toggleAbLoopPoint(),
                        onLongPress: () => ref
                            .read(playbackControllerProvider)
                            .clearAbLoop(),
                      ),
                    );
                  },
                ),
                PopupMenuButton<String>(
                  tooltip: context.l10n.detailMoreOptions,
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    LucideIcons.ellipsisVertical,
                    size: 19 * s,
                    color: c.text.withValues(alpha: 0.85),
                  ),
                  onSelected: (value) {
                    switch (value) {
                      case 'equalizer_dsp':
                        unawaited(showEqualizerSheet(context, ref));
                      case 'ab_loop':
                        ref
                            .read(playbackControllerProvider)
                            .toggleAbLoopPoint();
                      case 'save_bookmark':
                        final pb = ref.read(playbackProvider);
                        final activeTrack = pb.currentTrack;
                        if (activeTrack != null) {
                          unawaited(
                            showSaveBookmarkDialog(
                              context,
                              ref,
                              track: activeTrack,
                              position: pb.position,
                            ),
                          );
                        }
                      case 'sleep_speed':
                        onOpenSleepTimer();
                      case 'sessions':
                        unawaited(showSessionsSheet(context, ref));
                      case 'quality':
                        onOpenQuality();
                      case 'fullscreen':
                        onToggleFullscreen();
                    }
                  },
                  itemBuilder: (context) {
                    final activeSrv = ref.read(activeServerProvider);
                    final pb = ref.read(playbackProvider);
                    final activeTrack = pb.currentTrack;
                    final settings = ref.read(settingsProvider);
                    final eqOrDspActive =
                        settings.equalizerConfig.enabled ||
                        settings.audioDspConfig.hasActiveFilters ||
                        settings.audioExclusiveMode;
                    final abLabel = pb.isAbLoopActive
                        ? context.l10n.plrClearAbLoop(
                            _formatAbTimestamp(pb.abLoopStart!),
                            _formatAbTimestamp(pb.abLoopEnd!),
                          )
                        : pb.hasAbLoopStart
                        ? context.l10n.plrSetLoopPointB(
                            _formatAbTimestamp(pb.abLoopStart!),
                          )
                        : context.l10n.plrSetLoopPointA;
                    final canBookmark =
                        activeSrv != null &&
                        activeTrack != null &&
                        !activeTrack.id.startsWith('radio:');
                    return [
                      PopupMenuItem<String>(
                        value: 'equalizer_dsp',
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.slidersVertical,
                              size: 17,
                              color: eqOrDspActive ? dynamicAccent : null,
                            ),
                            const SizedBox(width: 10),
                            Text(context.l10n.eqTitle),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'ab_loop',
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.repeat,
                              size: 17,
                              color: pb.hasAbLoopStart ? dynamicAccent : null,
                            ),
                            const SizedBox(width: 10),
                            Text(abLabel),
                          ],
                        ),
                      ),
                      if (canBookmark)
                        PopupMenuItem<String>(
                          value: 'save_bookmark',
                          child: Row(
                            children: [
                              const Icon(LucideIcons.bookmarkPlus, size: 17),
                              const SizedBox(width: 10),
                              Text(context.l10n.plrSaveBookmarkEllipsis),
                            ],
                          ),
                        ),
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
                                  ? context.l10n.plrSpeedAndSleepTimerValue(
                                      playbackSpeed
                                          .toStringAsFixed(2)
                                          .replaceFirst(RegExp(r'\.?0+$'), ''),
                                    )
                                  : context.l10n.plrSpeedAndSleepTimer,
                            ),
                          ],
                        ),
                      ),
                      if (sessionsSupported)
                        PopupMenuItem<String>(
                          value: 'sessions',
                          child: Row(
                            children: [
                              const Icon(LucideIcons.monitorSpeaker, size: 17),
                              const SizedBox(width: 10),
                              Text(context.l10n.sessionTitle),
                            ],
                          ),
                        ),
                      PopupMenuItem<String>(
                        value: 'quality',
                        child: Row(
                          children: [
                            const Icon(LucideIcons.audioLines, size: 17),
                            const SizedBox(width: 10),
                            Text(context.l10n.plrStreamingQuality),
                          ],
                        ),
                      ),
                      if (isWide)
                        PopupMenuItem<String>(
                          value: 'fullscreen',
                          child: Row(
                            children: [
                              Icon(
                                fullscreen
                                    ? LucideIcons.minimize2
                                    : LucideIcons.maximize2,
                                size: 17,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                fullscreen
                                    ? context.l10n.plrExitFullscreen
                                    : context.l10n.plrFullscreen,
                              ),
                            ],
                          ),
                        ),
                    ];
                  },
                ),
                if (customTitleBar)
                  DesktopWindowButtons(
                    iconColor: c.text.withValues(alpha: 0.8),
                  ),
              ],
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
    this.customTitleBar = false,
    required this.isWide,
    this.showRightPanelToggle = true,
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
    this.isSwappedLayout = false,
    this.primaryLayoutLabel = '',
    this.onReturnToPrimaryLayout,
  });

  final Track track;
  final bool fullscreen;
  final bool customTitleBar;
  final bool isWide;
  final bool showRightPanelToggle;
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
  final bool isSwappedLayout;
  final String primaryLayoutLabel;
  final VoidCallback? onReturnToPrimaryLayout;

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

    final s = AppScale.of(context);
    final isNarrowHeader =
        !isWide &&
        MediaQuery.sizeOf(context).width < (customTitleBar ? 560 : 480);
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

    final canSaveBookmark =
        ref.watch(activeServerProvider) != null &&
        track.id.isNotEmpty &&
        !track.id.startsWith('radio:');
    final (abLoopStart, abLoopEnd) = ref.watch(
      playbackProvider.select((s) => (s.abLoopStart, s.abLoopEnd)),
    );
    final eqOrDspActive = ref.watch(
      settingsProvider.select(
        (st) =>
            st.equalizerConfig.enabled ||
            st.audioDspConfig.hasActiveFilters ||
            st.audioExclusiveMode,
      ),
    );

    Widget buildNarrowOverflowMenu({required bool includeSleepAndSessions}) {
      final abMenuLabel = (abLoopStart != null && abLoopEnd != null)
          ? context.l10n.plrClearAbLoop(
              _formatAbTimestamp(abLoopStart),
              _formatAbTimestamp(abLoopEnd),
            )
          : abLoopStart != null
          ? context.l10n.plrSetLoopPointB(_formatAbTimestamp(abLoopStart))
          : context.l10n.plrSetLoopPointA;
      return PopupMenuButton<String>(
        tooltip: context.l10n.plrPlayerOptions,
        padding: EdgeInsets.zero,
        icon: Icon(
          LucideIcons.ellipsisVertical,
          size: 18 * s,
          color: c.text.withValues(alpha: 0.85),
        ),
        onSelected: (value) {
          switch (value) {
            case 'equalizer_dsp':
              unawaited(showEqualizerSheet(context, ref));
            case 'ab_loop':
              ref.read(playbackControllerProvider).toggleAbLoopPoint();
            case 'save_bookmark':
              unawaited(
                showSaveBookmarkDialog(
                  context,
                  ref,
                  track: track,
                  position: ref.read(playbackProvider).position,
                ).then((saved) {
                  if (saved) ref.invalidate(playerBookmarksProvider);
                }),
              );
            case 'sleep_speed':
              onOpenSleepTimer();
            case 'sessions':
              unawaited(showSessionsSheet(context, ref));
            case 'quality':
              onOpenQuality();
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            value: 'equalizer_dsp',
            child: Row(
              children: [
                Icon(
                  LucideIcons.slidersVertical,
                  size: 17,
                  color: eqOrDspActive ? dynamicAccent : null,
                ),
                const SizedBox(width: 10),
                Text(context.l10n.eqTitle),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'ab_loop',
            child: Row(
              children: [
                Icon(
                  LucideIcons.repeat,
                  size: 17,
                  color: abLoopStart != null ? dynamicAccent : null,
                ),
                const SizedBox(width: 10),
                Text(abMenuLabel),
              ],
            ),
          ),
          if (canSaveBookmark)
            PopupMenuItem<String>(
              value: 'save_bookmark',
              child: Row(
                children: [
                  const Icon(LucideIcons.bookmarkPlus, size: 17),
                  const SizedBox(width: 10),
                  Text(context.l10n.plrSaveBookmarkEllipsis),
                ],
              ),
            ),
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
                        ? context.l10n.plrSpeedAndSleepTimerValue(
                            playbackSpeed
                                .toStringAsFixed(2)
                                .replaceFirst(RegExp(r'\.?0+$'), ''),
                          )
                        : context.l10n.plrSpeedAndSleepTimer,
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
                  Text(context.l10n.sessionTitle),
                ],
              ),
            ),
          PopupMenuItem<String>(
            value: 'quality',
            child: Row(
              children: [
                const Icon(LucideIcons.audioLines, size: 17),
                const SizedBox(width: 10),
                Text(context.l10n.plrStreamingQuality),
              ],
            ),
          ),
        ],
      );
    }

    return DesktopWindowDragArea(
      enabled: customTitleBar,
      child: SizedBox(
        height: (64 * s).roundToDouble(),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            0,
            customTitleBar ? 0 : AppTokens.spaceMd,
            0,
          ),
          child: showTrackBanner
            ? Row(
                children: [
                  IconButton(
                    tooltip: context.l10n.plrBackToPlayer,
                    constraints: compactIconConstraints,
                    padding: compactIconPadding,
                    style: compactIconStyle,
                    onPressed: onCollapse,
                    icon: Icon(
                      LucideIcons.chevronLeft,
                      size: 22 * s,
                      color: c.text,
                    ),
                  ),
                  CoverArtView(
                    coverIdOrUrl: trackCoverId(track),
                    size: (38 * s).roundToDouble(),
                    radius: 7,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5 * s,
                                  fontWeight: FontWeight.w700,
                                  color: c.text,
                                ),
                              ),
                            ),
                            if (track.isExplicit) ...[
                              const SizedBox(width: 5),
                              const ExplicitBadge(compact: true),
                            ],
                          ],
                        ),
                        if (track.formattedArtist.isNotEmpty)
                          Text(
                            track.formattedArtist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5 * s,
                              color: c.text.withValues(alpha: 0.72),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: playing
                        ? context.l10n.commonPause
                        : context.l10n.commonPlay,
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
                      size: 22 * s,
                      color: c.text,
                    ),
                  ),
                  if (showLyricsOptions)
                    IconButton(
                      tooltip: context.l10n.plrLyricsTimingAndOptions,
                      visualDensity: VisualDensity.compact,
                      constraints: compactIconConstraints,
                      padding: compactIconPadding,
                      style: compactIconStyle,
                      onPressed: onOpenLyricsOptions,
                      icon: Icon(
                        LucideIcons.clock,
                        size: 18 * s,
                        color: offsetActive
                            ? dynamicAccent
                            : c.text.withValues(alpha: 0.8),
                      ),
                    ),
                  if (isSwappedLayout && onReturnToPrimaryLayout != null)
                    Tooltip(
                      message: context.l10n.plrBackToLayout(primaryLayoutLabel),
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        constraints: compactIconConstraints,
                        padding: compactIconPadding,
                        style: compactIconStyle,
                        onPressed: onReturnToPrimaryLayout,
                        icon: Icon(
                          LucideIcons.undo2,
                          size: 18 * s,
                          color: dynamicAccent,
                        ),
                      ),
                    ),
                  if (isNarrowHeader)
                    buildNarrowOverflowMenu(includeSleepAndSessions: false)
                  else
                    IconButton(
                      tooltip: context.l10n.plrStreamingQuality,
                      visualDensity: VisualDensity.compact,
                      constraints: compactIconConstraints,
                      padding: compactIconPadding,
                      style: compactIconStyle,
                      onPressed: onOpenQuality,
                      icon: Icon(
                        LucideIcons.audioLines,
                        size: 18 * s,
                        color: c.text.withValues(alpha: 0.8),
                      ),
                    ),
                  if (customTitleBar)
                    DesktopWindowButtons(
                      iconColor: c.text.withValues(alpha: 0.8),
                    ),
                ],
              )
            : ConstrainedBox(
                constraints: BoxConstraints(minHeight: 40 * s),
                child: NavigationToolbar(
                  centerMiddle: true,
                  middleSpacing: 8,
                  leading: IconButton(
                    tooltip: '${context.l10n.playerCollapse} (Esc)',
                    constraints: compactIconConstraints,
                    padding: compactIconPadding,
                    style: compactIconStyle,
                    onPressed: onCollapse,
                    icon: Icon(
                      LucideIcons.chevronDown,
                      size: 22 * s,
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
                            ? context.l10n.plrCastingToDevice(
                                castDeviceName.toUpperCase(),
                              )
                            : context.l10n.navNowPlaying.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10.5 * s,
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
                          tooltip: context.l10n.plrLyricsTimingAndOptions,
                          constraints: compactIconConstraints,
                          padding: compactIconPadding,
                          style: compactIconStyle,
                          onPressed: onOpenLyricsOptions,
                          icon: Icon(
                            LucideIcons.clock,
                            size: 18 * s,
                            color: offsetActive
                                ? dynamicAccent
                                : c.text.withValues(alpha: 0.8),
                          ),
                        ),
                      if (isSwappedLayout && onReturnToPrimaryLayout != null)
                        Tooltip(
                          message: context.l10n.plrBackToLayout(
                            primaryLayoutLabel,
                          ),
                          child: IconButton(
                            constraints: compactIconConstraints,
                            padding: compactIconPadding,
                            style: compactIconStyle,
                            onPressed: onReturnToPrimaryLayout,
                            icon: Icon(
                              LucideIcons.undo2,
                              size: 18 * s,
                              color: dynamicAccent,
                            ),
                          ),
                        ),
                      if (isNarrowHeader) ...[
                        if (abLoopStart != null) ...[
                          _AbLoopPillButton(
                            start: abLoopStart,
                            end: abLoopEnd,
                            accentColor: dynamicAccent,
                            compact: true,
                            onTap: () => ref
                                .read(playbackControllerProvider)
                                .toggleAbLoopPoint(),
                            onLongPress: () => ref
                                .read(playbackControllerProvider)
                                .clearAbLoop(),
                          ),
                          const SizedBox(width: 4),
                        ],
                        if (playbackSpeed != 1.0 || sleepTimerActive)
                          _SpeedPillButton(
                            speed: playbackSpeed,
                            lockedBySession: isSpeedLockedBySession,
                            accentColor: dynamicAccent,
                            onTap: onOpenSleepTimer,
                          ),
                        buildNarrowOverflowMenu(includeSleepAndSessions: true),
                      ] else ...[
                        _AbLoopPillButton(
                          start: abLoopStart,
                          end: abLoopEnd,
                          accentColor: dynamicAccent,
                          compact: !isWide,
                          onTap: () => ref
                              .read(playbackControllerProvider)
                              .toggleAbLoopPoint(),
                          onLongPress: () => ref
                              .read(playbackControllerProvider)
                              .clearAbLoop(),
                        ),
                        const SizedBox(width: 4),
                        _SpeedPillButton(
                          speed: playbackSpeed,
                          lockedBySession: isSpeedLockedBySession,
                          accentColor: dynamicAccent,
                          onTap: onOpenSleepTimer,
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          key: const Key('player-equalizer-btn'),
                          tooltip: context.l10n.eqTitle,
                          constraints: compactIconConstraints,
                          padding: compactIconPadding,
                          style: compactIconStyle,
                          onPressed: () =>
                              unawaited(showEqualizerSheet(context, ref)),
                          icon: Icon(
                            LucideIcons.slidersVertical,
                            size: 18 * s,
                            color: eqOrDspActive
                                ? dynamicAccent
                                : c.text.withValues(alpha: 0.8),
                          ),
                        ),
                        _SleepTimerButton(
                          isActive: sleepTimerActive,
                          accentColor: dynamicAccent,
                          compact: !isWide,
                          onTap: onOpenSleepTimer,
                        ),
                        if (sessionsSupported)
                          IconButton(
                            tooltip: context.l10n.sessionTitle,
                            constraints: compactIconConstraints,
                            padding: compactIconPadding,
                            style: compactIconStyle,
                            onPressed: () =>
                                unawaited(showSessionsSheet(context, ref)),
                            icon: Icon(
                              isRemoteControlling
                                  ? LucideIcons.monitorSpeaker
                                  : LucideIcons.users,
                              size: 18 * s,
                              color: sessionHighlightActive
                                  ? dynamicAccent
                                  : c.text.withValues(alpha: 0.8),
                            ),
                          ),
                        if (canSaveBookmark)
                          IconButton(
                            tooltip: context.l10n.plrSaveBookmarkEllipsis,
                            constraints: compactIconConstraints,
                            padding: compactIconPadding,
                            style: compactIconStyle,
                            onPressed: () => unawaited(
                              showSaveBookmarkDialog(
                                context,
                                ref,
                                track: track,
                                position: ref.read(playbackProvider).position,
                              ).then((saved) {
                                if (saved) {
                                  ref.invalidate(playerBookmarksProvider);
                                }
                              }),
                            ),
                            icon: Icon(
                              LucideIcons.bookmarkPlus,
                              size: 18 * s,
                              color: c.text.withValues(alpha: 0.8),
                            ),
                          ),
                        IconButton(
                          tooltip: context.l10n.plrStreamingQuality,
                          constraints: compactIconConstraints,
                          padding: compactIconPadding,
                          style: compactIconStyle,
                          onPressed: onOpenQuality,
                          icon: Icon(
                            LucideIcons.audioLines,
                            size: 18 * s,
                            color: c.text.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                      if (isWide) ...[
                        if (showRightPanelToggle)
                          IconButton(
                            tooltip: showRightPanel
                                ? context.l10n.plrHideRightPanel
                                : context.l10n.plrShowRightPanel,
                            onPressed: onToggleRightPanel,
                            icon: Icon(
                              showRightPanel
                                  ? LucideIcons.panelRightClose
                                  : LucideIcons.panelRightOpen,
                              size: 18 * s,
                              color: showRightPanel
                                  ? dynamicAccent
                                  : c.text.withValues(alpha: 0.8),
                            ),
                          ),
                        IconButton(
                          tooltip: fullscreen
                              ? context.l10n.plrExitFullscreenShortcut
                              : context.l10n.plrFullscreenShortcut,
                          onPressed: onToggleFullscreen,
                          icon: Icon(
                            fullscreen
                                ? LucideIcons.minimize2
                                : LucideIcons.maximize2,
                            size: 18 * s,
                            color: fullscreen
                                ? dynamicAccent
                                : c.text.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                      if (customTitleBar)
                        DesktopWindowButtons(
                          iconColor: c.text.withValues(alpha: 0.8),
                        ),
                    ],
                  ),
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
          final s = AppScale.of(context);
          final gap = fullscreen ? 32.0 : 28.0;
          const minLeftWidth = 280.0;
          final maxPanelWidth = math.max(
            0.0,
            outerBox.maxWidth - minLeftWidth - gap,
          );
          final canShowSidePanel =
              effectiveShowRightPanel && maxPanelWidth >= 260.0;
          final baseLeftWidth = (outerBox.maxWidth * (fullscreen ? 0.34 : 0.36))
              .clamp(minLeftWidth, 560.0 * s);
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
                    final maxCover = (fullscreen ? 580.0 : 500.0) * s;
                    final controlsWidth = math.min(
                      box.maxWidth * 0.92,
                      (fullscreen ? 560.0 : 500.0) * s,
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
                                        child: ExpandedArtworkGestures(
                                          accentColor: dynamicAccent,
                                          child: QueueTrackPager(
                                            enableSwipe: false,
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
                                        label:
                                            '${context.l10n.navQueue} ($queueCount)',
                                        selected: rightTab == 0,
                                        accentColor: dynamicAccent,
                                        onTap: () => onSelectTab(0),
                                      ),
                                      const SizedBox(width: 8),
                                      _PanelTabButton(
                                        label: context.l10n.playerLyrics,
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
                      child: ExpandedArtworkGestures(
                        accentColor: dynamicAccent,
                        child: QueueTrackPager(
                          enableSwipe: false,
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
                    child: ExpandedArtworkGestures(
                      accentColor: dynamicAccent,
                      child: QueueTrackPager(
                        enableSwipe: false,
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
                            tooltip: '${context.l10n.navQueue} ($queueCount)',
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
                            tooltip: context.l10n.playerLyrics,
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
                              tooltip: context.l10n.sessionTitle,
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
                          if (AndroidOutputSwitcher.isSupported)
                            IconButton(
                              key: const Key('expanded-player-output-switcher-btn'),
                              tooltip: context.l10n.plrOutput,
                              onPressed: () {
                                AppHaptics.light();
                                unawaited(
                                  AndroidOutputSwitcher
                                      .showSystemOutputSwitcher(),
                                );
                              },
                              icon: Icon(
                                LucideIcons.speaker,
                                size: 21,
                                color: c.text.withValues(alpha: 0.8),
                              ),
                            ),
                          if (castSupported)
                            IconButton(
                              tooltip: context.l10n.playerCast,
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
                child: ExpandedArtworkGestures(
                  accentColor: dynamicAccent,
                  child: QueueTrackPager(
                    enableSwipe: false,
                    clipBehavior: Clip.none,
                    emptyBuilder: (_) => buildFramedCover(track),
                    itemBuilder: (_, item) => buildFramedCover(item.track),
                  ),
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
                    tooltip: '${context.l10n.navQueue} ($queueCount)',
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
                    tooltip: context.l10n.playerLyrics,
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
                      tooltip: context.l10n.sessionTitle,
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
                  if (AndroidOutputSwitcher.isSupported)
                    IconButton(
                      tooltip: context.l10n.plrOutput,
                      onPressed: () {
                        AppHaptics.light();
                        unawaited(
                          AndroidOutputSwitcher.showSystemOutputSwitcher(),
                        );
                      },
                      icon: Icon(
                        LucideIcons.speaker,
                        size: 21,
                        color: c.text.withValues(alpha: 0.8),
                      ),
                    ),
                  if (ref.watch(castProvider.select((s) => s.isSupported)))
                    IconButton(
                      tooltip: context.l10n.playerCast,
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
                  _TrackTitleWithExplicit(
                    track: track,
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
            IconButton(
              tooltip: context.l10n.trackInfoTitle,
              visualDensity: VisualDensity.compact,
              onPressed: () => unawaited(
                showTrackInfoSheet(
                  context,
                  ref,
                  track,
                  onNavigateAway: () => ref
                      .read(playerSurfaceProvider.notifier)
                      .collapseToMini(),
                ),
              ),
              icon: Icon(
                LucideIcons.info,
                size: 18,
                color: c.text.withValues(alpha: 0.78),
              ),
            ),
            Builder(
              builder: (btnCtx) => IconButton(
                tooltip: context.l10n.plrMoreTrackOptions,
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
        if (hasAccount) ...[
          const SizedBox(height: 6),
          _TrackInlineRatingRow(track: track, accentColor: dynAccent),
        ],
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
          AmbientVisualizerBar(
            accentColor: dynAccent,
            height: isWide ? 34 : 26,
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
    final s = AppScale.of(context);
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
                      tooltip: shuffled
                          ? context.l10n.playerShuffleOn
                          : context.l10n.playerShuffleOff,
                      onPressed: () {
                        AppHaptics.selection();
                        unawaited(ctrl.toggleShuffle());
                      },
                      icon: Icon(
                        LucideIcons.shuffle,
                        size: 21 * s,
                        color: shuffled
                            ? dynamicAccent
                            : c.text.withValues(alpha: 0.76),
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.commonPrevious,
                      onPressed: () {
                        AppHaptics.light();
                        unawaited(ctrl.previous());
                      },
                      icon: Icon(
                        LucideIcons.skipBack,
                        size: 25 * s,
                        color: c.text,
                      ),
                    ),
                    Semantics(
                      label: playing
                          ? context.l10n.commonPause
                          : context.l10n.commonPlay,
                      button: true,
                      child: Tooltip(
                        message: playing
                            ? context.l10n.commonPause
                            : context.l10n.commonPlay,
                        excludeFromSemantics: true,
                        child: FilledButton(
                          onPressed: () {
                            AppHaptics.light();
                            unawaited(ctrl.togglePlayPause());
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: dynamicAccent,
                            foregroundColor: onDynAccent,
                            shape: const CircleBorder(),
                            padding: EdgeInsets.zero,
                            minimumSize: Size(62 * s, 62 * s),
                          ),
                          child: buffering
                              ? SizedBox(
                                  width: 22 * s,
                                  height: 22 * s,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: onDynAccent,
                                  ),
                                )
                              : Icon(
                                  playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 32 * s,
                                ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.commonNext,
                      onPressed: hasNext
                          ? () {
                              AppHaptics.light();
                              unawaited(ctrl.next());
                            }
                          : null,
                      icon: Icon(
                        LucideIcons.skipForward,
                        size: 25 * s,
                        color: hasNext
                            ? c.text
                            : c.text.withValues(alpha: 0.36),
                      ),
                    ),
                    IconButton(
                      tooltip: localizedRepeatLabel(context, repeatMode),
                      onPressed: () {
                        AppHaptics.selection();
                        unawaited(ctrl.cycleRepeatMode());
                      },
                      icon: Icon(
                        repeatMode == RepeatMode.one
                            ? LucideIcons.repeat1
                            : LucideIcons.repeat,
                        size: 21 * s,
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
                        size: 16 * s,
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
                            label: context.l10n.playerVolume,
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

@visibleForTesting
Color readableArtistAccentColor(
  Color accent, {
  required bool isLight,
}) {
  final hsl = HSLColor.fromColor(accent);
  if (isLight) {
    final targetLightness = math.min(hsl.lightness, 0.34);
    var adjusted = hsl.withLightness(targetLightness).toColor();
    if (adjusted.computeLuminance() > 0.16) {
      adjusted = Color.lerp(adjusted, Colors.black, 0.35)!;
    }
    return adjusted;
  }

  var adjusted = accent;
  if (hsl.lightness < 0.76) {
    adjusted = hsl.withLightness(0.76).toColor();
  }
  if (adjusted.computeLuminance() < 0.52) {
    adjusted = Color.lerp(adjusted, Colors.white, 0.45)!;
  }
  if (hsl.saturation < 0.28) {
    adjusted = Color.lerp(adjusted, Colors.white, 0.55)!;
  }
  return adjusted;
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
    final artistLinkColor = readableArtistAccentColor(
      widget.accentColor,
      isLight: c.isLight,
    );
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
              unawaited(context.push('/artist/${Uri.encodeComponent(a.id)}'));
            };
          _recognizers.add(rec);
        }
        spans.add(
          TextSpan(
            text: a.name.isNotEmpty ? a.name : track.formattedArtist,
            style: TextStyle(
              color: canTap
                  ? artistLinkColor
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
            unawaited(
              context.push('/album/${Uri.encodeComponent(track.albumId)}'),
            );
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
    final ctrl = ref.read(playbackControllerProvider);
    AppHaptics.medium();
    final current = _starredOverride ?? widget.track.starred.isNotEmpty;
    final next = !current;
    setState(() {
      _starredOverride = next;
      _pending = true;
    });
    ctrl.updateTrackStarred(widget.track.id, next);
    try {
      if (next) {
        await client.star(id: widget.track.id);
      } else {
        await client.unstar(id: widget.track.id);
      }
      if (!mounted) return;
      final srv = ref.read(activeServerProvider);
      if (srv != null) {
        final cache = ref.read(serverCacheProvider);
        cache.invalidate(srv.id, 'starred');
        cache.invalidate(srv.id, 'libraryOverview');
      }
      ref.invalidate(starredProvider);
      ref.invalidate(libraryOverviewProvider);
    } catch (e) {
      ctrl.updateTrackStarred(widget.track.id, current);
      if (!mounted) return;
      setState(() => _starredOverride = current);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.plrCouldNotUpdateFavorite('$e'))),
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
      tooltip: isStarred
          ? context.l10n.plrRemoveFavorite
          : context.l10n.plrFavoriteTrack,
      visualDensity: VisualDensity.compact,
      onPressed: _toggle,
      icon: Icon(
        isStarred ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        size: 20,
        color: isStarred ? widget.accentColor : c.text.withValues(alpha: 0.8),
      ),
    );
  }
}

class _TrackTitleWithExplicit extends StatelessWidget {
  const _TrackTitleWithExplicit({required this.track, this.style});

  final Track track;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (!track.isExplicit) {
      return MarqueeText(track.title, style: style);
    }
    return Row(
      children: [
        Expanded(child: MarqueeText(track.title, style: style)),
        const SizedBox(width: 6),
        const ExplicitBadge(),
      ],
    );
  }
}

class _TrackInlineRatingRow extends ConsumerStatefulWidget {
  const _TrackInlineRatingRow({
    required this.track,
    required this.accentColor,
    this.compact = false,
  });

  final Track track;
  final Color accentColor;
  final bool compact;

  @override
  ConsumerState<_TrackInlineRatingRow> createState() =>
      _TrackInlineRatingRowState();
}

class _TrackInlineRatingRowState extends ConsumerState<_TrackInlineRatingRow> {
  int? _override;

  @override
  void didUpdateWidget(covariant _TrackInlineRatingRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id ||
        oldWidget.track.userRating != widget.track.userRating) {
      _override = null;
    }
  }

  Future<void> _setRating(int next) async {
    final prev = _override ?? widget.track.userRating ?? 0;
    setState(() => _override = next);
    final ok = await submitItemRating(
      context,
      ref,
      itemId: widget.track.id,
      rating: next,
      isTrack: true,
      albumId: widget.track.albumId.isNotEmpty ? widget.track.albumId : null,
      artistId: widget.track.artistId.isNotEmpty ? widget.track.artistId : null,
      showToast: false,
    );
    if (!ok && mounted) {
      setState(() => _override = prev);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _override ?? widget.track.userRating ?? 0;
    return Align(
      alignment: Alignment.centerLeft,
      child: StarRatingBar(
        rating: current,
        size: widget.compact ? 16 : 18,
        activeColor: widget.accentColor,
        onChanged: (v) => unawaited(_setRating(v)),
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
    final (abLoopStart, abLoopEnd) = ref.watch(
      playbackProvider.select((s) => (s.abLoopStart, s.abLoopEnd)),
    );
    final trackId = widget.track.id;
    final bookmarks = ref.watch(
      playerBookmarksProvider.select((async) {
        final list = async.asData?.value;
        if (list == null || list.isEmpty) {
          return const <Bookmark>[];
        }
        return list
            .where((b) => b.entry.id == trackId && b.position >= 0)
            .toList(growable: false);
      }),
    );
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

    final s = AppScale.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PlayerSeekBar(
          valueSeconds: durSecs > 0 ? posSecs : 0,
          bufferedSeconds: durSecs > 0 && bufSecs > posSecs ? bufSecs : null,
          durationSeconds: durSecs,
          accentColor: dynAccent,
          sliderTheme: SliderThemeData(
            trackHeight: 4 * s,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6 * s),
            overlayShape: RoundSliderOverlayShape(overlayRadius: 12 * s),
            activeTrackColor: dynAccent,
            secondaryActiveTrackColor: dynAccent.withValues(alpha: 0.44),
            inactiveTrackColor: dynAccent.withValues(alpha: 0.20),
            thumbColor: dynAccent,
          ),
          abLoopStart: abLoopStart,
          abLoopEnd: abLoopEnd,
          bookmarks: bookmarks,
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
          onSeekTo: durSecs > 0 ? (d) => unawaited(ctrl.seek(d)) : null,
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
                fontSize: 11.5 * s,
                color: c.text.withValues(alpha: 0.78),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (retryAttempt > 0)
              Text(
                context.l10n.plrRetryingAttempt(retryAttempt),
                style: TextStyle(fontSize: 11 * s, color: c.warn),
              )
            else if (!showAudioSpecs)
              QualityChip(dense: true, accentColor: dynAccent),
            Text(
              formatPlayerDuration(Duration(seconds: durSecs.round())),
              style: TextStyle(
                fontSize: 11.5 * s,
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
  const QueuePanel({
    super.key,
    this.onClose,
    this.scrollController,
    this.showHeader = true,
    this.compactRows = false,
    this.dense = false,
    this.keyPrefix = 'panel-q',
  });

  final VoidCallback? onClose;
  final ScrollController? scrollController;
  final bool showHeader;
  final bool compactRows;
  final bool dense;
  final String keyPrefix;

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
      final l10n = context.l10n;
      try {
        await ctrl.syncQueueToServer(force: true, throwOnError: true);
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.plrQueueSavedToServer)),
        );
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.plrFailedSaveQueue('$e'))),
        );
      }
    }

    Future<void> pullQueueFromServer() async {
      final messenger = ScaffoldMessenger.of(context);
      final l10n = context.l10n;
      try {
        final loaded = await ctrl.loadServerQueueFromServer(force: true);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              loaded
                  ? l10n.plrLoadedQueueFromServer
                  : l10n.plrServerQueueEmpty,
            ),
          ),
        );
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.plrFailedLoadQueue('$e'))),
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
          defaultName: context.l10n.plrQueueDateName(
            DateTime.now().toIso8601String().substring(0, 10),
          ),
          tracks: [for (final item in items) item.track],
        ),
      );
    }

    void clearUpNextWithUndo() =>
        clearQueueUpNextWithUndo(context, ctrl, queue);

    return LayoutBuilder(
      builder: (context, panelBox) {
        final showDuration = !widget.compactRows && panelBox.maxWidth >= 320;
        final compactHeader = panelBox.maxWidth < 420;
        final ultraNarrowHeader = panelBox.maxWidth < 240;
        return Column(
          children: [
            if (widget.showHeader) ...[
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: ultraNarrowHeader
                      ? AppTokens.spaceSm
                      : AppTokens.spaceMd,
                  vertical: AppTokens.spaceSm,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: ultraNarrowHeader ? 4 : 8,
                    runSpacing: 4,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 2,
                        runSpacing: 2,
                        children: [
                          Text(
                            queue.shuffled
                                ? context.l10n.plrShuffledQueue
                                : context.l10n.plrPlayQueue,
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
                                context.l10n.plrInstantMixAdded,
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
                                onPressed: () =>
                                    showSleepAndSpeedSheet(context, ref),
                              ),
                            ),
                          if (!ultraNarrowHeader) ...[
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: _filterOpen
                                  ? context.l10n.plrCloseFilter
                                  : context.l10n.plrFilterQueue,
                              onPressed: items.isEmpty && !_filterOpen
                                  ? null
                                  : _toggleFilter,
                              icon: Icon(
                                LucideIcons.search,
                                size: 16,
                                color: (_filterOpen || hasQuery)
                                    ? c.accent
                                    : null,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: _downloadedOnly
                                  ? context.l10n.plrShowAllQueueTracks
                                  : context.l10n.plrDownloadedOnly,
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
                          ],
                          if (compactHeader)
                            PopupMenuButton<String>(
                              tooltip: context.l10n.plrQueueActions,
                              padding: EdgeInsets.zero,
                              style: IconButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              icon: const Icon(
                                LucideIcons.moreVertical,
                                size: 17,
                              ),
                              onSelected: (value) {
                                switch (value) {
                                  case 'toggle_filter':
                                    _toggleFilter();
                                  case 'toggle_downloaded':
                                    _toggleDownloadedOnly();
                                  case 'toggle_auto_extend':
                                    final autoExtend = ref
                                        .read(settingsProvider)
                                        .autoExtendEnabled;
                                    ref
                                        .read(settingsProvider.notifier)
                                        .setAutoExtendEnabled(!autoExtend);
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
                              itemBuilder: (context) {
                                final autoExtend = ref
                                    .read(settingsProvider)
                                    .autoExtendEnabled;
                                return [
                                  if (ultraNarrowHeader) ...[
                                    PopupMenuItem<String>(
                                      value: 'toggle_filter',
                                      enabled:
                                          items.isNotEmpty || _filterOpen,
                                      child: ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: Icon(
                                          LucideIcons.search,
                                          size: 16,
                                          color: (_filterOpen || hasQuery)
                                              ? c.accent
                                              : null,
                                        ),
                                        title: Text(
                                          _filterOpen
                                              ? context.l10n.plrCloseFilter
                                              : context.l10n.plrFilterQueue,
                                        ),
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'toggle_downloaded',
                                      enabled:
                                          items.isNotEmpty || _downloadedOnly,
                                      child: ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: Icon(
                                          LucideIcons.download,
                                          size: 16,
                                          color: _downloadedOnly
                                              ? c.accent
                                              : null,
                                        ),
                                        title: Text(
                                          _downloadedOnly
                                              ? context.l10n.plrShowAllQueueTracks
                                              : context.l10n.plrDownloadedOnly,
                                        ),
                                      ),
                                    ),
                                    PopupMenuItem<String>(
                                      value: 'toggle_auto_extend',
                                      child: ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: Icon(
                                          LucideIcons.sparkles,
                                          size: 16,
                                          color: autoExtend ? c.accent : null,
                                        ),
                                        title: Text(
                                          autoExtend
                                              ? context.l10n.plrAutoExtendQueueOn
                                              : context.l10n.plrAutoExtendQueueOff,
                                        ),
                                      ),
                                    ),
                                    const PopupMenuDivider(),
                                  ],
                                  PopupMenuItem<String>(
                                    value: 'save_playlist',
                                    enabled: items.isNotEmpty,
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        LucideIcons.listPlus,
                                        size: 16,
                                      ),
                                      title: Text(
                                        context.l10n.plrSaveQueueAsPlaylist,
                                      ),
                                    ),
                                  ),
                                  PopupMenuItem<String>(
                                    value: 'push_server',
                                    enabled: items.isNotEmpty,
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        LucideIcons.cloudUpload,
                                        size: 16,
                                      ),
                                      title: Text(
                                        context.l10n.plrSaveQueueToServer,
                                      ),
                                    ),
                                  ),
                                  PopupMenuItem<String>(
                                    value: 'pull_server',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        LucideIcons.cloudDownload,
                                        size: 16,
                                      ),
                                      title: Text(
                                        context.l10n.plrGetQueueFromServer,
                                      ),
                                    ),
                                  ),
                                  if (hasUpNext)
                                    PopupMenuItem<String>(
                                      value: 'clear_up_next',
                                      child: ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(
                                          LucideIcons.trash2,
                                          size: 16,
                                        ),
                                        title: Text(
                                          context.l10n.plrClearUpNext,
                                        ),
                                      ),
                                    ),
                                ];
                              },
                            )
                          else ...[
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: context.l10n.plrSaveQueueAsPlaylist,
                              onPressed:
                                  items.isEmpty ? null : saveQueueAsPlaylist,
                              icon: const Icon(LucideIcons.listPlus, size: 16),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: context.l10n.plrSaveQueueToServer,
                              onPressed:
                                  items.isEmpty ? null : pushQueueToServer,
                              icon: const Icon(
                                LucideIcons.cloudUpload,
                                size: 16,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: context.l10n.plrGetQueueFromServer,
                              onPressed: pullQueueFromServer,
                              icon: const Icon(
                                LucideIcons.cloudDownload,
                                size: 16,
                              ),
                            ),
                            if (hasUpNext)
                              TextButton(
                                onPressed: clearUpNextWithUndo,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  minimumSize: isTouchLayout
                                      ? const Size(48, 48)
                                      : Size.zero,
                                  tapTargetSize: isTouchLayout
                                      ? MaterialTapTargetSize.padded
                                      : MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(context.l10n.plrClearUpNext),
                              ),
                          ],
                          if (widget.onClose != null)
                            IconButton(
                              tooltip: context.l10n.plrCloseQueue,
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
                          hintText: context.l10n.plrFilterQueueHint,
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
                                  tooltip: context.l10n.detailClearFilter,
                                  onPressed: () {
                                    _filterDebounce?.cancel();
                                    _filterCtrl.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: Icon(
                                    LucideIcons.x,
                                    size: 14,
                                    color: c.dim,
                                  ),
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          filled: true,
                          fillColor: c.card,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                            borderSide: BorderSide(color: c.line),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
                            borderSide: BorderSide(color: c.line),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppTokens.radiusMd,
                            ),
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
                          context.l10n.plrDownloadedOnly,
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
            ],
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
                      context.l10n.plrBuildingMix,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.text.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: SharedQueueList(
                filteredEntries: isFiltered ? filteredEntries : null,
                scrollController: widget.scrollController,
                onBeforeNavigate: widget.onClose,
                compact: widget.compactRows,
                dense: widget.dense,
                showArtwork: !widget.compactRows,
                showDuration: showDuration,
                showOverflowMenu: true,
                showPlayingIndicator: true,
                isTouchLayout: isTouchLayout,
                itemExtent: widget.dense ? null : _queueItemExtent,
                padding: widget.dense
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(vertical: AppTokens.spaceXs),
                keyPrefix: widget.keyPrefix,
                emptyState: isFiltered
                    ? Center(
                        child: Text(
                          _downloadedOnly && !hasQuery
                              ? context.l10n.plrNoDownloadedTracksInQueue
                              : (_downloadedOnly
                                    ? context
                                          .l10n
                                          .plrNoMatchingDownloadedTracksInQueue
                                    : context.l10n.plrNoMatchingTracksInQueue),
                          style: TextStyle(fontSize: 13, color: c.dim),
                        ),
                      )
                    : null,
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
      tooltip: autoExtend
          ? context.l10n.plrAutoExtendQueueOn
          : context.l10n.plrAutoExtendQueueOff,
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

Future<void> _showPulloutQueueDrawer(
  BuildContext context, {
  ResolvedWorkspaceDrawerTheme? drawerTheme,
}) async {
  AppHaptics.selection();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final c = drawerTheme?.colors ?? ctx.colors;
      final sheetColor = drawerTheme?.sheetColor ?? c.elevated;
      final borderColor = drawerTheme?.borderColor ?? c.line;
      final radius = drawerTheme?.radius ?? AppTokens.radiusXl;
      Widget sheet = DraggableScrollableSheet(
        initialChildSize: 0.62,
        minChildSize: 0.35,
        maxChildSize: 0.92,
        expand: false,
        builder: (ctx, scrollController) => Container(
          decoration: BoxDecoration(
            color: sheetColor,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(radius),
            ),
            border: Border(top: BorderSide(color: borderColor)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.text.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Expanded(
                  child: QueuePanel(
                    scrollController: scrollController,
                    onClose: () {
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (drawerTheme != null) {
        sheet = Theme(
          data: Theme.of(ctx).copyWith(extensions: [drawerTheme.colors]),
          child: sheet,
        );
      }
      return sheet;
    },
  );
}

class _ModularBottomDrawerBar extends ConsumerWidget {
  const _ModularBottomDrawerBar({
    required this.onOpenQueueDrawer,
    this.drawerTheme,
  });

  final VoidCallback onOpenQueueDrawer;
  final ResolvedWorkspaceDrawerTheme? drawerTheme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = drawerTheme?.colors ?? context.colors;
    final barBg =
        drawerTheme?.barBackgroundColor ?? c.bg.withValues(alpha: 0.45);
    final pillBg =
        drawerTheme?.pillColor ?? c.elevated.withValues(alpha: 0.55);
    final borderColor =
        drawerTheme?.borderColor ?? c.line.withValues(alpha: 0.45);
    final nextInfo = ref.watch(
      playbackProvider.select((s) {
        final q = s.queue;
        final nextIdx = q.currentIndex + 1;
        if (nextIdx >= 0 && nextIdx < q.items.length) {
          return (title: q.items[nextIdx].track.title, count: q.items.length);
        }
        return (title: null, count: q.items.length);
      }),
    );
    final nextTitle = nextInfo.title ??
        (nextInfo.count == 0
            ? null
            : context.l10n.plrCountInQueue(nextInfo.count));

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -180) {
          onOpenQueueDrawer();
        }
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
        decoration: BoxDecoration(
          color: barBg,
          border: Border(
            top: BorderSide(color: borderColor.withValues(alpha: 0.65)),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onOpenQueueDrawer,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.chevronUp, size: 14, color: c.dim),
                const SizedBox(width: 6),
                Icon(LucideIcons.listMusic, size: 14, color: c.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    nextTitle == null
                        ? context.l10n.plrUpNextTitle
                        : context.l10n.plrUpNextTrack(nextTitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: c.text,
                    ),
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
                            child: ExpandedArtworkGestures(
                              accentColor: dynamicAccent,
                              child: QueueTrackPager(
                                enableSwipe: false,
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
                                  _TrackTitleWithExplicit(
                                    track: track,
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
                            IconButton(
                              tooltip: context.l10n.trackInfoTitle,
                              visualDensity: VisualDensity.compact,
                              onPressed: () => unawaited(
                                showTrackInfoSheet(
                                  context,
                                  ref,
                                  track,
                                  onNavigateAway: () => ref
                                      .read(playerSurfaceProvider.notifier)
                                      .collapseToMini(),
                                ),
                              ),
                              icon: Icon(
                                LucideIcons.info,
                                size: 18,
                                color: c.text.withValues(alpha: 0.78),
                              ),
                            ),
                            Builder(
                              builder: (btnCtx) => IconButton(
                                tooltip: context.l10n.plrMoreTrackOptions,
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
                        if (hasAccount) ...[
                          const SizedBox(height: 8),
                          _TrackInlineRatingRow(
                            track: track,
                            accentColor: dynamicAccent,
                          ),
                        ],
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
                                AmbientVisualizerBar(
                                  accentColor: dynamicAccent,
                                  height: 38,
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
                          child: ExpandedArtworkGestures(
                            enableDoubleTapSeek: false,
                            borderRadius: AppTokens.radiusMd,
                            accentColor: dynamicAccent,
                            child: QueueTrackPager(
                              enableSwipe: false,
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
                  ),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TrackTitleWithExplicit(
                          track: track,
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
                  IconButton(
                    tooltip: context.l10n.trackInfoTitle,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => unawaited(
                      showTrackInfoSheet(
                        context,
                        ref,
                        track,
                        onNavigateAway: () => ref
                            .read(playerSurfaceProvider.notifier)
                            .collapseToMini(),
                      ),
                    ),
                    icon: Icon(
                      LucideIcons.info,
                      size: 17,
                      color: c.text.withValues(alpha: 0.78),
                    ),
                  ),
                  Builder(
                    builder: (btnCtx) => IconButton(
                      tooltip: context.l10n.plrMoreTrackOptions,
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
              if (hasAccount) ...[
                const SizedBox(height: 6),
                _TrackInlineRatingRow(
                  track: track,
                  accentColor: dynamicAccent,
                  compact: true,
                ),
              ],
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
                AmbientVisualizerBar(
                  accentColor: dynamicAccent,
                  height: 24,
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
    final s = AppScale.of(context);
    final iconDensity = s >= 1.15
        ? VisualDensity.standard
        : VisualDensity.compact;
    final tightCompact = !isWide && MediaQuery.sizeOf(context).width < 420;

    final transportButtons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: shuffled
              ? context.l10n.playerShuffleOn
              : context.l10n.playerShuffleOff,
          visualDensity: iconDensity,
          onPressed: () {
            AppHaptics.selection();
            unawaited(ctrl.toggleShuffle());
          },
          icon: Icon(
            LucideIcons.shuffle,
            size: 19 * s,
            color: shuffled ? dynamicAccent : c.text.withValues(alpha: 0.76),
          ),
        ),
        if (!tightCompact) SizedBox(width: 4 * s),
        IconButton(
          tooltip: context.l10n.commonPrevious,
          visualDensity: iconDensity,
          onPressed: () {
            AppHaptics.light();
            unawaited(ctrl.previous());
          },
          icon: Icon(LucideIcons.skipBack, size: 22 * s, color: c.text),
        ),
        SizedBox(width: tightCompact ? 2 : 6 * s),
        Semantics(
          label: playing
              ? context.l10n.commonPause
              : context.l10n.commonPlay,
          button: true,
          child: Tooltip(
            message: playing
                ? context.l10n.commonPause
                : context.l10n.commonPlay,
            excludeFromSemantics: true,
            child: FilledButton(
              onPressed: () {
                AppHaptics.light();
                unawaited(ctrl.togglePlayPause());
              },
              style: FilledButton.styleFrom(
                backgroundColor: dynamicAccent,
                foregroundColor: onDynAccent,
                shape: const CircleBorder(),
                padding: EdgeInsets.zero,
                minimumSize: Size(48 * s, 48 * s),
              ),
              child: buffering
                  ? SizedBox(
                      width: 18 * s,
                      height: 18 * s,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: onDynAccent,
                      ),
                    )
                  : Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 26 * s,
                    ),
            ),
          ),
        ),
        SizedBox(width: tightCompact ? 2 : 6 * s),
        IconButton(
          tooltip: context.l10n.commonNext,
          visualDensity: iconDensity,
          onPressed: hasNext
              ? () {
                  AppHaptics.light();
                  unawaited(ctrl.next());
                }
              : null,
          icon: Icon(
            LucideIcons.skipForward,
            size: 22 * s,
            color: hasNext ? c.text : c.text.withValues(alpha: 0.36),
          ),
        ),
        if (!tightCompact) SizedBox(width: 4 * s),
        IconButton(
          tooltip: localizedRepeatLabel(context, repeatMode),
          visualDensity: iconDensity,
          onPressed: () {
            AppHaptics.selection();
            unawaited(ctrl.cycleRepeatMode());
          },
          icon: Icon(
            repeatMode == RepeatMode.one
                ? LucideIcons.repeat1
                : LucideIcons.repeat,
            size: 19 * s,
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
                            size: (38 * s).roundToDouble(),
                            radius: 7,
                          ),
                          SizedBox(width: 10 * s),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13 * s,
                                          fontWeight: FontWeight.w700,
                                          color: c.text,
                                        ),
                                      ),
                                    ),
                                    if (track.isExplicit) ...[
                                      const SizedBox(width: 5),
                                      const ExplicitBadge(compact: true),
                                    ],
                                  ],
                                ),
                                if (track.formattedArtist.isNotEmpty)
                                  Text(
                                    track.formattedArtist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5 * s,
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
                              tooltip: context.l10n.sessionTitle,
                              visualDensity: iconDensity,
                              onPressed: () {
                                AppHaptics.light();
                                unawaited(showSessionsSheet(context, ref));
                              },
                              icon: Icon(
                                LucideIcons.monitorSpeaker,
                                size: 18 * s,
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
                          if (AndroidOutputSwitcher.isSupported) ...[
                            IconButton(
                              tooltip: context.l10n.plrOutput,
                              visualDensity: iconDensity,
                              onPressed: () {
                                AppHaptics.light();
                                unawaited(
                                  AndroidOutputSwitcher
                                      .showSystemOutputSwitcher(),
                                );
                              },
                              icon: Icon(
                                LucideIcons.speaker,
                                size: 18 * s,
                                color: c.text.withValues(alpha: 0.76),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                          if (castInfo.supported) ...[
                            IconButton(
                              tooltip: context.l10n.playerCast,
                              visualDensity: iconDensity,
                              onPressed: () {
                                AppHaptics.light();
                                unawaited(showCastSheet(context, ref));
                              },
                              icon: Icon(
                                LucideIcons.cast,
                                size: 18 * s,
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
                            size: 16 * s,
                            color: c.text.withValues(alpha: 0.76),
                          ),
                          Flexible(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: 120 * s),
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: dynamicAccent,
                                  inactiveTrackColor:
                                      dynamicAccent.withValues(alpha: 0.24),
                                  thumbColor: dynamicAccent,
                                ),
                                child: Semantics(
                                  label: context.l10n.playerVolume,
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
                      if (castInfo.supported ||
                          AndroidOutputSwitcher.isSupported)
                        Align(
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (AndroidOutputSwitcher.isSupported)
                                IconButton(
                                  tooltip: context.l10n.plrOutput,
                                  visualDensity: iconDensity,
                                  onPressed: () {
                                    AppHaptics.light();
                                    unawaited(
                                      AndroidOutputSwitcher
                                          .showSystemOutputSwitcher(),
                                    );
                                  },
                                  icon: Icon(
                                    LucideIcons.speaker,
                                    size: 19 * s,
                                    color: c.text.withValues(alpha: 0.76),
                                  ),
                                ),
                              if (castInfo.supported)
                                IconButton(
                                  tooltip: context.l10n.playerCast,
                                  visualDensity: iconDensity,
                                  onPressed: () {
                                    AppHaptics.light();
                                    unawaited(showCastSheet(context, ref));
                                  },
                                  icon: Icon(
                                    LucideIcons.cast,
                                    size: 19 * s,
                                    color: castInfo.active
                                        ? dynamicAccent
                                        : c.text.withValues(alpha: 0.76),
                                  ),
                                ),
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

String _formatAbTimestamp(Duration d) {
  final totalSecs = d.isNegative ? 0 : d.inSeconds;
  final mins = totalSecs ~/ 60;
  final secs = (totalSecs % 60).toString().padLeft(2, '0');
  return '$mins:$secs';
}

class _AbLoopPillButton extends StatelessWidget {
  const _AbLoopPillButton({
    required this.start,
    required this.end,
    required this.accentColor,
    required this.onTap,
    required this.onLongPress,
    this.compact = false,
  });

  final Duration? start;
  final Duration? end;
  final Color accentColor;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = AppScale.of(context);
    final hasStart = start != null;
    final isActive = start != null && end != null && end! > start!;

    final String label;
    final String tooltip;
    if (isActive) {
      final range =
          '${_formatAbTimestamp(start!)}–${_formatAbTimestamp(end!)}';
      label = compact ? 'A↔B' : 'A↔B $range';
      tooltip = context.l10n.plrAbLoopActiveTooltip(range);
    } else if (hasStart) {
      final aStr = _formatAbTimestamp(start!);
      label = compact ? 'A…' : 'A $aStr…';
      tooltip = context.l10n.plrAbLoopPointASetTooltip(aStr);
    } else {
      label = 'A-B';
      tooltip = context.l10n.plrAbLoopIdleTooltip;
    }

    return Tooltip(
      message: tooltip,
      child: Material(
        key: const Key('player-ab-loop-pill'),
        color: hasStart
            ? accentColor.withValues(alpha: isActive ? 0.22 : 0.14)
            : c.text.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color: hasStart
                ? accentColor.withValues(alpha: isActive ? 0.65 : 0.45)
                : c.text.withValues(alpha: 0.16),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            AppHaptics.selection();
            onTap();
          },
          onLongPress: hasStart
              ? () {
                  AppHaptics.selection();
                  onLongPress();
                }
              : null,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 4 * s),
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 11 * s,
                fontWeight: FontWeight.w700,
                color: hasStart
                    ? accentColor
                    : c.text.withValues(alpha: 0.8),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
    final s = AppScale.of(context);
    final isCustom = !lockedBySession && (speed - 1.0).abs() > 0.01;
    return Tooltip(
      message: lockedBySession
          ? context.l10n.plrSpeedLockedSession
          : context.l10n.plrPlaybackSpeedValue(formatPlaybackSpeed(speed)),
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
            padding: EdgeInsets.symmetric(horizontal: 8 * s, vertical: 4 * s),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (lockedBySession) ...[
                  Icon(
                    LucideIcons.lock,
                    size: 11 * s,
                    color: c.text.withValues(alpha: 0.65),
                  ),
                  SizedBox(width: 4 * s),
                ],
                Text(
                  formatPlaybackSpeed(speed),
                  style: TextStyle(
                    fontSize: 11.5 * s,
                    fontWeight: FontWeight.w700,
                    color: isCustom
                        ? accentColor
                        : c.text.withValues(
                            alpha: lockedBySession ? 0.65 : 0.8,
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
    final s = AppScale.of(context);
    if (!isActive) {
      return IconButton(
        tooltip: context.l10n.plrSleepTimerAndSpeed,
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
          size: 19 * s,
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
          message: '${context.l10n.playerSleepTimer} ($remaining)',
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
                  context.l10n.plrPlaybackSpeedHeading,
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
                    child: Text(
                      context.l10n.commonReset,
                      style: const TextStyle(fontSize: 12),
                    ),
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
                      context.l10n.plrSpeedLockedSession,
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
                  context.l10n.playerSleepTimer,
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
                    context.l10n.ambienceOff,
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
                  label: context.l10n.ambienceOff,
                  selected: !sleepTimer.isActive,
                  onTap: () {
                    AppHaptics.selection();
                    ctrl.cancelSleepTimer();
                  },
                ),
                for (final dur in SleepTimer.presets)
                  _SheetOptionChip(
                    label: context.l10n.plrMinutesShort(dur.inMinutes),
                    selected:
                        sleepTimer.isTimed && sleepTimer.totalDuration == dur,
                    onTap: () {
                      AppHaptics.selection();
                      ctrl.setSleepTimer(dur);
                    },
                  ),
                _SheetOptionChip(
                  label: context.l10n.plrEndOfTrack,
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
