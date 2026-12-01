import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/currency.dart';
import '../../../core/utils/public_ref.dart';
import '../../../core/widgets/status_chip.dart';
import '../../billing/utils/invoice_status.dart';
import '../providers/client_providers.dart';
import '../utils/client_orders.dart';
import 'order_tile.dart';

/// The client's latest order at a glance — what, when, where it's at, what
/// it costs each month and once-off, and how its invoice stands — with a
/// link to the order. Renders nothing before the first order.
class LatestOrderCard extends ConsumerWidget {
  const LatestOrderCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(myJobsProvider).valueOrNull ?? const [];
    final job = latestOrder(jobs);
    if (job == null) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    final units = ref.watch(myUnitsProvider).valueOrNull ?? const [];
    final invoices = ref.watch(myInvoicesProvider).valueOrNull ?? const [];
    final invoice = invoiceForOrder(job, invoices);
    final billed = invoice == null
        ? null
        : invoiceStatus(invoice, DateTime.now());
    final (icon, bg, fg) = orderTypeStyle(job.type);

    // A pickup's monthly price: what was signed for, or what's booked.
    final counted = {
      ...(job.scannedUnitIds.isNotEmpty
          ? job.scannedUnitIds
          : job.expectedUnitIds),
    };
    final monthly = job.type == JobType.pickup
        ? units
            .where((u) => counted.contains(u.id))
            .fold<int>(0, (sum, u) => sum + u.monthlyRateZar)
        : 0;
    final when = job.scheduledDate == null
        ? jobRef(job)
        : '${jobRef(job)} · '
            '${DateFormat('EEE d MMM y').format(job.scheduledDate!)}';

    Widget fact(String label, String value) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: tt.bodySmall
                      ?.copyWith(color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              Text(value, style: tt.titleSmall),
            ],
          ),
        );

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: AppRadius.md,
        onTap: () => context.go('/client/orders/${job.id}'),
        child: Ink(
          padding: EdgeInsets.all(context.cardPadding),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: AppRadius.md,
            boxShadow: AppShadow.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('LATEST ORDER',
                  style: tt.labelSmall?.copyWith(
                      color: AppColors.accentDeep, letterSpacing: 1)),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration:
                        BoxDecoration(color: bg, borderRadius: AppRadius.sm),
                    child: Icon(icon, color: fg, size: 22),
                  ),
                  const SizedBox(width: AppSpacing.sm + 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(orderTitle(job),
                            style: tt.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        Text(when,
                            style: tt.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textHint),
                ],
              ),
              const SizedBox(height: AppSpacing.sm + 4),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  StatusChip(
                      status: job.status.name, label: orderStatusLabel(job)),
                  if (billed != null)
                    StatusChip(
                        status: billed.chip,
                        label: 'Invoice ${billed.label.toLowerCase()}'),
                ],
              ),
              if (monthly > 0 || job.onceOffZar > 0) ...[
                const Divider(height: AppSpacing.lg),
                Row(
                  children: [
                    if (monthly > 0)
                      fact('Storage', formatZarMonthly(monthly)),
                    if (job.onceOffZar > 0)
                      fact('Once-off', formatZar(job.onceOffZar)),
                    if (invoice != null)
                      fact('Invoice', formatZarExact(invoice.amount)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
