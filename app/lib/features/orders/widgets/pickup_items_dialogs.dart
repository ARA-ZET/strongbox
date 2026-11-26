import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/models/job.dart';
import '../../../core/models/price_catalog.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/providers/price_catalog_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/currency.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/dialog_actions.dart';
import '../../../repositories/booking_repository.dart';
import '../providers/pickup_amend_providers.dart';

String _message(Object error) => error is AppException
    ? error.message
    : 'Could not update the pickup. Try again.';

/// Adds boxes and items to a pickup before the client signs for it. The
/// driver (and ops) can also add something that is not on the list, priced
/// by the size they measure. Returns true when items were added.
class AddPickupItemsDialog extends ConsumerStatefulWidget {
  const AddPickupItemsDialog({
    super.key,
    required this.job,
    required this.editor,
  });

  final Job job;
  final PickupEditor editor;

  static Future<bool> show(
    BuildContext context, {
    required Job job,
    required PickupEditor editor,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (_) => AddPickupItemsDialog(job: job, editor: editor),
      ) ??
      false;

  @override
  ConsumerState<AddPickupItemsDialog> createState() =>
      _AddPickupItemsDialogState();
}

class _AddPickupItemsDialogState extends ConsumerState<AddPickupItemsDialog> {
  final _boxes = <String, int>{};
  final _loose = <String, int>{};
  final _measured = <MeasuredItem>[];
  final _name = TextEditingController();
  final _length = TextEditingController();
  final _width = TextEditingController();
  final _height = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _length, _width, _height]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The item being typed in, once it has a name and three valid sides.
  MeasuredItem? get _draft {
    final sides = [
      _length,
      _width,
      _height,
    ].map((c) => int.tryParse(c.text.trim())).toList();
    if (_name.text.trim().isEmpty ||
        sides.any((s) => s == null || s < 1 || s > 500)) {
      return null;
    }
    return (
      label: _name.text.trim(),
      lengthCm: sides[0]!,
      widthCm: sides[1]!,
      heightCm: sides[2]!,
    );
  }

  int _priceOf(MeasuredItem item, MeasuredItemPrice rate) => rate.monthlyFor(
    MeasuredItemPrice.volumeM3(item.lengthCm, item.widthCm, item.heightCm),
  );

  void _addMeasured() {
    final draft = _draft;
    if (draft == null) return;
    setState(() {
      _measured.add(draft);
      for (final c in [_name, _length, _width, _height]) {
        c.clear();
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await ref
          .read(pickupAmendmentsProvider.notifier)
          .add(widget.job, boxes: _boxes, loose: _loose, measured: _measured);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Pickup updated — ${result.unitCount} items, '
            '${formatZarMonthly(result.monthlyZar)}',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(_message(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(priceCatalogProvider);
    final canMeasure =
        widget.editor != PickupEditor.client && catalog.offersMeasured;
    final rate = catalog.measuredItem;

    var count = _measured.length;
    var monthly = _measured.fold<int>(0, (sum, m) => sum + _priceOf(m, rate));
    for (final entry in _boxes.entries) {
      count += entry.value;
      monthly += entry.value * (catalog.box(entry.key)?.monthlyZar ?? 0);
    }
    for (final entry in _loose.entries) {
      count += entry.value;
      monthly += entry.value * (catalog.looseItem(entry.key)?.monthlyZar ?? 0);
    }
    final draft = _draft;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
      // Narrower margins than the default, so it fits a small phone.
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      title: const Text('Add items to this pickup'),
      // The buttons sit under the list, inside the content: a dialog's own
      // `actions` slot is too narrow for them on a phone.
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: _list(
                  context,
                  catalog,
                  canMeasure,
                  rate,
                  draft,
                  count,
                  monthly,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            DialogActions(
              saveLabel: 'Add',
              saving: _saving,
              onSave: count == 0 ? null : _save,
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(
    BuildContext context,
    PriceCatalog catalog,
    bool canMeasure,
    MeasuredItemPrice rate,
    MeasuredItem? draft,
    int count,
    int monthly,
  ) {
    final tt = Theme.of(context).textTheme;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
      child: Text(text, style: tt.titleSmall),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.editor == PickupEditor.client
              ? 'Each item gets its own label to print. You confirm '
                    'the final list when you sign at pickup.'
              : 'Added items count as collected. The client agrees '
                    'the final list and price when they sign.',
          style: tt.bodySmall,
        ),
        heading('Boxes'),
        for (final box in catalog.activeBoxes)
          _CounterRow(
            label: box.label,
            price: formatZarMonthly(box.monthlyZar),
            count: _boxes[box.id] ?? 0,
            onChanged: (n) => setState(
              () => n == 0 ? _boxes.remove(box.id) : _boxes[box.id] = n,
            ),
          ),
        heading('Loose items'),
        for (final item in catalog.activeLooseItems)
          _CounterRow(
            label: item.name,
            price: formatZarMonthly(item.monthlyZar),
            count: _loose[item.id] ?? 0,
            onChanged: (n) => setState(
              () => n == 0 ? _loose.remove(item.id) : _loose[item.id] = n,
            ),
          ),
        if (canMeasure) ...[
          heading('Not on the list? Measure it'),
          Text(
            '${formatZar(rate.perM3Zar)} per m³ a month, minimum '
            '${formatZar(rate.minMonthlyZar)} an item.',
            style: tt.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final (i, item) in _measured.indexed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(item.label),
              subtitle: Text(
                '${item.lengthCm} × ${item.widthCm} × '
                '${item.heightCm} cm · '
                '${formatZarMonthly(_priceOf(item, rate))}',
              ),
              trailing: IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => _measured.removeAt(i)),
              ),
            ),
          TextField(
            controller: _name,
            maxLength: 60,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'What is it?',
              hintText: 'e.g. Garden bench',
              counterText: '',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (final (label, controller) in [
                ('Length cm', _length),
                ('Width cm', _width),
                ('Height cm', _height),
              ]) ...[
                Expanded(
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(labelText: label),
                  ),
                ),
                if (controller != _height) const SizedBox(width: AppSpacing.sm),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  draft == null
                      ? 'Enter a name and three sides (1–500 cm).'
                      : '${MeasuredItemPrice.volumeM3(draft.lengthCm, draft.widthCm, draft.heightCm).toStringAsFixed(2)} m³ · '
                            '${formatZarMonthly(_priceOf(draft, rate))}',
                  style: tt.bodySmall,
                ),
              ),
              TextButton.icon(
                onPressed: draft == null || _measured.length >= 20
                    ? null
                    : _addMeasured,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add item'),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          count == 0
              ? 'Nothing added yet.'
              : 'Adding $count ${count == 1 ? 'item' : 'items'} · '
                    '+${formatZarMonthly(monthly)}',
          style: tt.titleSmall,
        ),
      ],
    );
  }
}

class _CounterRow extends StatelessWidget {
  const _CounterRow({
    required this.label,
    required this.price,
    required this.count,
    required this.onChanged,
  });

  final String label;
  final String price;
  final int count;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: tt.bodyMedium),
              Text(price, style: tt.bodySmall),
            ],
          ),
        ),
        IconButton(
          tooltip: 'One less',
          onPressed: count == 0 ? null : () => onChanged(count - 1),
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$count',
            textAlign: TextAlign.center,
            style: tt.titleSmall,
          ),
        ),
        IconButton(
          tooltip: 'One more',
          onPressed: count >= 99 ? null : () => onChanged(count + 1),
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}

/// Lets the user pick a different box size or listed item for [unit], at
/// that size's list price. Returns true when it was changed.
Future<bool> changePickupItemSize(
  BuildContext context,
  WidgetRef ref, {
  required Job job,
  required StorageUnit unit,
}) async {
  final catalog = ref.read(priceCatalogProvider);
  final messenger = ScaffoldMessenger.of(context);
  final isBox = catalog.box(unit.priceKey) != null;
  final options = <(String, String, int)>[
    if (isBox)
      for (final b in catalog.activeBoxes) (b.id, b.label, b.monthlyZar)
    else
      for (final i in catalog.activeLooseItems) (i.id, i.name, i.monthlyZar),
  ];
  final chosen = await showDialog<String>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
      title: Text(isBox ? 'Change box size' : 'Change item'),
      children: [
        for (final (id, label, monthly) in options)
          SimpleDialogOption(
            onPressed: id == unit.priceKey
                ? null
                : () => Navigator.of(dialogContext).pop(id),
            child: Row(
              children: [
                Expanded(child: Text(label)),
                Text(
                  id == unit.priceKey ? 'Current' : formatZarMonthly(monthly),
                ),
              ],
            ),
          ),
      ],
    ),
  );
  if (chosen == null) return false;
  try {
    final result = await ref
        .read(pickupAmendmentsProvider.notifier)
        .resize(job, unit.id, chosen);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Updated — pickup is now '
          '${formatZarMonthly(result.monthlyZar)}',
        ),
      ),
    );
    return true;
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(_message(error))));
    return false;
  }
}

/// Takes [unit] off the pickup after confirming. Returns true when removed.
Future<bool> removePickupItem(
  BuildContext context,
  WidgetRef ref, {
  required Job job,
  required StorageUnit unit,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await showConfirmDialog(
    context,
    title: 'Remove ${unit.label.isEmpty ? 'this item' : unit.label}?',
    message: "It comes off this pickup and won't be stored or charged for.",
    confirmLabel: 'Remove',
    cancelLabel: 'Keep',
    isDestructive: true,
  );
  if (!confirmed) return false;
  try {
    await ref.read(pickupAmendmentsProvider.notifier).remove(job, unit.id);
    messenger.showSnackBar(const SnackBar(content: Text('Item removed')));
    return true;
  } catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(_message(error))));
    return false;
  }
}
