import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Horizontal stepper. Completed steps: accent filled circle with checkmark.
/// Active step: accent outlined circle with number. Future steps: grey.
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
                const SizedBox(height: AppSpacing.sm - 2),
                Text(
                  steps[i],
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight:
                        i == currentStep ? FontWeight.w600 : FontWeight.w400,
                    color: i <= currentStep
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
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
        color: completed ? AppColors.accent : Colors.transparent,
        border: Border.all(
          color: completed || active ? AppColors.accentDeep : AppColors.border,
          width: 2,
        ),
      ),
      child: Center(
        child: completed
            ? const Icon(Icons.check, size: 18, color: AppColors.onAccent)
            : Text(
                '${index + 1}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: active
                          ? AppColors.accentDeep
                          : AppColors.textSecondary,
                    ),
              ),
      ),
    );
  }
}
