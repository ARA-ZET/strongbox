// ignore_for_file: use_null_aware_elements
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/invoice.dart';
import '../../../core/models/job.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/providers/business_settings_provider.dart';
import '../../../core/providers/price_catalog_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/currency.dart';
import '../../../core/utils/public_ref.dart';
import '../../../core/widgets/contact_us_card.dart';
import '../../../core/widgets/destructive_button.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/label_print_dialog.dart';
import '../../../core/widgets/mobile_page.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/storage_image.dart';
import '../../billing/utils/invoice_status.dart';
import '../../billing/widgets/invoice_documents.dart';
import '../../billing/widgets/pay_online.dart';
import '../../orders/providers/pickup_amend_providers.dart';
import '../../orders/widgets/pickup_items_dialogs.dart';
import '../providers/client_providers.dart';
import '../utils/client_orders.dart';
import '../widgets/order_tile.dart';

final _day = DateFormat('EEE d MMM y');
final _time = DateFormat('EEE d MMM, HH:mm');

/// One order: where it's at, what's in it, when and where, and what it
/// costs. The items link to their pages in My Storage.
class ClientOrderDetailScreen extends ConsumerWidget {
  const ClientOrderDetailScreen({super.key, required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(myJobsProvider);
    final job = ref.watch(myOrderProvider(jobId));
    final tt = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth > 900;
        final padding = EdgeInsets.all(desktop ? AppSpacing.lg : AppSpacing.md);

        // Phone: back + order reference in the bar; desktop: a back link.
        Widget page(String barTitle, List<Widget> body) => desktop
            ? SingleChildScrollView(
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [const _BackRow(), ...body],
                ),
              )
            : MobilePage(
                title: barTitle,
                leading: PageLeading.back,
                fallbackRoute: '/client/orders',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: body,
                ),
              );

        if (job == null) {
          return page('Order', [
                if (jobs.isLoading)
                  const Padding(
                    padding: EdgeInsets.all(AppSpacing.xxl),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  EmptyState(
                    icon: Icons.search_off,
                    title: 'Order not found',
                    subtitle:
                        'It may have been removed. Your current orders '
                        'are on the Orders page.',
                    action: ElevatedButton(
                      onPressed: () => context.go('/client/orders'),
                      child: const Text('See my orders'),
                    ),
                  ),
          ]);
        }

        final invoice = invoiceForOrder(
            job, ref.watch(myInvoicesProvider).valueOrNull ?? const []);
        final linked = job.linkedJobId == null
            ? null
            : ref.watch(myOrderProvider(job.linkedJobId!));
        final contents = job.type == JobType.supplyDrop
            ? _SuppliesCard(job: job)
            : _ItemsCard(job: job);
        final left = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProgressCard(job: job),
            const SizedBox(height: AppSpacing.lg),
            contents,
          ],
        );
        // Contract, charges, the paired order and cancelling: after the
        // essentials.
        final more = [
            if (job.type == JobType.pickup && job.clientSignedAt != null) ...[
              const SizedBox(height: AppSpacing.lg),
              _ContractCard(job: job),
            ],
            if (job.onceOffZar > 0 || invoice != null) ...[
              const SizedBox(height: AppSpacing.lg),
              _InvoiceCard(job: job, invoice: invoice),
            ],
            if (job.linkedJobId != null) ...[
              const SizedBox(height: AppSpacing.lg),
              _LinkedOrder(jobId: job.linkedJobId!),
            ],
            if (canCancelOrder(job, linked: linked)) ...[
              const SizedBox(height: AppSpacing.lg),
              _CancelOrderCard(job: job),
            ],
        ];
        final right = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_DetailsCard(job: job), ...more],
        );

        return page('Order ${jobRef(job)}', [
              Wrap(
                spacing: AppSpacing.sm + 4,
                runSpacing: AppSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(orderTitle(job),
                      style: desktop ? tt.displaySmall : tt.headlineMedium),
                  StatusChip(
                    status: job.status.name,
                    label: orderStatusLabel(job),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                desktop
                    ? 'Order ${jobRef(job)} · ${orderNextStep(job)}'
                    : orderNextStep(job),
                style: tt.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (job.contractAwaitingClient) ...[
                _SignContractCard(job: job),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (desktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 60, child: left),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 40, child: right),
                  ],
                )
              else ...[
                // Phone: when, where and who first — what a client opens
                // the order for — then what to pack, then the timeline.
                _DetailsCard(job: job),
                const SizedBox(height: AppSpacing.lg),
                contents,
                const SizedBox(height: AppSpacing.lg),
                _ProgressCard(job: job),
                ...more,
              ],
              const SizedBox(height: AppSpacing.lg),
              const ContactUsCard(dense: true),
        ]);
      },
    );
  }
}

class _BackRow extends StatelessWidget {
  const _BackRow();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextButton.icon(
        onPressed: () => context.go('/client/orders'),
        icon: const Icon(Icons.arrow_back, size: 18),
        label: const Text('Orders'),
      ),
    ),
  );
}

/// White card with a title row.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: AppShadow.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: tt.titleMedium)),
              if (action != null)
                Theme(
                // A compact, flush-right action, so the title sits where it
                // does on cards without one.
                data: Theme.of(context).copyWith(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                  textButtonTheme: TextButtonThemeData(
                    style: Theme.of(context).textButtonTheme.style?.copyWith(
                          padding: const WidgetStatePropertyAll(
                              EdgeInsets.zero),
                        ),
                  ),
                ),
                child: action!,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          child,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- progress

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final steps = orderSteps(job);
    final next = steps.indexWhere((step) => !step.done);
    // Where the order is now: the last step reached.
    final now = steps.lastIndexWhere((step) => step.done);
    final cancelled = job.status == JobStatus.cancelled;

    return _Card(
      title: 'Progress',
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    child: Column(
                      children: [
                        _Dot(
                          stage: cancelled && i == steps.length - 1
                              ? _Stage.error
                              : i == now
                                  ? _Stage.now
                                  : steps[i].done
                                      ? _Stage.done
                                      : i == next
                                          ? _Stage.next
                                          : _Stage.later,
                        ),
                        if (i < steps.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              color: steps[i + 1].done
                                  ? AppColors.accentDeep
                                  : AppColors.border,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm + 4),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Now: bold and dark. Earlier steps: quieter.
                          // Up next: dark. Later: hint grey.
                          Text(
                            steps[i].label,
                            style: tt.titleSmall
                                ?.weight(i == now
                                    ? FontWeight.w700
                                    : i == next
                                        ? FontWeight.w600
                                        : FontWeight.w400)
                                .copyWith(
                              color: i == now || i == next
                                  ? AppColors.textPrimary
                                  : steps[i].done
                                      ? AppColors.textSecondary
                                      : AppColors.textHint,
                            ),
                          ),
                          if (steps[i].at != null)
                            Text(
                              _time.format(steps[i].at!),
                              style: tt.bodySmall
                                  ?.weight(i == now
                                      ? FontWeight.w600
                                      : FontWeight.w400)
                                  .copyWith(
                                color: i == now
                                    ? AppColors.accentDeep
                                    : AppColors.textHint,
                              ),
                            ),
                          if (i == next && !cancelled)
                            Text(
                              'Up next',
                              style: tt.bodySmall
                                  ?.copyWith(color: AppColors.accentDeep),
                            ),
                          if (steps[i].note != null)
                            Text(steps[i].note!, style: tt.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A step's place in the timeline.
enum _Stage { done, now, next, later, error }

class _Dot extends StatelessWidget {
  const _Dot({required this.stage});

  final _Stage stage;

  @override
  Widget build(BuildContext context) {
    final filled = stage == _Stage.done ||
        stage == _Stage.now ||
        stage == _Stage.error;
    final colour = switch (stage) {
      _Stage.error => AppColors.statusError,
      _Stage.now => AppColors.accent,
      _Stage.done || _Stage.next => AppColors.accentDeep,
      _Stage.later => AppColors.border,
    };
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? colour : AppColors.surface,
        border: Border.all(color: colour, width: 2),
        // A halo marks where the order is now.
        boxShadow: stage == _Stage.now
            ? const [BoxShadow(color: AppColors.skyTint, spreadRadius: 4)]
            : null,
      ),
      child: filled
          ? Icon(
              stage == _Stage.error ? Icons.close : Icons.check,
              size: 12,
              color: AppColors.onAccent,
            )
          : stage == _Stage.next
              // A small centre dot: started towards, not reached.
              ? Center(
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.accentDeep,
                    ),
                  ),
                )
              : null,
    );
  }
}

// ------------------------------------------------------------------ items

class _ItemsCard extends ConsumerWidget {
  const _ItemsCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final all = ref.watch(myUnitsProvider).valueOrNull ?? const [];
    final ids = job.storageUnitIds.toSet();
    final units = [
      for (final unit in all)
        if (ids.contains(unit.id)) unit,
    ];
    final toPack = units
        .where((u) => u.status == StorageStatus.pendingPickup)
        .toList();
    final packing =
        job.type == JobType.pickup && job.status.isOpen && toPack.isNotEmpty;
    final photographed = toPack.where((u) => u.photoIds.isNotEmpty).length;
    // Until the driver arrives the client can still change what they send.
    final canAmend = canAmendPickup(job, PickupEditor.client);
    final monthly = units
        .where((u) => u.status != StorageStatus.cancelled)
        .fold<int>(0, (sum, u) => sum + u.monthlyRateZar);

    return _Card(
      title: 'Items in this order (${job.expectedUnitIds.length})',
      action: toPack.any((u) => u.qrCodeId.isNotEmpty)
          ? TextButton.icon(
              onPressed: () => LabelPrintDialog.show(
                context,
                units: units,
                preselected: {for (final u in toPack) u.id},
              ),
              icon: const Icon(Icons.print_outlined, size: 18),
              label: const Text('Print labels'),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (packing) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm + 4),
              decoration: const BoxDecoration(
                color: AppColors.skyTint,
                borderRadius: AppRadius.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Getting ready for pickup',
                    style: tt.titleSmall?.copyWith(color: AppColors.accentDeep),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '1. Stick a label on each item. No printer? Your driver '
                    'brings them.\n2. Tap each item to photograph it and '
                    'note what\'s inside.',
                    style: tt.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: AppRadius.pill,
                    child: LinearProgressIndicator(
                      value: photographed / toPack.length,
                      minHeight: 6,
                      backgroundColor: AppColors.surface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '$photographed of ${toPack.length} photographed',
                    style: tt.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm + 4),
          ],
          if (units.isEmpty)
            Text('The items will show here shortly.', style: tt.bodySmall)
          else
            for (final unit in units)
              _UnitRow(
                unit: unit,
                orderId: job.id,
                packing: packing,
                job: canAmend && unit.status == StorageStatus.pendingPickup
                    ? job
                    : null,
              ),
          if (canAmend)
            Align(
              alignment: Alignment.centerLeft,
              // No side padding: the icon lines up with the items above.
              child: TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => AddPickupItemsDialog.show(context,
                    job: job, editor: PickupEditor.client),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add items'),
              ),
            ),
          if (job.type == JobType.pickup && job.status.isOpen && monthly > 0)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                canAmend
                    ? '${formatZarMonthly(monthly)} for these items. Change '
                        'them until your driver arrives. Billing starts when '
                        'you sign at pickup.'
                    : '${formatZarMonthly(monthly)} for these items. Your '
                        'driver can still update the list before you sign.',
                style: tt.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _UnitRow extends ConsumerWidget {
  const _UnitRow({
    required this.unit,
    required this.orderId,
    required this.packing,
    this.job,
  });

  final StorageUnit unit;

  /// The order this row is on; the item opens under it.
  final String orderId;
  final bool packing;

  /// The pickup this item can still be changed on; null when it can't.
  final Job? job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final photos = ref.watch(clientUnitPhotosProvider(unit.id)).valueOrNull;
    final url = photos == null || photos.isEmpty
        ? null
        : photos.first.storageUrl;
    final hint = packing && unit.status == StorageStatus.pendingPickup
        ? (unit.photoIds.isEmpty
              ? 'Add photos'
              : '${unit.photoIds.length} photo${unit.photoIds.length == 1 ? '' : 's'}')
        : null;

    return InkWell(
      borderRadius: AppRadius.sm,
      onTap: () => context.go('/client/orders/$orderId/items/${unit.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: AppRadius.sm,
              child: SizedBox(
                width: 48,
                height: 48,
                child: url == null
                    ? const ColoredBox(
                        color: AppColors.surfaceContainer,
                        child: Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.textHint,
                          size: 22,
                        ),
                      )
                    : StorageImage(url, width: 48, height: 48),
              ),
            ),
            const SizedBox(width: AppSpacing.sm + 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    unit.label.isEmpty ? 'Storage unit' : unit.label,
                    style: tt.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      if (unit.qrCodeId.isNotEmpty) unit.qrCodeId,
                      if (hint != null) hint,
                    ].join(' · '),
                    style: tt.bodySmall?.copyWith(
                      color: hint == 'Add photos'
                          ? AppColors.accentDeep
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            // While packing every item is awaiting pickup — the photo hint
            // says more than the chip would.
            if (hint == null) StatusChip(status: unit.status.name, label: unit.statusLabel),
            if (job == null)
              const Icon(Icons.chevron_right, color: AppColors.textHint)
            else
              PopupMenuButton<String>(
                tooltip: 'Change this item',
                icon: const Icon(Icons.more_vert, color: AppColors.textHint),
                onSelected: (action) => action == 'size'
                    ? changePickupItemSize(context, ref, job: job!, unit: unit)
                    : removePickupItem(context, ref, job: job!, unit: unit),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'size', child: Text('Change size…')),
                  PopupMenuItem(value: 'remove', child: Text('Remove…')),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _SuppliesCard extends ConsumerWidget {
  const _SuppliesCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final prices = ref.watch(priceCatalogProvider);
    final boxes = job.emptyBoxes.entries.where((e) => e.value > 0).toList();
    return _Card(
      title: 'What we\'re bringing',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final box in boxes)
            _Line(
              label: 'Empty box — ${prices.box(box.key)?.label ?? box.key}',
              value: '× ${box.value}',
            ),
          for (final line in job.supplies)
            _Line(label: line.label, value: '× ${line.qty}'),
          if (boxes.isEmpty && job.supplies.isEmpty)
            Text('Your packing supplies.', style: tt.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Plus a QR label for each item on your pickup.',
            style: tt.bodySmall,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- details

class _DetailsCard extends ConsumerWidget {
  const _DetailsCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(businessSettingsProvider);
    final address = job.address;
    final where = [
      address.line1,
      if (address.line2?.isNotEmpty == true) address.line2!,
      address.city,
      address.postCode,
    ].where((part) => part.trim().isNotEmpty).join(', ');
    final driver = job.driverId != null && job.status.isOpen
        ? '${job.driverName ?? 'Your driver'} · E-ID ${staffRef(job.driverId!)}'
        : null;

    return _Card(
      title: 'Details',
      child: Column(
        children: [
          _Info(
            icon: Icons.event_outlined,
            label: 'When',
            value: job.scheduledDate == null
                ? 'To be confirmed'
                : '${_day.format(job.scheduledDate!)}\n'
                      '${settings.windowLabel(job.timeWindow)}',
          ),
          _Info(
            icon: Icons.location_on_outlined,
            label: job.type == JobType.pickup ? 'Collect from' : 'Deliver to',
            value: where.isEmpty ? '—' : where,
          ),
          if (driver != null)
            _Info(
              icon: Icons.badge_outlined,
              label: 'Your driver',
              value: '$driver\nCheck the E-ID on their card when they arrive.',
            ),
          if (job.accessNotes?.isNotEmpty == true)
            _Info(
              icon: Icons.key_outlined,
              label: 'Access',
              value: job.accessNotes!,
            ),
          if (job.notes?.isNotEmpty == true)
            _Info(
              icon: Icons.notes_outlined,
              label: 'Notes',
              value: job.notes!,
            ),
          if (job.helperHours > 0)
            _Info(
              icon: Icons.people_outline,
              label: 'Packing helper',
              value: '${job.helperHours} hours',
            ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.accentDeep),
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: tt.bodySmall),
                Text(value, style: tt.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------- contract

/// The driver sent the pickup's contract to this phone and is waiting: the
/// one thing to do now, so it sits above everything else.
class _SignContractCard extends StatelessWidget {
  const _SignContractCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final driver = job.driverName?.isNotEmpty == true
        ? job.driverName!
        : 'Your driver';
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.statusPastDueBg,
        borderRadius: AppRadius.md,
        border: Border.all(
            color: AppColors.statusPastDue.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.draw_outlined, color: AppColors.statusPastDue),
              const SizedBox(width: AppSpacing.sm),
              Text('ACTION NEEDED',
                  style: tt.labelSmall?.copyWith(
                      color: AppColors.statusPastDue,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5)),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('Sign your storage contract', style: tt.titleMedium),
          const SizedBox(height: 2),
          Text(
            '$driver sent it to your phone. Check the items and price, then '
            'sign.',
            style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () =>
                  context.push('/client/orders/${job.id}/contract'),
              icon: const Icon(Icons.description_outlined),
              label: const Text('Review and sign'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Who signed the pickup's contract, when, and (once filed) its PDF.
class _ContractCard extends ConsumerWidget {
  const _ContractCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final clientAt = job.clientSignedAt!;
    final driverAt = job.driverSignedAt;
    final client = job.recipientName?.isNotEmpty == true
        ? job.recipientName!
        : 'You';
    final where = job.clientSignedOn == SignedOn.clientPhone
        ? 'on your phone'
        : 'on the driver\'s phone';
    return _Card(
      title: 'Storage contract',
      action: StatusChip(
        status: driverAt != null ? 'completed' : 'pending',
        label: driverAt != null ? 'Signed' : 'Awaiting driver',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Info(
            icon: Icons.draw_outlined,
            label: 'Signed by $client',
            value: '${_time.format(clientAt)} · $where',
          ),
          _Info(
            icon: Icons.verified_user_outlined,
            label: 'Countersigned for StrongBox',
            value: driverAt == null
                ? 'Your driver countersigns next.'
                : '${job.driverSignerName ?? job.driverName ?? 'Driver'}'
                      ' · ${_time.format(driverAt)}',
          ),
          if (job.contractPath?.isNotEmpty == true) ...[
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => openDocument(context, ref, job.contractPath!),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Contract PDF'),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Text(
            job.contractPath != null
                ? 'A copy was emailed to you.'
                : driverAt != null
                ? 'Your signed copy is being prepared and will be emailed '
                      'to you.'
                : 'You\'ll get a signed copy by email once your driver '
                      'countersigns.',
            style: tt.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// What the order costs and where it's billed: its once-off charges and,
/// once signed for, the invoice it started — status, Pay now, the PDF and
/// (once paid) the receipt.
class _InvoiceCard extends ConsumerWidget {
  const _InvoiceCard({required this.job, required this.invoice});

  final Job job;
  final Invoice? invoice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    // The lines the invoice shows (collection and return delivery
    // separately); older jobs only list their supplies.
    final itemised = job.itemisedCharges;
    final invoice = this.invoice;
    final client = ref.watch(currentClientProvider).valueOrNull;
    final now = DateTime.now();
    final status = invoice == null ? null : invoiceStatus(invoice, now);
    return _Card(
      title: invoice == null ? 'Once-off charges' : 'Invoice',
      action: status == null
          ? null
          : StatusChip(status: status.chip, label: status.label),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (invoice != null) ...[
            _Line(
              label: invoice.reference,
              value: formatZarExact(invoice.amount),
              bold: true,
            ),
            Text(_invoiceNote(invoice, now),
                style: tt.bodySmall?.copyWith(
                    color: invoice.isOverdue(now)
                        ? AppColors.statusError
                        : AppColors.textSecondary)),
            if (invoice.isOpen && invoice.amount > 0) ...[
              const SizedBox(height: AppSpacing.sm + 4),
              PayNowButton(invoice: invoice),
            ],
            if (client != null) ...[
              const SizedBox(height: AppSpacing.sm),
              InvoiceDocumentButtons(invoice: invoice, client: client),
            ],
            if (job.onceOffZar > 0) ...[
              const Divider(height: AppSpacing.lg),
              Text('Once-off charges on it', style: tt.titleSmall),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
          if (job.onceOffZar > 0 && itemised.isNotEmpty)
            for (final line in itemised)
              _Line(label: line.label, value: formatZar(line.amountZar))
          else if (job.onceOffZar > 0)
            for (final line in job.supplies)
              _Line(
                label: '${line.label} × ${line.qty}',
                value: formatZar(line.unitZar * line.qty),
              ),
          if (job.onceOffZar > 0) ...[
            const Divider(height: AppSpacing.lg),
            _Line(
              label: 'Total once-off',
              value: formatZar(job.onceOffZar),
              bold: invoice == null,
            ),
          ],
          if (invoice == null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              job.invoicedIn != null
                  ? 'Billed — the invoice is on your Billing page.'
                  : job.type == JobType.pickup
                  ? 'On your first invoice, issued when you sign for the '
                        'pickup and emailed to you.'
                  : itemised.isNotEmpty
                  ? 'Billed on your next invoice once the job is done.'
                  : 'Transport both ways and any packing help. On your next '
                      'invoice after the job.',
              style: tt.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  static String _invoiceNote(Invoice invoice, DateTime now) =>
      switch (invoice.status) {
        PaymentStatus.paid => [
          if (invoice.paidAt != null) 'Paid ${_day.format(invoice.paidAt!)}',
          paymentMethodLabel(invoice),
          if (invoice.receiptNumber != null)
            'receipt ${invoice.receiptNumber}',
        ].join(' · '),
        PaymentStatus.voided => invoice.voidReason?.isNotEmpty == true
            ? 'Voided — ${invoice.voidReason}'
            : 'Voided — nothing to pay.',
        PaymentStatus.uncollectible => 'Written off — contact us.',
        PaymentStatus.open => invoice.dueAt == null
            ? 'Pay online or by EFT quoting the reference.'
            : '${invoice.isOverdue(now) ? 'Overdue since' : 'Due'} '
                  '${_day.format(invoice.dueAt!)} · pay online or by EFT '
                  'quoting the reference.',
      };
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final style = bold ? tt.titleSmall : tt.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- cancel

/// "Change of plans?" — the client cancels their pickup or delivery until
/// the driver starts it. Shown only while [canCancelOrder] allows it.
class _CancelOrderCard extends ConsumerStatefulWidget {
  const _CancelOrderCard({required this.job});

  final Job job;

  @override
  ConsumerState<_CancelOrderCard> createState() => _CancelOrderCardState();
}

class _CancelOrderCardState extends ConsumerState<_CancelOrderCard> {
  bool _busy = false;

  String get _kind => widget.job.type.label.toLowerCase();

  Future<void> _cancel() async {
    final job = widget.job;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _CancelOrderDialog(job: job),
    );
    if (reason == null || !mounted) return; // kept the order
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(orderCancellationProvider.notifier)
          .cancel(job, reason: reason);
      messenger.showSnackBar(
        SnackBar(content: Text('${job.type.label} ${jobRef(job)} cancelled.')),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is AppException
                ? error.message
                : 'Could not cancel the order: $error',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return _Card(
      title: 'Change of plans?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.job.type == JobType.delivery
                ? 'You can cancel this delivery until your driver starts '
                      'loading it.'
                : 'You can cancel this pickup until your driver sets off.',
            style: tt.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          DestructiveButton(
            label: _busy ? 'Cancelling…' : 'Cancel $_kind',
            icon: Icons.event_busy_outlined,
            fullWidth: true,
            onPressed: _busy ? null : _cancel,
          ),
        ],
      ),
    );
  }
}

/// Confirms the cancellation and takes an optional reason. Pops the reason
/// ('' when none) to cancel, or null to keep the order.
class _CancelOrderDialog extends StatefulWidget {
  const _CancelOrderDialog({required this.job});

  final Job job;

  @override
  State<_CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<_CancelOrderDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.job.type.label.toLowerCase();
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.md),
      title: Text('Cancel this $kind?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${jobRef(widget.job)} · ${cancelOrderEffect(widget.job)}'),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _reason,
            maxLines: 2,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'Reason (optional)',
              hintText: 'Let us know why, if you like.',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Keep $kind'),
        ),
        DestructiveButton(
          label: 'Cancel $kind',
          onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
        ),
      ],
    );
  }
}

/// The paired order (a pickup's supply drop-off, or the other way round).
class _LinkedOrder extends ConsumerWidget {
  const _LinkedOrder({required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final linked = ref.watch(myOrderProvider(jobId));
    if (linked == null) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          linked.type == JobType.supplyDrop
              ? 'Your supplies arrive first'
              : 'The pickup these supplies are for',
          style: tt.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        OrderTile(job: linked),
      ],
    );
  }
}
