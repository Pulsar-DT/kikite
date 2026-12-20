import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/theme/haptics.dart';
import '../../core/theme/tokens.dart';

/// Shared keyboard shortcuts mapping TV remote and keyboard activation keys
/// (`Enter`, `NumpadEnter`, `Space`, `Select`, `GameButtonA`) to [ActivateIntent].
const Map<ShortcutActivator, Intent> kTvActivationShortcuts =
    <ShortcutActivator, Intent>{
      SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
      SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
      SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
      SingleActivator(LogicalKeyboardKey.gameButtonA): ActivateIntent(),
    };

/// Shared D-pad focus/activation wrapper that handles focus state, smooth scale,
/// automatic `Scrollable.ensureVisible` centering, and remote activation keys.
class _TvFocusableBase extends StatefulWidget {
  const _TvFocusableBase({
    required this.focusedScale,
    required this.ensureVisibleAlignment,
    required this.enabled,
    required this.autofocus,
    required this.builder,
    this.focusNode,
    this.onTap,
    this.onFocusChange,
  });

  final double focusedScale;
  final double ensureVisibleAlignment;
  final bool enabled;
  final bool autofocus;
  final FocusNode? focusNode;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onFocusChange;
  final Widget Function(BuildContext context, bool focused) builder;

  @override
  State<_TvFocusableBase> createState() => _TvFocusableBaseState();
}

class _TvFocusableBaseState extends State<_TvFocusableBase> {
  late bool _focused;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _focused = widget.focusNode?.hasFocus ?? false;
  }

  void _handleFocusChanged(bool hasFocus) {
    if (_focused != hasFocus) {
      setState(() => _focused = hasFocus);
    }
    widget.onFocusChange?.call(hasFocus);
    if (hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          Scrollable.ensureVisible(
            context,
            alignment: widget.ensureVisibleAlignment,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
          ),
        );
      });
    }
  }

  void _activate() {
    if (!widget.enabled || widget.onTap == null) return;
    AppHaptics.selection();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    final active = _focused && widget.enabled;
    final scale = active ? widget.focusedScale : (_hovered && widget.enabled ? 1.015 : 1.0);

    return AnimatedScale(
      scale: scale,
      duration: AppTokens.uiMotion,
      curve: Curves.easeOutCubic,
      child: FocusableActionDetector(
        enabled: widget.enabled,
        autofocus: widget.autofocus,
        focusNode: widget.focusNode,
        shortcuts: kTvActivationShortcuts,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
          ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
            onInvoke: (_) {
              _activate();
              return null;
            },
          ),
        },
        onFocusChange: _handleFocusChanged,
        onShowHoverHighlight: (hovered) {
          if (_hovered != hovered) {
            setState(() => _hovered = hovered);
          }
        },
        mouseCursor: widget.enabled && widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? _activate : null,
          child: widget.builder(context, active),
        ),
      ),
    );
  }
}

/// D-pad focusable card for 10-foot shelves and grids.
///
/// Scales to `1.04` when focused, paints a crisp accent border and glow,
/// scrolls into view automatically, and activates on D-pad Select / Enter /
/// Space / Gamepad A.
class TvFocusableCard extends StatelessWidget {
  const TvFocusableCard({
    super.key,
    required this.child,
    this.onTap,
    this.onFocusChange,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.selected = false,
    this.width,
    this.height,
    this.padding = const EdgeInsets.all(AppTokens.spaceMd),
    this.borderRadius = AppTokens.radiusXl,
    this.backgroundColor,
    this.accentColor,
    this.focusedScale = 1.04,
  });

  final Widget child;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final bool selected;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? accentColor;
  final double focusedScale;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = accentColor ?? c.accent;

    return _TvFocusableBase(
      focusedScale: focusedScale,
      ensureVisibleAlignment: 0.5,
      enabled: enabled,
      autofocus: autofocus,
      focusNode: focusNode,
      onTap: onTap,
      onFocusChange: onFocusChange,
      builder: (context, focused) {
        final bg = backgroundColor ?? (focused ? c.elevated : c.card);
        return AnimatedContainer(
          width: width,
          height: height,
          duration: AppTokens.uiMotion,
          curve: Curves.easeOutCubic,
          padding: padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: focused
                  ? accent
                  : (selected ? accent.withValues(alpha: 0.55) : c.line),
              width: focused ? 2.5 : 1.0,
            ),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.35),
                      blurRadius: 20,
                      spreadRadius: 1,
                    ),
                  ]
                : const [],
          ),
          child: child,
        );
      },
    );
  }
}

/// D-pad focusable list row for tracks, playlists, and settings items.
class TvFocusableTile extends StatelessWidget {
  const TvFocusableTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.onFocusChange,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.selected = false,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppTokens.spaceLg,
      vertical: AppTokens.spaceMd,
    ),
    this.borderRadius = AppTokens.radiusLg,
    this.accentColor,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final bool selected;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = accentColor ?? c.accent;

    return _TvFocusableBase(
      focusedScale: 1.015,
      ensureVisibleAlignment: 0.5,
      enabled: enabled,
      autofocus: autofocus,
      focusNode: focusNode,
      onTap: onTap,
      onFocusChange: onFocusChange,
      builder: (context, focused) {
        final bg = focused
            ? c.elevated
            : (selected ? accent.withValues(alpha: 0.14) : c.card.withValues(alpha: 0.65));
        return AnimatedContainer(
          duration: AppTokens.uiMotion,
          curve: Curves.easeOutCubic,
          padding: padding,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: focused
                  ? accent
                  : (selected ? accent.withValues(alpha: 0.5) : c.line.withValues(alpha: 0.65)),
              width: focused ? 2.5 : 1.0,
            ),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.3),
                      blurRadius: 16,
                    ),
                  ]
                : const [],
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppTokens.spaceMd),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: focused || selected ? FontWeight.w700 : FontWeight.w600,
                        color: selected && !focused ? accent : c.text,
                      ),
                      child: title,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      DefaultTextStyle.merge(
                        style: TextStyle(
                          fontSize: 13.5,
                          color: c.dim,
                        ),
                        child: subtitle!,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppTokens.spaceMd),
                trailing!,
              ],
            ],
          ),
        );
      },
    );
  }
}

/// D-pad focusable icon or pill button for transport and rail controls.
class TvFocusableButton extends StatelessWidget {
  const TvFocusableButton({
    super.key,
    required this.icon,
    this.label,
    this.onPressed,
    this.onFocusChange,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.selected = false,
    this.isPrimary = false,
    this.circular = false,
    this.iconSize = 22,
    this.size,
    this.padding,
    this.accentColor,
    this.tooltip,
  });

  final IconData icon;
  final String? label;
  final VoidCallback? onPressed;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final bool selected;
  final bool isPrimary;
  final bool circular;
  final double iconSize;
  final double? size;
  final EdgeInsetsGeometry? padding;
  final Color? accentColor;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = accentColor ?? c.accent;
    final isPill = label != null && label!.isNotEmpty;
    final resolvedRadius = circular && !isPill ? 999.0 : 999.0;

    final button = _TvFocusableBase(
      focusedScale: 1.06,
      ensureVisibleAlignment: 0.5,
      enabled: enabled && onPressed != null,
      autofocus: autofocus,
      focusNode: focusNode,
      onTap: onPressed,
      onFocusChange: onFocusChange,
      builder: (context, focused) {
        final Color bg;
        final Color fg;
        if (isPrimary) {
          bg = focused ? accent : accent.withValues(alpha: 0.9);
          fg = AppAccent.onAccentFor(accent);
        } else if (selected) {
          bg = focused ? accent : accent.withValues(alpha: 0.16);
          fg = focused ? AppAccent.onAccentFor(accent) : accent;
        } else {
          bg = focused
              ? c.elevated
              : c.card.withValues(alpha: 0.78);
          fg = enabled ? c.text : c.faint;
        }

        final borderColor = focused
            ? ((isPrimary || selected) ? c.text : accent)
            : (selected ? accent.withValues(alpha: 0.65) : c.line.withValues(alpha: 0.75));

        final content = isPill
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: iconSize, color: fg),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: focused || selected || isPrimary
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              )
            : Icon(icon, size: iconSize, color: fg);

        return AnimatedContainer(
          duration: AppTokens.uiMotion,
          curve: Curves.easeOutCubic,
          width: isPill ? null : (size ?? 52),
          height: isPill ? size : (size ?? 52),
          padding: padding ??
              (isPill
                  ? const EdgeInsets.symmetric(horizontal: 18, vertical: 12)
                  : EdgeInsets.zero),
          alignment: isPill ? null : Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(resolvedRadius),
            border: Border.all(
              color: borderColor,
              width: focused ? 2.5 : 1.0,
            ),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.42),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ]
                : const [],
          ),
          child: content,
        );
      },
    );

    return Tooltip(message: tooltip ?? '', child: button);
  }
}

/// Wraps a subtree to handle hardware TV remote media keys and forward them
/// directly to [PlaybackController].
class TvMediaKeyShortcuts extends ConsumerWidget {
  const TvMediaKeyShortcuts({
    super.key,
    required this.child,
    this.onMediaKey,
  });

  final Widget child;
  final VoidCallback? onMediaKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final ctrl = ref.read(playbackControllerProvider);
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.mediaPlayPause) {
          onMediaKey?.call();
          unawaited(ctrl.togglePlayPause());
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.mediaPlay) {
          onMediaKey?.call();
          unawaited(ctrl.handleExternalMediaPlay());
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.mediaPause) {
          onMediaKey?.call();
          unawaited(ctrl.pause());
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.mediaTrackNext) {
          onMediaKey?.call();
          unawaited(ctrl.next());
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.mediaTrackPrevious) {
          onMediaKey?.call();
          unawaited(ctrl.previous());
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.mediaStop) {
          onMediaKey?.call();
          unawaited(ctrl.pause());
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}
