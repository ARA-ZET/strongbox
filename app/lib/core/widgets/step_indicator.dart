import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/app_spacing.dart';

/// Horizontal stepper. Done: deep-blue circle with a tick. Current: solid
/// accent circle with its number and a halo, label bold. Upcoming: outlined
/// grey circle, hint-grey label — three states that never look alike.
class StepIndicator extends StatelessWidget {
  const StepIndicator({
    super.key,
    required this.steps,
    required this.currentStep,
  });

  final List<String> steps;

  /// Zero-based index of the active step.
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    // Equal columns, so the steps sit evenly whatever their labels; each
    // column draws the halves of the connectors either side of its circle,
    // so the line runs through the circles' centres and labels centre
    // under them.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Connector(
                        visible: i > 0,
                        done: i <= currentStep,
                        gapAtEnd: true,
                      ),
                    ),
                    _StepCircle(index: i, currentStep: currentStep),
                    Expanded(
                      child: _Connector(
                        visible: i < steps.length - 1,
                        done: i < currentStep,
                        gapAtEnd: false,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  steps[i],
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall
                      ?.weight(i == currentStep
                          ? FontWeight.w700
                          : i < currentStep
                              ? FontWeight.w500
                              : FontWeight.w400)
                      .copyWith(
                    color: i == currentStep
                        ? AppColors.textPrimary
                        : i < currentStep
                            ? AppColors.textSecondary
                            : AppColors.textHint,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Half of the line between two steps; [visible] is false outside the ends.
/// The gap is on the circle's side only, so two halves meet as one line.
class _Connector extends StatelessWidget {
  const _Connector({
    required this.visible,
    required this.done,
    required this.gapAtEnd,
  });

  final bool visible;
  final bool done;

  /// True for the half left of a circle (gap at its right end).
  final bool gapAtEnd;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 2,
      margin: gapAtEnd
          ? const EdgeInsets.only(right: AppSpacing.xs)
          : const EdgeInsets.only(left: AppSpacing.xs),
      color: !visible
          ? Colors.transparent
          : done
              ? AppColors.accentDeep
              : AppColors.border,
    );
  }
}

class _StepCircle extends StatelessWidget {
  const _StepCircle({required this.index, required this.currentStep});

  final int index;
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final completed = index < currentStep;
    final active = index == currentStep;

    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: completed
            ? AppColors.accentDeep
            : active
                ? AppColors.accent
                : AppColors.surface,
        border: completed || active
            ? null
            : Border.all(color: AppColors.border, width: 2),
        // A halo marks the step you're on.
        boxShadow: active
            ? const [BoxShadow(color: AppColors.skyTint, spreadRadius: 4)]
            : null,
      ),
      child: Center(
        child: completed
            ? const Icon(Icons.check, size: 18, color: AppColors.onAccent)
            : Text(
                '${index + 1}',
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.weight(FontWeight.w700)
                    .copyWith(
                      color:
                          active ? AppColors.onAccent : AppColors.textHint,
                    ),
              ),
      ),
    );
  }
}
