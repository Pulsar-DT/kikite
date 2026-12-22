import 'dart:async';

import 'package:flutter/gestures.dart' show kPrimaryMouseButton;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app/providers.dart';
import '../core/desktop/window_controls.dart';
import '../core/theme/tokens.dart';
import '../core/theme/widgets.dart';
import '../l10n/l10n.dart';

/// Wraps [child] with a desktop window drag and double-tap-to-maximize region
/// when [enabled] is true.
///
/// The drag recognizer is placed *behind* [child] in a [Stack] so interactive
/// descendants (buttons, menus, inputs) handle taps immediately with zero
/// double-tap disambiguation delay and never accidentally trigger maximize on
/// rapid clicks, while any empty space in [child] drags or maximizes the
/// native frameless window.
///
/// Important: do not pass an opaque [DecoratedBox] / decorated [Container] as
/// [child] — `RenderDecoratedBox.hitTestSelf` returns `true` for the whole
/// rectangle and blocks hits from reaching the drag target behind it. Place
/// background/border decorations *outside* [DesktopWindowDragArea] instead.
///
/// Set [translucentOverlay] to `true` when using this widget as an overlay strip
/// on top of a canvas with no child controls of its own.
class DesktopWindowDragArea extends StatelessWidget {
  const DesktopWindowDragArea({
    super.key,
    required this.enabled,
    required this.child,
    this.onDoubleTap,
    this.translucentOverlay = false,
  });

  final bool enabled;
  final Widget child;
  final VoidCallback? onDoubleTap;
  final bool translucentOverlay;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final doubleTap =
        onDoubleTap ?? () => unawaited(DesktopWindow.toggleMaximize());
    if (translucentOverlay) {
      return _DesktopDragHitTarget(
        behavior: HitTestBehavior.translucent,
        onDoubleTap: doubleTap,
        child: child,
      );
    }
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: _DesktopDragHitTarget(
            behavior: HitTestBehavior.opaque,
            onDoubleTap: doubleTap,
            child: const SizedBox.expand(),
          ),
        ),
        child,
      ],
    );
  }
}

class _DesktopDragHitTarget extends StatefulWidget {
  const _DesktopDragHitTarget({
    required this.behavior,
    required this.onDoubleTap,
    required this.child,
  });

  final HitTestBehavior behavior;
  final VoidCallback onDoubleTap;
  final Widget child;

  @override
  State<_DesktopDragHitTarget> createState() => _DesktopDragHitTargetState();
}

class _DesktopDragHitTargetState extends State<_DesktopDragHitTarget> {
  static const double _mouseDragThresholdPx = 4.0;

  int? _activePointer;
  Offset? _downPosition;
  bool _dragDispatched = false;

  void _triggerDrag() {
    if (_dragDispatched) return;
    _dragDispatched = true;
    unawaited(DesktopWindow.startDrag());
  }

  void _resetPointer(int pointer) {
    if (_activePointer == pointer) {
      _activePointer = null;
      _downPosition = null;
      _dragDispatched = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: widget.behavior,
      onPointerDown: (event) {
        if ((event.buttons & kPrimaryMouseButton) != 0) {
          _activePointer = event.pointer;
          _downPosition = event.position;
          _dragDispatched = false;
        }
      },
      onPointerMove: (event) {
        if (_activePointer != event.pointer || _dragDispatched) return;
        if ((event.buttons & kPrimaryMouseButton) == 0) {
          _resetPointer(event.pointer);
          return;
        }
        final origin = _downPosition;
        if (origin != null &&
            (event.position - origin).distance >= _mouseDragThresholdPx) {
          _triggerDrag();
        }
      },
      onPointerUp: (event) => _resetPointer(event.pointer),
      onPointerCancel: (event) => _resetPointer(event.pointer),
      child: GestureDetector(
        key: const ValueKey('desktop_window_drag_area'),
        behavior: widget.behavior,
        onPanStart: (_) => _triggerDrag(),
        onDoubleTap: widget.onDoubleTap,
        child: widget.child,
      ),
    );
  }
}

/// Standard frameless desktop window control buttons (Minimize, Maximize /
/// Restore, Close) synced with native window maximize state.
class DesktopWindowButtons extends StatefulWidget {
  const DesktopWindowButtons({
    super.key,
    this.showLeadingDivider = true,
    this.iconColor,
    this.buttonWidth = 44,
    this.fallbackHeight = 38,
  });

  final bool showLeadingDivider;
  final Color? iconColor;
  final double buttonWidth;
  final double fallbackHeight;

  @override
  State<DesktopWindowButtons> createState() => _DesktopWindowButtonsState();
}

class _DesktopWindowButtonsState extends State<DesktopWindowButtons>
    with WidgetsBindingObserver {
  bool _isMaximized = false;
  StreamSubscription<bool>? _maximizedSub;
  Timer? _metricsRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _maximizedSub = DesktopWindow.onMaximizedChanged.listen((maximized) {
      if (mounted && maximized != _isMaximized) {
        setState(() => _isMaximized = maximized);
      }
    });
    unawaited(_refreshMaximized());
  }

  @override
  void dispose() {
    _metricsRefreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_maximizedSub?.cancel());
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    // Debounce platform MethodChannel queries during interactive window drags;
    // maximize/restore transitions are pushed immediately via
    // DesktopWindow.onMaximizedChanged.
    _metricsRefreshTimer?.cancel();
    _metricsRefreshTimer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) {
        unawaited(_refreshMaximized());
      }
    });
  }

  Future<void> _refreshMaximized() async {
    final maximized = await DesktopWindow.isMaximized();
    if (mounted && maximized != _isMaximized) {
      setState(() => _isMaximized = maximized);
    }
  }

  Future<void> _handleToggleMaximize() async {
    await DesktopWindow.toggleMaximize();
    final maximized = await DesktopWindow.isMaximized();
    if (mounted && maximized != _isMaximized) {
      setState(() => _isMaximized = maximized);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : widget.fallbackHeight;
        return SizedBox(
          height: height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showLeadingDivider) ...[
                const SizedBox(width: 8),
                Center(child: Container(width: 1, height: 18, color: c.line)),
                const SizedBox(width: 4),
              ],
              ValueListenableBuilder<bool>(
                valueListenable: DesktopWindow.miniPlayerModeNotifier,
                builder: (context, isMini, _) {
                  return _WindowControlButton(
                    key: const ValueKey('desktop_window_mini_player'),
                    tooltip: isMini
                        ? l10n.miscExitMiniPlayer
                        : l10n.miscMiniPlayerAlwaysOnTop,
                    icon: LucideIcons.pictureInPicture2,
                    iconSize: 13,
                    width: 36,
                    defaultFgColor: isMini ? c.accent : widget.iconColor,
                    onTap: () => unawaited(DesktopWindow.toggleMiniPlayerMode()),
                  );
                },
              ),
              _WindowControlButton(
                key: const ValueKey('desktop_window_minimize'),
                tooltip: l10n.miscMinimize,
                icon: LucideIcons.minus,
                width: widget.buttonWidth,
                defaultFgColor: widget.iconColor,
                onTap: () => unawaited(DesktopWindow.minimize()),
              ),
              _WindowControlButton(
                key: const ValueKey('desktop_window_maximize'),
                tooltip: _isMaximized ? l10n.miscRestore : l10n.miscMaximize,
                icon: _isMaximized ? LucideIcons.copy : LucideIcons.square,
                iconSize: 13,
                width: widget.buttonWidth,
                defaultFgColor: widget.iconColor,
                onTap: () => unawaited(_handleToggleMaximize()),
              ),
              _WindowControlButton(
                key: const ValueKey('desktop_window_close'),
                tooltip: l10n.commonClose,
                icon: LucideIcons.x,
                isClose: true,
                width: widget.buttonWidth,
                defaultFgColor: widget.iconColor,
                onTap: () => unawaited(DesktopWindow.close()),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WindowControlButton extends StatefulWidget {
  const _WindowControlButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.width = 44,
    this.iconSize = 14,
    this.isClose = false,
    this.defaultFgColor,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final double width;
  final double iconSize;
  final bool isClose;
  final Color? defaultFgColor;

  @override
  State<_WindowControlButton> createState() => _WindowControlButtonState();
}

class _WindowControlButtonState extends State<_WindowControlButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bgColor = _hovered
        ? (widget.isClose
            ? c.err.withValues(alpha: 0.9)
            : c.text.withValues(alpha: 0.12))
        : Colors.transparent;
    final fgColor = _hovered
        ? (widget.isClose ? Colors.white : c.text)
        : (widget.defaultFgColor ?? c.dim);

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: widget.width,
            height: double.infinity,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.zero,
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: widget.iconSize, color: fgColor),
          ),
        ),
      ),
    );
  }
}

/// Returns whether the custom frameless desktop title bar is active for the
/// current platform and live window state.
bool isDesktopCustomTitleBarActive(WidgetRef ref) =>
    DesktopWindow.isSupported &&
    ref.watch(
      settingsProvider.select((s) => s.effectiveDesktopCustomTitleBar),
    );

/// Unified frameless top bar for standalone desktop routes (Settings, Onzoku
/// Manager, Server Admin, Player Layouts, Logs, Auth, etc.) that render outside
/// [AppShell]. Provides window drag, double-click maximize/restore, optional
/// back navigation, title/subtitle, and native-style window control buttons.
class DesktopStandaloneTitleBar extends StatelessWidget {
  const DesktopStandaloneTitleBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.onBack,
    this.backTooltip,
    this.actions = const [],
    this.height = 44,
    this.showAppLogoWhenNoLeading = true,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final VoidCallback? onBack;
  final String? backTooltip;
  final List<Widget> actions;
  final double height;
  final bool showAppLogoWhenNoLeading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cleanSubtitle = subtitle?.trim() ?? '';

    return Material(
      color: c.shellSurface,
      child: Container(
        key: const ValueKey('desktop_standalone_title_bar'),
        height: height,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.line)),
        ),
        child: DesktopWindowDragArea(
          enabled: true,
          child: Padding(
            padding: EdgeInsets.only(left: onBack != null ? 6 : 12),
            child: Row(
              children: [
                if (onBack != null) ...[
                  IconButton(
                    tooltip: backTooltip ?? context.l10n.commonBack,
                    visualDensity: VisualDensity.compact,
                    onPressed: onBack,
                    icon: const Icon(LucideIcons.chevronLeft, size: 18),
                  ),
                  const SizedBox(width: 2),
                ],
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 8),
                ] else if (showAppLogoWhenNoLeading) ...[
                  const KikiteLogo(size: 18),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: height >= 42 ? 14 : 13,
                            color: c.text,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (cleanSubtitle.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            cleanSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.dim,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (actions.isNotEmpty) ...actions,
                DesktopWindowButtons(
                  showLeadingDivider: actions.isNotEmpty,
                  fallbackHeight: height,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Wraps a standalone root screen with [DesktopStandaloneTitleBar] when custom
/// frameless desktop window chrome is enabled. Renders [child] directly on
/// mobile, web, and native-frame desktop windows.
class DesktopStandaloneWindowFrame extends ConsumerWidget {
  const DesktopStandaloneWindowFrame({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.leading,
    this.onBack,
    this.backTooltip,
    this.actions = const [],
    this.height = 38,
  });

  final String title;
  final Widget child;
  final String? subtitle;
  final Widget? leading;
  final VoidCallback? onBack;
  final String? backTooltip;
  final List<Widget> actions;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isDesktopCustomTitleBarActive(ref)) {
      return child;
    }
    return Material(
      color: context.colors.bg,
      child: Column(
        children: [
          DesktopStandaloneTitleBar(
            title: title,
            subtitle: subtitle,
            leading: leading,
            onBack: onBack,
            backTooltip: backTooltip,
            actions: actions,
            height: height,
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
