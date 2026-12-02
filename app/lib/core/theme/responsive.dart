import 'package:flutter/material.dart';

import 'app_spacing.dart';
import 'app_theme.dart';

/// Phone-vs-larger decisions that don't belong in a `LayoutBuilder`:
/// type scale, card padding. Layout switches (sidebar vs bottom nav, one vs
/// two columns) still use the 900px `LayoutBuilder` breakpoint.
extension ResponsiveContext on BuildContext {
  /// True on phone widths (< [AppTheme.compactBreakpoint]).
  bool get isCompact =>
      MediaQuery.sizeOf(this).width < AppTheme.compactBreakpoint;

  /// Inner padding for cards and panels: 16 on phones, 24 otherwise.
  double get cardPadding => isCompact ? AppSpacing.md : AppSpacing.lg;

  /// The theme's button height: 44 on phones, 48 otherwise. For buttons
  /// that set their own size (a width, or a `SizedBox` around them).
  double get buttonHeight => isCompact
      ? AppTheme.buttonHeightCompact
      : AppTheme.buttonHeightRegular;
}

/// Applies [AppTheme.compact] on phone-width screens. Sits in
/// `MaterialApp.builder`, above the navigator, so every route and dialog
/// picks the scale for the current width (and switches on rotation).
class ResponsiveTheme extends StatelessWidget {
  const ResponsiveTheme({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Always a Theme (never a bare child): changing the tree shape when the
    // width crosses the breakpoint would rebuild the navigator and lose state.
    return Theme(
      data: context.isCompact ? AppTheme.compact : AppTheme.light,
      child: child,
    );
  }
}
