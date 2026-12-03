import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/enums/app_enums.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/models/value_objects.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/currency.dart';
import '../../../core/utils/storage_until.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/step_indicator.dart';
import '../../../core/providers/business_settings_provider.dart';
import '../../../core/widgets/mobile_page.dart';
import '../providers/client_providers.dart';
import '../widgets/address_picker.dart';

/// 4-step delivery request: Items → Date → Address → Confirm.
/// Design: client_designs/request_delivery_step_1/screen.png.
class ClientDeliveryRequestScreen extends ConsumerStatefulWidget {
  const ClientDeliveryRequestScreen({super.key});

  @override
  ConsumerState<ClientDeliveryRequestScreen> createState() =>
      _ClientDeliveryRequestScreenState();
}

class _ClientDeliveryRequestScreenState
    extends ConsumerState<ClientDeliveryRequestScreen> {
  int _step = 0;
  bool _submitting = false;

  void _next() => setState(() => _step = (_step + 1).clamp(0, 3));
  void _back() => setState(() => _step = (_step - 1).clamp(0, 3));

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final jobId = await ref.read(deliveryRequestProvider.notifier).submit();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Delivery requested — we\'ll confirm it '
                  'shortly and let you know.')),
        );
        context.go('/client/orders/$jobId');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(error is AppException
                  ? error.message
                  : 'Could not submit request: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;

    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth > 900;

      final steps = [
        StepIndicator(
          steps: const ['Items', 'Date', 'Address', 'Confirm'],
          currentStep: _step,
        ),
        const SizedBox(height: AppSpacing.lg),
        switch (_step) {
          0 => _ItemsStep(desktop: desktop, onNext: _next),
          1 => _DateStep(onBack: _back, onNext: _next),
          2 => _AddressStep(onBack: _back, onNext: _next),
          _ => _ConfirmStep(
              submitting: _submitting,
              onBack: _back,
              onSubmit: _submit,
            ),
        },
      ];

      if (!desktop) {
        // Phone: a full-screen flow over the tabs. ✕ leaves it; after the
        // first step the bar's back button goes back a step.
        return MobilePage(
          title: 'Get items back',
          leading: _step == 0 ? PageLeading.close : PageLeading.back,
          onLeading: _step == 0 ? null : _back,
          fallbackRoute: '/client/dashboard',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: steps,
          ),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Get items back', style: tt.displaySmall),
            const SizedBox(height: AppSpacing.md),
            ...steps,
          ],
        ),
      );
    });
  }
}

// ------------------------------------------------------------ step 1: items

class _ItemsStep extends ConsumerWidget {
  const _ItemsStep({required this.desktop, required this.onNext});

  final bool desktop;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(deliveryRequestProvider);
    final units = ref.watch(myUnitsProvider).valueOrNull ?? const [];
    final tt = Theme.of(context).textTheme;

    // Only units at the facility can be requested back (doc 15).
    final eligible = units
        .where((unit) => unit.status == StorageStatus.inStorage)
        .toList();
    final selected = eligible
        .where((unit) => draft.selectedUnitIds.contains(unit.id))
        .toList();

    final grid = eligible.isEmpty
        ? const EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'Nothing available to deliver',
            subtitle:
                'Only items currently in storage can be requested back.',
          )
        : LayoutBuilder(builder: (context, constraints) {
            final columns = constraints.maxWidth > 640 ? 2 : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: AppSpacing.sm + 4,
                crossAxisSpacing: AppSpacing.sm + 4,
                // Two lines of text + padding; taller rows read as empty.
                mainAxisExtent: 72,
              ),
              itemCount: eligible.length,
              itemBuilder: (context, index) {
                final unit = eligible[index];
                final isSelected =
                    draft.selectedUnitIds.contains(unit.id);
                return InkWell(
                  onTap: () => ref
                      .read(deliveryRequestProvider.notifier)
                      .toggleUnit(unit.id),
                  borderRadius: AppRadius.md,
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.sm + 4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadius.md,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.accentDeep
                            : AppColors.border,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.accent
                                : AppColors.surface,
                            borderRadius:
                                const BorderRadius.all(Radius.circular(6)),
                            border: Border.all(
                                color: isSelected
                                    ? AppColors.accent
                                    : AppColors.border),
                          ),
                          child: isSelected
                              ? const Icon(Icons.check,
                                  size: 16, color: AppColors.onAccent)
                              : null,
                        ),
                        const SizedBox(width: AppSpacing.sm + 4),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                unit.label.isEmpty
                                    ? unit.qrCodeId
                                    : unit.label,
                                style: tt.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(unit.qrCodeId,
                                  style: tt.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          });

    final summary = Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Summary', style: tt.titleMedium),
          const SizedBox(height: AppSpacing.sm + 4),
          if (selected.isEmpty)
            Text('No items selected yet.',
                style:
                    tt.bodyMedium?.copyWith(color: AppColors.textSecondary))
          else
            for (final unit in selected)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        unit.label.isEmpty ? unit.qrCodeId : unit.label,
                        style: tt.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.delete_outline,
                          size: 18, color: AppColors.statusError),
                      onPressed: () => ref
                          .read(deliveryRequestProvider.notifier)
                          .toggleUnit(unit.id),
                    ),
                  ],
                ),
              ),
          const Divider(height: AppSpacing.lg),
          Row(
            children: [
              const Icon(Icons.schedule,
                  size: 16, color: AppColors.textSecondary),
              const SizedBox(width: AppSpacing.xs),
              Text('Usually 1–2 business days', style: tt.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: selected.isEmpty ? null : onNext,
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: const Text('Continue'),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: TextButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => ref
                      .read(deliveryRequestProvider.notifier)
                      .clearSelection(),
              child: const Text('Clear selection'),
            ),
          ),
        ],
      ),
    );

    final counter = Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 4, vertical: 4),
          decoration: const BoxDecoration(
            color: AppColors.accent,
            borderRadius: AppRadius.pill,
          ),
          child: Text(
            '${selected.length} item${selected.length == 1 ? '' : 's'} selected',
            style: tt.bodySmall?.copyWith(
                fontWeight: FontWeight.w700, color: AppColors.onAccent),
          ),
        ),
        const SizedBox(width: AppSpacing.sm + 4),
        Expanded(
          child: Text(
            'Tick what you want delivered.',
            style: tt.bodySmall,
          ),
        ),
      ],
    );

    if (desktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                grid,
                const SizedBox(height: AppSpacing.md),
                counter,
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          SizedBox(width: 320, child: summary),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        grid,
        const SizedBox(height: AppSpacing.md),
        counter,
        const SizedBox(height: AppSpacing.lg),
        summary,
      ],
    );
  }
}

// ------------------------------------------------------------- step 2: date

class _DateStep extends ConsumerWidget {
  const _DateStep({required this.onBack, required this.onNext});

  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(deliveryRequestProvider);
    final notifier = ref.read(deliveryRequestProvider.notifier);
    final settings = ref.watch(businessSettingsProvider);
    final tt = Theme.of(context).textTheme;

    return Container(
      padding: EdgeInsets.all(context.cardPadding),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Choose date & time window', style: tt.headlineSmall),
          const SizedBox(height: AppSpacing.lg),
          Text('Delivery date', style: tt.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              alignment: Alignment.centerLeft,
              side: const BorderSide(color: AppColors.border),
              foregroundColor: AppColors.textPrimary,
              textStyle: tt.bodyMedium,
            ),
            onPressed: () async {
              final now = DateTime.now();
              final last = lastReturnDay(now);
              final picked = await showDatePicker(
                context: context,
                initialDate:
                    draft.date ?? now.add(const Duration(days: 1)),
                firstDate: now.add(const Duration(days: 1)),
                lastDate: DateTime(last.year, last.month, last.day),
              );
              if (picked != null) notifier.setSchedule(date: picked);
            },
            icon: const Icon(Icons.calendar_today_outlined, size: 18),
            label: Text(
              draft.date == null
                  ? 'Pick a date, up to 3 months ahead'
                  : DateFormat('EEEE, d MMMM y').format(draft.date!),
            ),
          ),
          if (draft.date != null) ...[
            const SizedBox(height: AppSpacing.md),
            _StillToPay(
              units: ref.watch(selectedReturnUnitsProvider),
              date: draft.date!,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Time window', style: tt.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm + 4,
            runSpacing: AppSpacing.sm,
            children: [
              for (final window in TimeWindow.values)
                ChoiceChip(
                  label: Text(settings.windowLabel(window)),
                  selected: draft.timeWindow == window,
                  showCheckmark: false,
                  selectedColor: AppColors.skyTint,
                  labelStyle: tt.labelLarge?.copyWith(
                    color: draft.timeWindow == window
                        ? AppColors.accentDeep
                        : AppColors.textPrimary,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.pill,
                    side: BorderSide(color: AppColors.border),
                  ),
                  onSelected: (_) =>
                      notifier.setSchedule(timeWindow: window),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Special instructions', style: tt.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            initialValue: draft.instructions,
            maxLines: 3,
            decoration: const InputDecoration(
                hintText:
                    'Gate codes, parking notes, fragile handling requests…'),
            onChanged: notifier.setInstructions,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              TextButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Back'),
              ),
              const Spacer(),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: Size(0, context.buttonHeight),
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg),
                ),
                onPressed: draft.date == null ? null : onNext,
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: const Text('Continue'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Nothing more", or "R585 (3 payments)" — what the chosen items still
/// cost before they come back.
String _stillToPayLabel(ReturnEstimate estimate) {
  if (estimate.isEmpty) return 'Nothing more';
  final count = estimate.payments.length;
  return '${formatZar(estimate.totalZar)} '
      '($count payment${count == 1 ? '' : 's'})';
}

/// The storage the chosen items still renew for before the return day:
/// each payment, the total, and how to skip the last one.
class _StillToPay extends StatelessWidget {
  const _StillToPay({required this.units, required this.date});

  final List<StorageUnit> units;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final estimate = storageBeforeReturn(units, date);
    final day = DateFormat('d MMM');
    final secondary = tt.bodySmall?.copyWith(color: AppColors.textSecondary);
    final avoidable =
        estimate.avoidable(DateTime.now().add(const Duration(days: 1)));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm + 4),
      decoration: const BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: AppRadius.sm,
      ),
      child: estimate.isEmpty
          ? Row(
              children: [
                const Icon(Icons.check_circle_outline,
                    size: 18, color: AppColors.statusSuccess),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                      'Nothing more to pay for these items before then.',
                      style: tt.bodySmall),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Still to pay before they come back',
                    style: tt.labelLarge),
                const SizedBox(height: AppSpacing.xs),
                for (final payment in estimate.payments)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${day.format(payment.day)} · ${payment.items} '
                            'item${payment.items == 1 ? '' : 's'}',
                            style: tt.bodySmall,
                          ),
                        ),
                        Text(formatZar(payment.amountZar),
                            style: tt.bodySmall),
                      ],
                    ),
                  ),
                const Divider(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(child: Text('Total', style: tt.labelLarge)),
                    Text(formatZar(estimate.totalZar), style: tt.labelLarge),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text('Each item is billed monthly until it comes back.',
                    style: secondary),
                if (avoidable != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Choose ${day.format(avoidable.day.subtract(const Duration(days: 1)))} '
                    'or earlier to skip the ${day.format(avoidable.day)} '
                    'payment.',
                    style: secondary,
                  ),
                ],
              ],
            ),
    );
  }
}

// ---------------------------------------------------------- step 3: address

class _AddressStep extends ConsumerWidget {
  const _AddressStep({required this.onBack, required this.onNext});

  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(deliveryRequestProvider);
    final serviceArea = ref.watch(businessSettingsProvider).serviceArea;
    final tt = Theme.of(context).textTheme;

    return Container(
      padding: EdgeInsets.all(context.cardPadding),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Where to?', style: tt.headlineSmall),
          if (serviceArea.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('We deliver in $serviceArea.',
                style:
                    tt.bodyMedium?.copyWith(color: AppColors.textSecondary)),
          ],
          const SizedBox(height: AppSpacing.md),
          AddressPicker(
            initial: draft.address,
            onChanged: (choice) => ref
                .read(deliveryRequestProvider.notifier)
                .setAddress(choice.address, save: choice.toSave),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              TextButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Back'),
              ),
              const Spacer(),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: Size(0, context.buttonHeight),
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg),
                ),
                onPressed: draft.address.isComplete ? onNext : null,
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: const Text('Review request'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------- step 4: confirm

class _ConfirmStep extends ConsumerWidget {
  const _ConfirmStep({
    required this.submitting,
    required this.onBack,
    required this.onSubmit,
  });

  final bool submitting;
  final VoidCallback onBack;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(deliveryRequestProvider);
    final units = ref.watch(myUnitsProvider).valueOrNull ??
        const <StorageUnit>[];
    final settings = ref.watch(businessSettingsProvider);
    final tt = Theme.of(context).textTheme;

    final selected = units
        .where((unit) => draft.selectedUnitIds.contains(unit.id))
        .toList();
    final addressLabel = draft.address.oneLine;

    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 130,
                child: Text(label.toUpperCase(),
                    style: tt.bodySmall?.copyWith(letterSpacing: 0.5)),
              ),
              Expanded(child: Text(value, style: tt.bodyMedium)),
            ],
          ),
        );

    return Container(
      padding: EdgeInsets.all(context.cardPadding),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Review & submit', style: tt.headlineSmall),
          const SizedBox(height: AppSpacing.md),
          row(
            'Items',
            selected
                .map((unit) =>
                    unit.label.isEmpty ? unit.qrCodeId : unit.label)
                .join(', '),
          ),
          row(
            'Date',
            draft.date == null
                ? '—'
                : DateFormat('EEEE, d MMMM y').format(draft.date!),
          ),
          row('Time window', settings.windowLabel(draft.timeWindow)),
          row('Address', addressLabel.isEmpty ? '—' : addressLabel),
          if (draft.instructions.isNotEmpty)
            row('Instructions', draft.instructions),
          if (draft.date != null)
            row('Still to pay', _stillToPayLabel(
                storageBeforeReturn(selected, draft.date!))),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm + 4),
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: AppRadius.sm,
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_outlined,
                    size: 18, color: AppColors.accentDeep),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Every item is scanned out of storage, and you sign '
                    'when it arrives.',
                    style: tt.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              TextButton.icon(
                onPressed: submitting ? null : onBack,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Back'),
              ),
              const Spacer(),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  minimumSize: Size(0, context.buttonHeight),
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xl),
                ),
                onPressed: submitting ? null : onSubmit,
                icon: submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.accentDeep),
                      )
                    : const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Confirm request'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
