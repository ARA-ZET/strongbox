import 'package:flutter/material.dart';
import 'package:signature/signature.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadow.dart';
import '../theme/app_spacing.dart';

/// A new pad controller in the app's ink: navy on white, exported on white.
SignatureController signatureController() => SignatureController(
      penStrokeWidth: 3,
      penColor: AppColors.navy,
      exportBackgroundColor: AppColors.surface,
    );

/// A titled signature box with Clear and a "Sign here" hint until the first
/// stroke. The [controller] belongs to the caller (see
/// [signatureController]); export it with `toPngBytes()`.
class SignaturePad extends StatefulWidget {
  const SignaturePad({
    super.key,
    required this.controller,
    required this.title,
    this.height = 200,
  });

  final SignatureController controller;
  final String title;
  final double height;

  @override
  State<SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<SignaturePad> {
  @override
  void initState() {
    super.initState();
    // Rebuild so the hint clears on the first stroke.
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(SignaturePad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: AppColors.surfaceContainer,
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.md, AppSpacing.xs, AppSpacing.xs, AppSpacing.xs),
            child: Row(
              children: [
                Expanded(child: Text(widget.title, style: tt.titleMedium)),
                TextButton.icon(
                  onPressed: widget.controller.isEmpty
                      ? null
                      : widget.controller.clear,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Clear'),
                ),
              ],
            ),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              Signature(
                controller: widget.controller,
                height: widget.height,
                backgroundColor: AppColors.surface,
              ),
              if (widget.controller.isEmpty)
                IgnorePointer(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.edit_outlined,
                          color: AppColors.border, size: 28),
                      const SizedBox(height: AppSpacing.sm),
                      Text('Sign here',
                          style:
                              tt.bodyMedium?.copyWith(color: AppColors.border)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
