import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/price_notice.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/currency.dart';
import 'invoice_documents.dart';

/// A client's price notices on Billing: what changes, from when, and the
/// notice letter. Notices whose changes have all started more than a month
/// ago drop off — the invoices show those prices by then.
class PriceNoticeCard extends ConsumerWidget {
  const PriceNoticeCard({super.key, required this.notices, this.now});

  final List<PriceNotice> notices;

  /// For tests; defaults to the clock.
  final DateTime? now;

  /// The notices still worth showing at [now].
  static List<PriceNotice> current(List<PriceNotice> notices, DateTime now) {
    final cutoff = now.subtract(const Duration(days: 31));
    return notices.where((notice) {
      final last = notice.changes
          .map((line) => line.effectiveFrom)
          .whereType<DateTime>()
          .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
      return last == null
          ? (notice.issuedAt ?? now).isAfter(cutoff)
          : last.isAfter(cutoff);
    }).toList();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = current(notices, now ?? DateTime.now());
    if (shown.isEmpty) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    final day = DateFormat('d MMM y');

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.statusPastDueBg,
        borderRadius: AppRadius.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, notice) in shown.indexed) ...[
            if (index > 0) const Divider(height: AppSpacing.lg),
            Text(
              notice.isWithdrawal
                  ? 'A price change is cancelled'
                  : notice.effectiveFrom == null
                  ? 'Price change'
                  : 'Price change from '
                        '${day.format(notice.effectiveFrom!.toLocal())}',
              style: tt.titleSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              notice.isWithdrawal
                  ? "A change we told you about won't happen. Your prices "
                        'stay as they are.'
                  : '${notice.changes.length} '
                        '${notice.changes.length == 1 ? 'item' : 'items'}: '
                        '${formatZar(notice.currentMonthlyZar)} a month now, '
                        '${formatZar(notice.newMonthlyZar)} once the new '
                        'prices start. Each item changes at its own payment '
                        'date.',
              style: tt.bodyMedium,
            ),
            if (!notice.isWithdrawal) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                "No minimum term: ask for an item back before its new price "
                'starts and you won\'t pay it.',
                style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
            ],
            if (notice.pdfPath != null && notice.pdfPath!.isNotEmpty)
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => openDocument(context, ref, notice.pdfPath!),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: Text('Notice ${notice.reference}'),
              ),
          ],
        ],
      ),
    );
  }
}
