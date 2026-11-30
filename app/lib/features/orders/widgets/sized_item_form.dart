import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/price_catalog.dart';
import '../../../core/models/quote.dart';
import '../../../core/utils/currency.dart';
import '../../../core/theme/app_spacing.dart';

/// An item typed in by name and size: what a client gives for their own
/// items, and what a driver measures at the door.
typedef SizedEntry = ({String label, int lengthCm, int widthCm, int heightCm});

/// The text fields behind [SizedItemFields]. Owned (and disposed) by the
/// screen or dialog that shows them.
class SizedItemControllers {
  SizedItemControllers({
    String label = '',
    (int, int, int)? sides,
  })  : name = TextEditingController(text: label),
        length = TextEditingController(text: _text(sides?.$1)),
        width = TextEditingController(text: _text(sides?.$2)),
        height = TextEditingController(text: _text(sides?.$3));

  final TextEditingController name;
  final TextEditingController length;
  final TextEditingController width;
  final TextEditingController height;

  static String _text(int? cm) => cm == null ? '' : '$cm';

  /// The three sides, once each is a whole number of cm within limits.
  (int, int, int)? get sides {
    final values = [length, width, height]
        .map((c) => int.tryParse(c.text.trim()))
        .toList();
    if (values.any((v) => v == null || !CustomItem.validSide(v))) return null;
    return (values[0]!, values[1]!, values[2]!);
  }

  /// The item typed in, or null until it has a name and three valid sides.
  SizedEntry? get entry {
    final s = sides;
    final label = CustomItem.cleanLabel(name.text);
    if (s == null || label.isEmpty) return null;
    return (label: label, lengthCm: s.$1, widthCm: s.$2, heightCm: s.$3);
  }

  void clear() {
    for (final c in [name, length, width, height]) {
      c.clear();
    }
  }

  void dispose() {
    for (final c in [name, length, width, height]) {
      c.dispose();
    }
  }
}

/// Name (optional) and length × width × height in cm, with the volume and
/// monthly price at [rate] worked out as they type.
class SizedItemFields extends StatelessWidget {
  const SizedItemFields({
    super.key,
    required this.controllers,
    required this.rate,
    this.showName = true,
    this.onChanged,
  });

  final SizedItemControllers controllers;
  final MeasuredItemPrice rate;
  final bool showName;

  /// Called on every keystroke, so the parent can rebuild.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final sides = controllers.sides;
    final volume =
        sides == null ? null : MeasuredItemPrice.volumeM3(sides.$1, sides.$2, sides.$3);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showName) ...[
          TextField(
            controller: controllers.name,
            maxLength: CustomItem.maxLabelLength,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => onChanged?.call(),
            decoration: const InputDecoration(
              labelText: 'What is it?',
              hintText: 'e.g. Piano, garden bench',
              counterText: '',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        Row(
          children: [
            for (final (label, controller) in [
              ('Length', controllers.length),
              ('Width', controllers.width),
              ('Height', controllers.height),
            ]) ...[
              Expanded(
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  onChanged: (_) => onChanged?.call(),
                  decoration: InputDecoration(
                    labelText: label,
                    suffixText: 'cm',
                  ),
                ),
              ),
              if (controller != controllers.height)
                const SizedBox(width: AppSpacing.sm),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          volume == null
              ? 'Measure the longest, widest and tallest points '
                    '(1–${CustomItem.maxSideCm} cm).'
              : '${volume.toStringAsFixed(2)} m³ · '
                    '${formatZarMonthly(rate.monthlyFor(volume))}',
          style: volume == null
              ? tt.bodySmall
              : tt.titleSmall,
        ),
      ],
    );
  }
}
