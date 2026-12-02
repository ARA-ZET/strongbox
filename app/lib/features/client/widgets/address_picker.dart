import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/client.dart';
import '../../../core/models/value_objects.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../providers/client_providers.dart';

/// The address chosen in an [AddressPicker]: a saved one, or a new one the
/// client may want saved under [label].
class AddressChoice {
  const AddressChoice({
    required this.address,
    this.isNew = false,
    this.save = false,
    this.label = '',
  });

  final Address address;
  final bool isNew;

  /// Save the new address to the client's addresses after booking.
  final bool save;
  final String label;

  bool get isComplete => address.isComplete;

  /// The address to save, if the client asked for it.
  SavedAddress? get toSave => isNew && save && isComplete
      ? SavedAddress(
          id: AccountActions.newAddressId(),
          label: label,
          address: address,
        )
      : null;
}

/// Names offered for a new address.
const addressLabels = ['Home', 'Work', 'Other'];

/// Pick where: one of the client's saved addresses (the default first) or
/// a new one, with "Save this address" ticked. Used by pickup booking and
/// delivery requests. Reports every change through [onChanged].
class AddressPicker extends ConsumerStatefulWidget {
  const AddressPicker({super.key, required this.onChanged, this.initial});

  final ValueChanged<AddressChoice> onChanged;

  /// The address chosen before (e.g. going back a step): selected again,
  /// or filled in as a new one if it isn't saved.
  final Address? initial;

  @override
  ConsumerState<AddressPicker> createState() => _AddressPickerState();
}

class _AddressPickerState extends ConsumerState<AddressPicker> {
  static const _newId = '';

  /// The saved address chosen, or [_newId] for a new one. Null until the
  /// client record has loaded.
  String? _selected;
  late final _line1 = TextEditingController();
  late final _line2 = TextEditingController();
  late final _city = TextEditingController();
  late final _postCode = TextEditingController();
  bool _save = true;
  String _label = addressLabels.first;

  @override
  void dispose() {
    for (final c in [_line1, _line2, _city, _postCode]) {
      c.dispose();
    }
    super.dispose();
  }

  /// First build with the client loaded: choose the earlier address, else
  /// the default, else a new one.
  void _start(List<SavedAddress> saved) {
    final initial = widget.initial;
    final match = initial == null || !initial.isComplete
        ? null
        : saved.where((s) => s.address.samePlace(initial)).firstOrNull;
    if (match != null) {
      _selected = match.id;
    } else if (initial != null && initial.isComplete) {
      _selected = _newId;
      _line1.text = initial.line1;
      _line2.text = initial.line2 ?? '';
      _city.text = initial.city;
      _postCode.text = initial.postCode;
    } else {
      _selected = saved.isEmpty ? _newId : saved.first.id;
    }
    // A label that isn't taken yet.
    final taken = saved.map((s) => s.label).toSet();
    _label = addressLabels.firstWhere(
      (l) => !taken.contains(l),
      orElse: () => addressLabels.last,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _report(saved));
  }

  void _report(List<SavedAddress> saved) {
    if (!mounted) return;
    if (_selected == _newId) {
      final line2 = _line2.text.trim();
      widget.onChanged(
        AddressChoice(
          address: Address(
            line1: _line1.text.trim(),
            line2: line2.isEmpty ? null : line2,
            city: _city.text.trim(),
            postCode: _postCode.text.trim(),
          ),
          isNew: true,
          save: _save && saved.length < SavedAddressX.max,
          label: _label,
        ),
      );
    } else {
      final chosen = saved.where((s) => s.id == _selected).firstOrNull;
      widget.onChanged(
        AddressChoice(address: chosen?.address ?? const Address()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientValue = ref.watch(currentClientProvider);
    final client = clientValue.valueOrNull;
    final saved = client?.savedAddresses ?? const <SavedAddress>[];
    if (_selected == null) {
      // Wait for the client record, briefly; without one, a new address.
      if (clientValue.isLoading) return const SizedBox.shrink();
      _start(saved);
    }
    final tt = Theme.of(context).textTheme;
    final full = saved.length >= SavedAddressX.max;

    void select(String? id) {
      setState(() => _selected = id ?? _newId);
      _report(saved);
    }

    Widget field(
      TextEditingController c,
      String label, {
      TextInputType? keyboard,
    }) => TextField(
      controller: c,
      keyboardType: keyboard,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => _report(saved),
    );

    // Its own Material: the rows' ink would be hidden by a card behind.
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (saved.isNotEmpty)
            RadioGroup<String>(
              groupValue: _selected,
              onChanged: select,
              child: Column(
                children: [
                  for (final address in saved)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: address.id,
                      title: Text(
                        address.label.isEmpty ? 'Saved address' : address.label,
                      ),
                      subtitle: Text(address.address.oneLine),
                    ),
                  const RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: _newId,
                    title: Text('A new address'),
                  ),
                ],
              ),
            ),
          if (_selected == _newId) ...[
            const SizedBox(height: AppSpacing.sm),
            field(_line1, 'Street address'),
            const SizedBox(height: AppSpacing.sm + 4),
            field(_line2, 'Unit / complex (optional)'),
            const SizedBox(height: AppSpacing.sm + 4),
            Row(
              children: [
                Expanded(flex: 3, child: field(_city, 'Suburb / city')),
                const SizedBox(width: AppSpacing.sm + 4),
                Expanded(
                  flex: 2,
                  child: field(
                    _postCode,
                    'Postcode',
                    keyboard: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (full)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  'You have ${SavedAddressX.max} saved addresses, so this one '
                  "won't be saved. Remove one in Account to make room.",
                  style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
              )
            else ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _save,
                title: const Text('Save this address'),
                onChanged: (value) {
                  setState(() => _save = value ?? false);
                  _report(saved);
                },
              ),
              if (_save)
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final label in addressLabels)
                      ChoiceChip(
                        label: Text(label),
                        selected: _label == label,
                        showCheckmark: false,
                        selectedColor: AppColors.skyTint,
                        onSelected: (_) {
                          setState(() => _label = label);
                          _report(saved);
                        },
                      ),
                  ],
                ),
            ],
          ],
        ],
      ),
    );
  }
}
