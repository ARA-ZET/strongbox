import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Stat / KPI cards in rows of [columns], each row as tall as its tallest
/// card and every card stretched to that height.
///
/// Use instead of `GridView.count(childAspectRatio: …)`: a fixed aspect ratio
/// ties card height to screen width, so cards clip on narrow phones and at
/// larger text sizes. Here the content sets the height.
class StatGrid extends StatelessWidget {
  const StatGrid({
    super.key,
    required this.children,
    this.columns = 2,
    this.spacing = AppSpacing.md,
  });

  final List<Widget> children;

  /// Cards per row; a short last row keeps the same column widths.
  final int columns;

  /// Gap between cards, both ways.
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var start = 0; start < children.length; start += columns) {
      if (rows.isNotEmpty) rows.add(SizedBox(height: spacing));
      rows.add(IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var col = 0; col < columns; col++) ...[
              if (col > 0) SizedBox(width: spacing),
              Expanded(
                child: start + col < children.length
                    ? children[start + col]
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
