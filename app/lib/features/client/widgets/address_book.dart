import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/client.dart';
import '../../../core/models/value_objects.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/widgets/grouped_list.dart';
import '../providers/client_providers.dart';
import 'address_picker.dart';

/// Account → Addresses: the client's saved addresses, the default first.
/// Tap one to edit, remove or make it the default; add another below.
class AddressBookSection extends ConsumerWidget {
  const AddressBookSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.watch(currentClientProvider).valueOrNull;
    if (client == null) return const SizedBox.shrink();
    final saved = client.savedAddresses;

    return GroupedSection(
      title: 'Addresses',
      footer:
          'We use your default address unless you choose another when '
          'you book.',
      children: [
        for (final address in saved)
          GroupedTile(
            icon: _iconFor(address.label),
            title: address.label.isEmpty ? 'Saved address' : address.label,
            subtitle: address.address.oneLine,
            trailing: client.isDefault(address)
                ? Text(
                    'Default',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: AppColors.accentDeep,
                    ),
                  )
                : null,
            onTap: () => showAddressEditor(
              context,
              existing: address,
              isDefault: client.isDefault(address),
            ),
          ),
        if (saved.length < SavedAddressX.max)
          GroupedTile(
            icon: Icons.add,
            title: saved.isEmpty ? 'Add your address' : 'Add an address',
            onTap: () => showAddressEditor(context),
          ),
      ],
    );
  }
}

IconData _iconFor(String label) => switch (label) {
  'Home' => Icons.home_outlined,
  'Work' => Icons.work_outline,
  _ => Icons.place_outlined,
};

/// Adds a saved address, or edits [existing]: its name, the address, and
/// whether it's the default. An existing one can be removed here too.
Future<void> showAddressEditor(
  BuildContext context, {
  SavedAddress? existing,
  bool isDefault = false,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _AddressEditor(existing: existing, isDefault: isDefault),
);

class _AddressEditor extends ConsumerStatefulWidget {
  const _AddressEditor({this.existing, required this.isDefault});

  final SavedAddress? existing;
  final bool isDefault;

  @override
  ConsumerState<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends ConsumerState<_AddressEditor> {
  late final _address = widget.existing?.address ?? const Address();
  late final _line1 = TextEditingController(text: _address.line1);
  late final _line2 = TextEditingController(text: _address.line2 ?? '');
  late final _city = TextEditingController(text: _address.city);
  late final _postCode = TextEditingController(text: _address.postCode);
  late String _label = widget.existing?.label.isNotEmpty == true
      ? widget.existing!.label
      : addressLabels.first;
  late bool _makeDefault = widget.isDefault;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_line1, _line2, _city, _postCode]) {
      c.dispose();
    }
    super.dispose();
  }

  Address get _edited {
    final line2 = _line2.text.trim();
    return Address(
      line1: _line1.text.trim(),
      line2: line2.isEmpty ? null : line2,
      city: _city.text.trim(),
      postCode: _postCode.text.trim(),
    );
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await action();
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (error) {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message
                : "Couldn't save the address. Try again.",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final actions = ref.read(accountActionsProvider.notifier);
    final existing = widget.existing;

    Widget field(
      TextEditingController c,
      String label, {
      TextInputType? keyboard,
    }) => TextField(
      controller: c,
      keyboardType: keyboard,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => setState(() {}),
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              existing == null ? 'Add an address' : 'Edit address',
              style: tt.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final label in addressLabels)
                  ChoiceChip(
                    label: Text(label),
                    selected: _label == label,
                    showCheckmark: false,
                    selectedColor: AppColors.skyTint,
                    onSelected: (_) => setState(() => _label = label),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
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
            if (!widget.isDefault)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _makeDefault,
                title: const Text('Make this my default'),
                onChanged: (value) =>
                    setState(() => _makeDefault = value ?? false),
              ),
            const SizedBox(height: AppSpacing.md),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: Size(double.infinity, context.buttonHeight),
              ),
              onPressed: _busy || !_edited.isComplete
                  ? null
                  : () => _run(
                      () => actions.saveAddress(
                        SavedAddress(
                          id: existing?.id ?? AccountActions.newAddressId(),
                          label: _label,
                          address: _edited,
                        ),
                        makeDefault: _makeDefault,
                      ),
                      'Address saved',
                    ),
              child: const Text('Save address'),
            ),
            if (existing != null) ...[
              const SizedBox(height: AppSpacing.xs),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.statusError,
                ),
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => actions.removeAddress(existing.id),
                        'Address removed',
                      ),
                child: const Text('Remove address'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
