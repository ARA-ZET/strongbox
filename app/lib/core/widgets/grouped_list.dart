import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadow.dart';
import '../theme/app_spacing.dart';

/// A settings-style group, the way phone settings screens lay out: a small
/// caption, then rows in one rounded card with hairlines between them.
class GroupedSection extends StatelessWidget {
  const GroupedSection({
    super.key,
    this.title,
    this.footer,
    required this.children,
  });

  /// Caption above the card (shown in small caps).
  final String? title;

  /// Hint under the card.
  final String? footer;

  /// Usually [GroupedTile]s; any widget works (e.g. a padded form).
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
              child: Text(
                title!.toUpperCase(),
                style: tt.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.md,
              boxShadow: AppShadow.card,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, child) in children.indexed) ...[
                    if (index > 0)
                      Divider(
                        height: 0.5,
                        thickness: 0.5,
                        indent: child is GroupedTile && child.icon != null
                            ? 60
                            : AppSpacing.md,
                      ),
                    child,
                  ],
                ],
              ),
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
              child: Text(footer!, style: tt.bodySmall),
            ),
        ],
      ),
    );
  }
}

/// One row in a [GroupedSection]: icon well, title, optional subtitle and
/// trailing widget; a chevron when it opens something.
class GroupedTile extends StatelessWidget {
  const GroupedTile({
    super.key,
    required this.title,
    this.icon,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.showChevron,
  });

  final String title;
  final IconData? icon;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Red title and icon (sign out, close account).
  final bool destructive;

  /// Defaults to true when [onTap] is set and not [destructive].
  final bool? showChevron;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final enabled = onTap != null || trailing != null;
    final fg = destructive
        ? AppColors.statusError
        : enabled
            ? AppColors.textPrimary
            : AppColors.textHint;
    final chevron = showChevron ?? (onTap != null && !destructive);

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: destructive
                        ? AppColors.statusErrorBg
                        : AppColors.skyTint,
                    borderRadius: const BorderRadius.all(Radius.circular(8)),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: destructive
                        ? AppColors.statusError
                        : AppColors.accentDeep,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm + 6),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: tt.bodyLarge?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    if (subtitle != null)
                      Text(subtitle!, style: tt.bodySmall),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.sm),
                trailing!,
              ],
              if (chevron)
                const Padding(
                  padding: EdgeInsets.only(left: AppSpacing.xs),
                  child: Icon(Icons.chevron_right,
                      color: AppColors.textHint, size: 22),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
