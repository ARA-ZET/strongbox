import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadow.dart';

/// A native-style segmented control: a tinted track with a white thumb that
/// slides to the selected segment. Use it to switch between views of one
/// list (Today / Upcoming, Active / Past) — not for navigation.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  /// Value → label, in display order.
  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  static const double _height = 40;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final index = segments.indexWhere((s) => s.$1 == selected);

    return Container(
      height: _height,
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: AppRadius.md,
      ),
      child: LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth / segments.length;
        return Stack(
          children: [
            if (index >= 0)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: width * index,
                top: 0,
                bottom: 0,
                width: width,
                child: Container(
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.all(Radius.circular(9)),
                    boxShadow: AppShadow.card,
                  ),
                ),
              ),
            Row(
              children: [
                for (final (value, label) in segments)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: value == selected,
                      child: InkWell(
                        borderRadius:
                            const BorderRadius.all(Radius.circular(9)),
                        onTap: value == selected
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                onChanged(value);
                              },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 160),
                            style: tt.labelLarge!.copyWith(
                              color: value == selected
                                  ? AppColors.navyDeep
                                  : AppColors.textSecondary,
                              fontWeight: value == selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      }),
    );
  }
}
