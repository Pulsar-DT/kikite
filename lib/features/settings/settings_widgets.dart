import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/tokens.dart';

/// Ambient layout scope so settings rows and embedded sections adapt cleanly
/// between Desktop two-pane (`width >= 840`) and Mobile flat list (`width < 840`).
class SettingsLayoutScope extends InheritedWidget {
  const SettingsLayoutScope({
    super.key,
    required this.isDesktop,
    required super.child,
  });

  final bool isDesktop;

  static bool isDesktopOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SettingsLayoutScope>();
    if (scope != null) return scope.isDesktop;
    return MediaQuery.sizeOf(context).width >= 840;
  }

  static double rowHorizontalPadding(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SettingsLayoutScope>();
    // In desktop two-pane mode, the right pane itself provides generous 36-48px padding.
    // In mobile or standalone mode, rows provide 16px edge-to-edge padding.
    return (scope != null && scope.isDesktop) ? 0.0 : AppTokens.spaceMd;
  }

  @override
  bool updateShouldNotify(SettingsLayoutScope oldWidget) =>
      isDesktop != oldWidget.isDesktop;
}

/// Hairline separator used between editorial settings rows.
class SettingsHairline extends StatelessWidget {
  const SettingsHairline({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Divider(
      height: 1,
      thickness: 1,
      indent: indent,
      color: c.line.withValues(alpha: 0.65),
    );
  }
}

/// Renders a flat list of settings rows separated by 1px hairlines (no rounded cards).
class SettingsEditorialList extends StatelessWidget {
  const SettingsEditorialList({
    super.key,
    required this.children,
    this.subheading,
    this.topPadding = 0,
  });

  final List<Widget> children;
  final String? subheading;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final visible = children;
    if (visible.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (subheading != null) ...[
          SizedBox(height: topPadding > 0 ? topPadding : 24),
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 8),
            child: Text(
              subheading!.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: c.dim,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.05,
              ),
            ),
          ),
          SettingsHairline(indent: hPad),
        ],
        for (var i = 0; i < visible.length; i++) ...[
          if (i > 0) SettingsHairline(indent: hPad),
          visible[i],
        ],
      ],
    );
  }
}

/// Desktop right-pane category header (title + subtle 1-line description + hairline).
class SettingsCategoryHeader extends StatelessWidget {
  const SettingsCategoryHeader({
    super.key,
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: c.text,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: TextStyle(color: c.dim, fontSize: 13),
        ),
        const SizedBox(height: 16),
        Divider(height: 1, thickness: 1, color: c.line),
      ],
    );
  }
}

/// Mobile edge-to-edge uppercase section header + hairline.
class SettingsMobileSectionHeader extends StatelessWidget {
  const SettingsMobileSectionHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.spaceMd,
            24,
            AppTokens.spaceMd,
            8,
          ),
          child: Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: c.dim,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
        ),
        Divider(height: 1, thickness: 1, color: c.line),
      ],
    );
  }
}

/// Flat editorial switch row with min 48px touch target.
class SettingsToggleRow extends StatelessWidget {
  const SettingsToggleRow({
    super.key,
    this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    required this.value,
    required this.onChanged,
  });

  final IconData? icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final enabled = onChanged != null;

    return InkWell(
      onTap: enabled ? () => onChanged!(!value) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 18,
                  color: iconColor ?? (enabled ? c.dim : c.faint),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: enabled ? c.text : c.dim,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          color: subtitleColor ?? c.dim,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// Flat editorial navigation/action row with min 48px touch target.
class SettingsActionRow extends StatelessWidget {
  const SettingsActionRow({
    super.key,
    this.icon,
    this.iconColor,
    this.leading,
    required this.title,
    this.titleColor,
    this.subtitle,
    this.subtitleColor,
    this.trailing,
    this.showChevron = true,
    this.onTap,
  });

  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final String title;
  final Color? titleColor;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? trailing;
  final bool showChevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 12),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 14),
              ] else if (icon != null) ...[
                Icon(icon, size: 18, color: iconColor ?? c.dim),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: titleColor ?? c.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          color: subtitleColor ?? c.dim,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 16),
                trailing!,
              ] else if (onTap != null && showChevron) ...[
                const SizedBox(width: 12),
                Icon(LucideIcons.chevronRight, size: 16, color: c.faint),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Editorial control row: 2-column horizontal on desktop/wide (label + description
/// left, control right) and stacked vertically on mobile/compact.
class SettingsControlRow extends StatelessWidget {
  const SettingsControlRow({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleColor,
    this.trailingMeta,
    required this.control,
    this.desktopControlWidth = 280,
    this.alwaysStacked = false,
  });

  final String title;
  final String? subtitle;
  final Color? subtitleColor;
  final Widget? trailingMeta;
  final Widget control;
  final double desktopControlWidth;
  final bool alwaysStacked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final isDesktop = SettingsLayoutScope.isDesktopOf(context);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final twoCol =
              !alwaysStacked && isDesktop && constraints.maxWidth >= 560;
          if (!twoCol) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: c.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    ?trailingMeta,
                  ],
                ),
                const SizedBox(height: 8),
                control,
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: subtitleColor ?? c.dim,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              color: c.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (trailingMeta != null) ...[
                          const SizedBox(width: 10),
                          trailingMeta!,
                        ],
                      ],
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          color: subtitleColor ?? c.dim,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 28),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: desktopControlWidth),
                child: SizedBox(width: desktopControlWidth, child: control),
              ),
            ],
          );
        },
      ),
    );
  }
}
