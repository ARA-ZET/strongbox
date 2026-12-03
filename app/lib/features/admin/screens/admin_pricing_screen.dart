import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/pricing.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/price_notice.dart';
import '../../../core/models/quote.dart';
import '../../../core/providers/price_catalog_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/currency.dart';
import '../../../core/widgets/section_header.dart';
import '../../../repositories/repository_providers.dart';
import '../providers/pricing_providers.dart';

/// Admin price list. Storage is priced by volume: one rate per cubic metre,
/// and every box (by litres) and loose item (by its standard size) costs
/// its volume × that rate — admins edit sizes, the prices follow. Vehicles,
/// supplies and the packing helper keep fixed prices. Saving writes straight
/// to the shared price list — the app updates at once and the website
/// within about five minutes. Units already in storage keep the rate they
/// were registered at until an admin sends a price notice
/// ([_StoredPricesCard]).
class AdminPricingScreen extends ConsumerWidget {
  const AdminPricingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final catalog = ref.watch(priceCatalogProvider);
    final live = ref.watch(livePriceCatalogProvider);
    final updatedAt = catalog.updatedAt;

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth > 900;
        return SingleChildScrollView(
          padding: EdgeInsets.all(desktop ? AppSpacing.lg : AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Pricing', style: textTheme.displaySmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                updatedAt == null
                    ? 'These are the default prices. Save to make them yours '
                        '— the website and app both use them.'
                    : 'Shared by the app and the website (updates within about '
                          '5 minutes). Last saved '
                          '${DateFormat('d MMM y, HH:mm').format(updatedAt)}.',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (live.hasError)
                _LoadErrorBanner(
                  message: _errorText(live.error!),
                  onRetry: () => ref.invalidate(livePriceCatalogProvider),
                ),
              if (!live.hasError && hasUnsizedPrices(catalog))
                const _VolumePricingBanner(),
              if (!live.hasError) const _StoredPricesCard(),
              _Section(
                title: 'Storage rate',
                basis: 'Each item costs its volume × this rate a month, '
                    'rounded up. Change it and the prices below follow.',
                rows: [
                  _PriceRow(
                    icon: Icons.straighten,
                    title: 'Per cubic metre',
                    detail: catalog.measuredItem.active
                        ? 'Clients can also add their own items by size.'
                        : "Clients can't add their own items right now.",
                    zar: catalog.measuredItem.perM3Zar,
                    per: _Per.cubicMetreMonth,
                    active: true,
                    onTap: () => _RateDialog.show(
                        context, ref, catalog.measuredItem),
                  ),
                ],
              ),
              _Section(
                title: 'Storage boxes',
                basis: 'Per box, per month: its litres × the storage rate',
                onAdd: () => _BoxDialog.show(context, ref, null),
                rows: [
                  for (final box in catalog.boxes)
                    _PriceRow(
                      icon: Icons.inventory_2_outlined,
                      title: box.label,
                      detail: [
                        box.hasSize ? '${box.litres} L' : _needsSize,
                        if (box.description.isNotEmpty) box.description,
                      ].join(' · '),
                      zar: box.monthlyZar,
                      per: _Per.month,
                      active: box.active,
                      onTap: () => _BoxDialog.show(context, ref, box),
                    ),
                ],
              ),
              _Section(
                title: 'Loose items',
                basis: 'Monthly: standard size × storage rate. Clients add '
                    'other items by size.',
                onAdd: () => _LooseItemDialog.show(context, ref, null),
                rows: [
                  for (final item in catalog.looseItems)
                    _PriceRow(
                      icon: iconForSymbol(item.icon),
                      title: item.name,
                      detail: [
                        item.category,
                        if (item.hasSize)
                          '${item.sizeLabel} '
                              '(${item.volumeM3.toStringAsFixed(2)} m³)'
                        else
                          _needsSize,
                      ].join(' · '),
                      zar: item.monthlyZar,
                      per: _Per.month,
                      active: item.active,
                      onTap: () => _LooseItemDialog.show(context, ref, item),
                    ),
                ],
              ),
              _Section(
                // The per-trip price, as the website and the client app
                // show it; invoices list the collection and the return
                // delivery as separate lines.
                title: 'Pickup vehicles',
                basis: 'Per trip. A pickup pays for two: the collection and '
                    'the return delivery.',
                onAdd: () => _VehicleDialog.show(context, ref, null),
                rows: [
                  for (final vehicle in catalog.vehicles)
                    _PriceRow(
                      icon: Icons.local_shipping_outlined,
                      title: vehicle.recommended
                          ? '${vehicle.label} · recommended'
                          : vehicle.label,
                      detail: vehicle.description,
                      zar: vehicle.tripZar,
                      per: _Per.trip,
                      active: vehicle.active,
                      onTap: () => _VehicleDialog.show(context, ref, vehicle),
                    ),
                ],
              ),
              _Section(
                title: 'Packing supplies & help',
                basis: 'Once-off',
                onAdd: () => _SupplyDialog.show(context, ref, null),
                rows: [
                  for (final supply in catalog.supplies)
                    _PriceRow(
                      icon: Icons.layers_outlined,
                      title: supply.label,
                      detail: supply.description,
                      zar: supply.onceOffZar,
                      per: _Per.onceOff,
                      active: supply.active,
                      onTap: () => _SupplyDialog.show(context, ref, supply),
                    ),
                  _PriceRow(
                    icon: Icons.groups_outlined,
                    title: catalog.packingHelper.label,
                    detail:
                        'Minimum ${catalog.packingHelper.minHours} hours',
                    zar: catalog.packingHelper.hourlyZar,
                    per: _Per.hour,
                    active: catalog.packingHelper.active,
                    onTap: () => _HelperDialog.show(
                        context, ref, catalog.packingHelper),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A save or load failure as one readable line — the validation reason,
/// or the data layer's message plus its code so it can be looked up.
String _errorText(Object error) => switch (error) {
  StateError(:final message) => message,
  AppException(:final message, :final code) => '$message ($code)',
  _ => '$error',
};

// ------------------------------------------------------------------ layout

const _needsSize = 'Needs a size (fixed price for now)';

/// Shown while some box or item has no size — a list published before
/// volume pricing. One tap gives them their default sizes and reprices.
/// Items already in storage on older prices: new orders use the list at
/// once, stored items only after a notice. Hidden while there are none.
class _StoredPricesCard extends ConsumerStatefulWidget {
  const _StoredPricesCard();

  @override
  ConsumerState<_StoredPricesCard> createState() => _StoredPricesCardState();
}

class _StoredPricesCardState extends ConsumerState<_StoredPricesCard> {
  bool _sending = false;

  Future<void> _send(PriceNoticeSummary preview) async {
    final day = DateFormat('d MMM y');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Send price notices?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_count(preview.clients, 'client')} get a notice letter in '
              'the app and by email, listing each item\'s new price and when '
              'it starts.',
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'These items: ${formatZar(preview.currentMonthlyZar)} a month '
              'now, ${formatZar(preview.newMonthlyZar)} once the new prices '
              'apply.',
            ),
            if (preview.effectiveFrom != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text('The first change is on '
                  '${day.format(preview.effectiveFrom!.toLocal())}.'),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Send notices'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      final result = await ref.read(priceNoticeRepositoryProvider).send();
      messenger.showSnackBar(SnackBar(
          content: Text('Notices sent to ${_count(result.sent, 'client')}.')));
      ref.invalidate(storedPricePreviewProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_errorText(e))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  static String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';

  @override
  Widget build(BuildContext context) {
    final preview = ref.watch(storedPricePreviewProvider).valueOrNull;
    if (preview == null || preview.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    final parts = [
      if (preview.increases > 0) '${preview.increases} go up',
      if (preview.decreases > 0) '${preview.decreases} go down',
      if (preview.withdrawn > 0)
        '${preview.withdrawn} had a change that won\'t happen now',
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.statusPastDueBg,
        borderRadius: AppRadius.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Items in storage are on older prices',
              style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'New orders use these prices now. '
            '${_count(preview.items, 'item')} at '
            '${_count(preview.clients, 'client')} keep their old price until '
            'you send a notice: ${parts.join(', ')}.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'A higher price starts at each item\'s first payment at least 30 '
            'days after the notice. A lower one starts at its next payment.',
            style: textTheme.bodySmall
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            onPressed: _sending ? null : () => _send(preview),
            icon: const Icon(Icons.mail_outline, size: 18),
            label: Text(_sending ? 'Sending…' : 'Send price notices'),
          ),
        ],
      ),
    );
  }
}

class _VolumePricingBanner extends ConsumerStatefulWidget {
  const _VolumePricingBanner();

  @override
  ConsumerState<_VolumePricingBanner> createState() =>
      _VolumePricingBannerState();
}

class _VolumePricingBannerState extends ConsumerState<_VolumePricingBanner> {
  bool _saving = false;

  Future<void> _apply() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      await ref.read(pricingEditorProvider.notifier).applyVolumePricing();
      messenger.showSnackBar(const SnackBar(
        content: Text('Prices now follow the storage rate. The website '
            'updates within about 5 minutes.'),
      ));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_errorText(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.skyTint,
        borderRadius: AppRadius.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Some prices are still fixed', style: textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Price each box and item by its standard size × the storage '
            'rate. Items without a size keep their price. Items in storage '
            'change only after a price notice.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            onPressed: _saving ? null : _apply,
            icon: const Icon(Icons.straighten, size: 18),
            label: Text(_saving ? 'Saving…' : 'Use standard sizes'),
          ),
        ],
      ),
    );
  }
}

/// Shown when the live list can't be read: the rows below are the packaged
/// defaults, so saving now would overwrite what is stored.
class _LoadErrorBanner extends StatelessWidget {
  const _LoadErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.statusErrorBg,
        borderRadius: AppRadius.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Could not load the live price list — showing the defaults. '
              '$message',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.statusError,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.basis,
    this.onAdd,
    required this.rows,
  });

  final String title;

  /// How everything in the section is charged ("Per box, per month"), on
  /// its own line so it never truncates on a phone.
  final String basis;

  /// Null for a section with a fixed set of rows.
  final VoidCallback? onAdd;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      child: Column(
        children: [
          SectionHeader(
            title: title,
            action: onAdd == null
                ? null
                : TextButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              basis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...rows,
        ],
      ),
    );
  }
}

/// What a price is charged per. Every row on the page shows its price as
/// the amount followed by one of these, so no two sections read differently.
enum _Per {
  month('/mo'),
  hour('/h'),
  trip('/trip'),
  cubicMetreMonth('/m³/mo'),
  onceOff(' once-off');

  const _Per(this.suffix);
  final String suffix;
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.zar,
    required this.per,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;

  /// What the client pays, in whole Rand.
  final int zar;
  final _Per per;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = active ? null : AppColors.textHint;
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.sm,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.sm,
          horizontal: AppSpacing.xs,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: const BoxDecoration(
                color: AppColors.skyTint,
                borderRadius: AppRadius.sm,
              ),
              child: Icon(icon, size: 20, color: muted ?? AppColors.accentDeep),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleSmall?.copyWith(color: muted),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (!active)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: Text(
                  'Retired',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textHint,
                  ),
                ),
              ),
            Text.rich(
              TextSpan(
                text: formatZar(zar),
                style: textTheme.titleSmall?.copyWith(
                  color: muted ?? AppColors.accentDeep,
                ),
                children: [
                  TextSpan(
                    text: per.suffix,
                    style: textTheme.bodySmall?.copyWith(
                      color: muted ?? AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            const Icon(Icons.chevron_right, color: AppColors.textHint),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- dialogs

/// Shared editor chrome: fields and the on-sale switch. [onSave] writes to
/// Firestore; the dialog stays open with the reason if that fails. Saved
/// entries are retired (switched off sale) rather than removed, because
/// storage units keep pointing at them by id.
Future<void> _showEditor(
  BuildContext context, {
  required String title,
  required List<Widget> Function(StateSetter setState) fields,
  required bool isNew,
  required bool active,
  required ValueChanged<bool> onActive,
  required Future<void> Function() onSave,
  String activeTitle = 'On sale',
  String activeSubtitle = 'Off retires it: hidden on the website and for '
      'new units. Units already stored keep it.',
}) {
  final formKey = GlobalKey<FormState>();
  final messenger = ScaffoldMessenger.of(context);
  var isActive = active;
  var saving = false;
  String? error;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        Future<void> save() async {
          if (!formKey.currentState!.validate()) return;
          setState(() {
            saving = true;
            error = null;
          });
          try {
            await onSave();
            if (!dialogContext.mounted) return;
            Navigator.of(dialogContext).pop();
            messenger.showSnackBar(
              const SnackBar(
                content: Text(
                  'Saved. The website updates within about 5 minutes.',
                ),
              ),
            );
          } catch (e) {
            if (!dialogContext.mounted) return;
            setState(() {
              saving = false;
              error = _errorText(e);
            });
          }
        }

        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
          title: Text(title),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...fields(setState),
                    if (!isNew)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(activeTitle),
                        subtitle: Text(activeSubtitle),
                        value: isActive,
                        onChanged: (value) {
                          setState(() => isActive = value);
                          onActive(value);
                        },
                      ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          'Not saved: $error',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.statusError),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving
                  ? null
                  : () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving ? null : save,
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(isNew ? 'Add' : 'Save'),
            ),
          ],
        );
      },
    ),
  );
}

String? _required(String? value) =>
    (value ?? '').trim().isEmpty ? 'Required' : null;

String? _price(String? value) {
  final n = int.tryParse(value ?? '');
  if (n == null || n <= 0 || n > maxPriceZar) {
    return 'Whole Rand, 1 – $maxPriceZar';
  }
  return null;
}

Widget _textField(
  TextEditingController controller,
  String label, {
  String? Function(String?)? validator,
}) => Padding(
  padding: const EdgeInsets.only(bottom: AppSpacing.md),
  child: TextFormField(
    controller: controller,
    decoration: InputDecoration(labelText: label),
    validator: validator,
  ),
);

Widget _priceField(
  TextEditingController controller,
  String label, {
  String? helperText,
}) => Padding(
  padding: const EdgeInsets.only(bottom: AppSpacing.md),
  child: TextFormField(
    controller: controller,
    decoration: InputDecoration(
      labelText: label,
      prefixText: 'R ',
      helperText: helperText,
      helperMaxLines: 2,
    ),
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    validator: _price,
  ),
);

/// A whole-number field: litres, or a side in cm. [max] bounds it.
Widget _intField(
  TextEditingController controller,
  String label, {
  required String suffix,
  required int max,
  VoidCallback? onChanged,
}) => TextFormField(
  controller: controller,
  decoration: InputDecoration(labelText: label, suffixText: suffix),
  keyboardType: TextInputType.number,
  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
  onChanged: (_) => onChanged?.call(),
  validator: (v) {
    final n = int.tryParse(v ?? '');
    return n == null || n < 1 || n > max ? '1 – $max' : null;
  },
);

/// "1.71 m³ → R317 a month at R185/m³", under the size fields.
Widget _volumePrice(BuildContext context, double? m3, MeasuredItemPrice rate) =>
    Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.md),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          m3 == null
              ? 'Priced by volume at ${formatZar(rate.perM3Zar)} per m³.'
              : '${m3 < 0.1 ? m3.toStringAsFixed(3) : m3.toStringAsFixed(2)} '
                    'm³ → ${formatZar(rate.monthlyFor(m3))} a month at '
                    '${formatZar(rate.perM3Zar)}/m³',
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ),
    );

/// Every id in the live list, so a new entry's id stays unique across lists.
Set<String> _takenIds(WidgetRef ref) => ref.read(savedPriceIdsProvider);

class _BoxDialog {
  static Future<void> show(BuildContext context, WidgetRef ref, BoxPrice? box) {
    final label = TextEditingController(text: box?.label);
    final desc = TextEditingController(text: box?.description);
    final litres = TextEditingController(
      text: (box?.hasSize ?? false) ? '${box!.litres}' : '',
    );
    final rate = ref.read(priceCatalogProvider).measuredItem;
    var active = box?.active ?? true;
    final edits = ref.read(pricingEditorProvider.notifier);
    return _showEditor(
      context,
      title: box == null ? 'New box size' : 'Edit box size',
      isNew: box == null,
      active: active,
      onActive: (v) => active = v,
      fields: (setState) {
        final l = int.tryParse(litres.text);
        return [
          _textField(label, 'Name, e.g. Medium Box (80L)',
              validator: _required),
          _textField(desc, 'What fits, e.g. Clothing, kitchenware'),
          _intField(litres, 'Size', suffix: 'litres', max: maxBoxLitres,
              onChanged: () => setState(() {})),
          _volumePrice(context, l == null || l < 1 ? null : l / 1000, rate),
        ];
      },
      onSave: () {
        final l = int.parse(litres.text);
        return edits.upsertBox(
          BoxPrice(
            id: box?.id ?? priceIdFor(label.text, _takenIds(ref)),
            label: label.text.trim(),
            description: desc.text.trim(),
            litres: l,
            // Worked out again from the rate when it is saved.
            monthlyZar: rate.boxMonthly(l),
            active: active,
          ),
        );
      },
    );
  }
}

class _LooseItemDialog {
  static Future<void> show(
    BuildContext context,
    WidgetRef ref,
    LooseItemPrice? item,
  ) {
    final catalog = ref.read(priceCatalogProvider);
    final categories = catalog.looseItemCategories
        .where((c) => c != 'All')
        .toList();
    final name = TextEditingController(text: item?.name);
    String side(int cm) => (item?.hasSize ?? false) ? '$cm' : '';
    final length = TextEditingController(text: side(item?.lengthCm ?? 0));
    final width = TextEditingController(text: side(item?.widthCm ?? 0));
    final height = TextEditingController(text: side(item?.heightCm ?? 0));
    final rate = catalog.measuredItem;
    var category =
        item?.category ??
        (categories.contains('Other') ? 'Other' : categories.first);
    var icon = item?.icon ?? 'inventory_2';
    var active = item?.active ?? true;
    final edits = ref.read(pricingEditorProvider.notifier);
    return _showEditor(
      context,
      title: item == null ? 'New loose item' : 'Edit loose item',
      isNew: item == null,
      active: active,
      onActive: (v) => active = v,
      fields: (setState) => [
        _textField(name, 'Name, e.g. Bunk Bed', validator: _required),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: DropdownButtonFormField<String>(
            initialValue: category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final c in categories)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) => category = v ?? category,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Standard size (as stored)',
              style: Theme.of(context).textTheme.labelMedium),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (label, controller) in [
              ('Length', length),
              ('Width', width),
              ('Height', height),
            ]) ...[
              Expanded(
                child: _intField(controller, label, suffix: 'cm',
                    max: CustomItem.maxSideCm,
                    onChanged: () => setState(() {})),
              ),
              if (controller != height) const SizedBox(width: AppSpacing.sm),
            ],
          ],
        ),
        _volumePrice(context, _volumeOf(length, width, height), rate),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Icon', style: Theme.of(context).textTheme.labelMedium),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final symbol in catalog.itemIcons)
              ChoiceChip(
                label: Icon(iconForSymbol(symbol), size: 20),
                tooltip: symbol,
                selected: icon == symbol,
                showCheckmark: false,
                onSelected: (_) => setState(() => icon = symbol),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      onSave: () {
        final (l, w, h) = (
          int.parse(length.text),
          int.parse(width.text),
          int.parse(height.text),
        );
        return edits.upsertLooseItem(
          LooseItemPrice(
            id: item?.id ?? priceIdFor(name.text, _takenIds(ref)),
            name: name.text.trim(),
            category: category,
            icon: icon,
            lengthCm: l,
            widthCm: w,
            heightCm: h,
            // Worked out again from the rate when it is saved.
            monthlyZar: rate.monthlyForSize(l, w, h),
            active: active,
          ),
        );
      },
    );
  }

  /// m³ of the three sides typed in, or null until all are valid.
  static double? _volumeOf(
    TextEditingController l,
    TextEditingController w,
    TextEditingController h,
  ) {
    final sides = [l, w, h].map((c) => int.tryParse(c.text)).toList();
    if (sides.any((s) => s == null || !CustomItem.validSide(s))) return null;
    return MeasuredItemPrice.volumeM3(sides[0]!, sides[1]!, sides[2]!);
  }
}

class _VehicleDialog {
  static Future<void> show(
    BuildContext context,
    WidgetRef ref,
    VehiclePrice? vehicle,
  ) {
    final label = TextEditingController(text: vehicle?.label);
    final desc = TextEditingController(text: vehicle?.description);
    final capacity = TextEditingController(
      text: vehicle == null ? '' : _trimZero(vehicle.capacityM3),
    );
    final price = TextEditingController(text: vehicle?.onceOffZar.toString());
    var recommended = vehicle?.recommended ?? false;
    var active = vehicle?.active ?? true;
    final edits = ref.read(pricingEditorProvider.notifier);
    return _showEditor(
      context,
      title: vehicle == null ? 'New pickup vehicle' : 'Edit pickup vehicle',
      isNew: vehicle == null,
      active: active,
      onActive: (v) => active = v,
      fields: (setState) => [
        _textField(label, 'Name, e.g. Medium Truck', validator: _required),
        _textField(desc, 'Short description, e.g. Up to 3 m³'),
        _textField(
          capacity,
          'Capacity (m³)',
          validator: (v) =>
              (double.tryParse(v ?? '') ?? 0) > 0 ? null : 'A number above 0',
        ),
        _priceField(
          price,
          'Price per trip',
          helperText: 'A pickup is two trips, collection and return '
              'delivery, listed separately on invoices.',
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Recommended'),
          subtitle: const Text('Highlighted on the website calculator.'),
          value: recommended,
          onChanged: (v) => setState(() => recommended = v),
        ),
      ],
      onSave: () => edits.upsertVehicle(
        VehiclePrice(
          id: vehicle?.id ?? priceIdFor(label.text, _takenIds(ref)),
          label: label.text.trim(),
          description: desc.text.trim(),
          capacityM3: double.parse(capacity.text),
          onceOffZar: int.parse(price.text),
          recommended: recommended,
          active: active,
        ),
      ),
    );
  }

  static String _trimZero(double n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toString();
}

class _SupplyDialog {
  static Future<void> show(
    BuildContext context,
    WidgetRef ref,
    SupplyPrice? supply,
  ) {
    final label = TextEditingController(text: supply?.label);
    final desc = TextEditingController(text: supply?.description);
    final price = TextEditingController(text: supply?.onceOffZar.toString());
    var active = supply?.active ?? true;
    final edits = ref.read(pricingEditorProvider.notifier);
    return _showEditor(
      context,
      title: supply == null ? 'New packing supply' : 'Edit packing supply',
      isNew: supply == null,
      active: active,
      onActive: (v) => active = v,
      fields: (setState) => [
        _textField(label, 'Name, e.g. Bubble wrap roll', validator: _required),
        _textField(desc, 'Short description, e.g. 1.5 m × 10 m'),
        _textField(
          price,
          'Once-off price (R, 0 = free)',
          validator: (v) {
            final n = int.tryParse(v ?? '');
            return n == null || n < 0 || n > maxPriceZar
                ? 'R0 to R$maxPriceZar'
                : null;
          },
        ),
      ],
      onSave: () => edits.upsertSupply(
        SupplyPrice(
          id: supply?.id ?? priceIdFor(label.text, _takenIds(ref)),
          label: label.text.trim(),
          description: desc.text.trim(),
          onceOffZar: int.parse(price.text),
          active: active,
        ),
      ),
    );
  }
}

class _HelperDialog {
  static Future<void> show(
    BuildContext context,
    WidgetRef ref,
    PackingHelperPrice helper,
  ) {
    final label = TextEditingController(text: helper.label);
    final desc = TextEditingController(text: helper.description);
    final price = TextEditingController(text: helper.hourlyZar.toString());
    final minHours = TextEditingController(text: helper.minHours.toString());
    var active = helper.active;
    final edits = ref.read(pricingEditorProvider.notifier);
    return _showEditor(
      context,
      title: 'Packing helper',
      isNew: false,
      active: active,
      onActive: (v) => active = v,
      fields: (setState) => [
        _textField(label, 'Name', validator: _required),
        _textField(desc, 'Short description'),
        _priceField(price, 'Per hour'),
        _textField(
          minHours,
          'Minimum hours',
          validator: (v) {
            final n = int.tryParse(v ?? '');
            return n == null || n < 1 || n > 12 ? '1 to 12' : null;
          },
        ),
      ],
      onSave: () => edits.setPackingHelper(
        helper.copyWith(
          label: label.text.trim(),
          description: desc.text.trim(),
          hourlyZar: int.parse(price.text),
          minHours: int.parse(minHours.text),
          active: active,
        ),
      ),
    );
  }
}

class _RateDialog {
  static Future<void> show(
    BuildContext context,
    WidgetRef ref,
    MeasuredItemPrice measured,
  ) {
    final label = TextEditingController(text: measured.label);
    final desc = TextEditingController(text: measured.description);
    final price = TextEditingController(text: measured.perM3Zar.toString());
    var active = measured.active;
    final edits = ref.read(pricingEditorProvider.notifier);
    return _showEditor(
      context,
      title: 'Storage rate',
      isNew: false,
      active: active,
      onActive: (v) => active = v,
      activeTitle: 'Clients can add their own items',
      activeSubtitle: 'Lets clients add unlisted items by size. Drivers can '
          'measure either way.',
      fields: (setState) => [
        _priceField(
          price,
          'Per cubic metre, per month',
          helperText: 'Applies to new orders. Items in storage change only '
              'after a price notice.',
        ),
        _textField(label, 'Name for own items, e.g. Your own item',
            validator: _required),
        _textField(desc, 'Short description'),
      ],
      onSave: () => edits.setMeasuredItem(
        measured.copyWith(
          label: label.text.trim(),
          description: desc.text.trim(),
          perM3Zar: int.parse(price.text),
          active: active,
        ),
      ),
    );
  }
}

/// Flutter's twin of a Material Symbols name from [PriceCatalog.itemIcons].
/// The website renders the symbol itself; names Flutter lacks fall back.
IconData iconForSymbol(String symbol) => switch (symbol) {
  'table_restaurant' => Icons.table_restaurant,
  'table_bar' => Icons.table_bar,
  'desk' => Icons.desk,
  'tv' => Icons.tv,
  'chair' => Icons.chair,
  'chair_alt' => Icons.chair_alt,
  'shelves' => Icons.shelves,
  'single_bed' => Icons.single_bed,
  'bed' => Icons.bed,
  'king_bed' => Icons.king_bed,
  'crib' => Icons.crib,
  'weekend' => Icons.weekend,
  'pedal_bike' => Icons.pedal_bike,
  'electric_scooter' => Icons.electric_scooter,
  'moped' => Icons.moped,
  'surfing' => Icons.surfing,
  'kayaking' => Icons.kayaking,
  'sports_golf' => Icons.sports_golf,
  'sports_tennis' => Icons.sports_tennis,
  'fitness_center' => Icons.fitness_center,
  'kitchen' => Icons.kitchen,
  'microwave' => Icons.microwave,
  'local_laundry_service' => Icons.local_laundry_service,
  'piano' => Icons.piano,
  'stroller' => Icons.stroller,
  'luggage' => Icons.luggage,
  'checkroom' => Icons.checkroom,
  'wall_art' => Icons.image_outlined,
  'light' => Icons.light,
  'yard' => Icons.yard,
  _ => Icons.inventory_2_outlined,
};
