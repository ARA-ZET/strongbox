import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/contract_terms.g.dart';
import '../../../core/enums/app_enums.dart';
import '../../../core/models/job.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/currency.dart';
import '../../../core/utils/public_ref.dart';
import '../../driver/utils/job_address.dart';

/// The pickup's storage contract as the client reads it before signing —
/// on the driver's phone or their own: who and where, each item collected
/// with its monthly price, the totals, the once-off charges, the key terms
/// ([ContractTerms], the same text the signed PDF records) and what their
/// signature accepts.
class ContractSummary extends StatelessWidget {
  const ContractSummary({
    super.key,
    required this.job,
    required this.units,
    required this.clientName,
  });

  final Job job;

  /// The units being stored: scanned on this pickup (not those marked
  /// not collected).
  final List<StorageUnit> units;
  final String clientName;

  /// What is signed for: what the driver scanned, in manifest order.
  static List<StorageUnit> collected(Job job, List<StorageUnit> manifest) {
    final scanned = job.scannedUnitIds.toSet();
    return [
      for (final unit in manifest)
        if (scanned.contains(unit.id)) unit,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final monthly = units.fold<int>(0, (sum, u) => sum + u.monthlyRateZar);
    final charges = job.itemisedCharges;
    final address = jobAddressLine(job);
    final date = DateFormat('d MMMM y').format(DateTime.now());

    Widget row(String left, String right, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(left, style: style ?? tt.bodyMedium)),
              const SizedBox(width: AppSpacing.sm),
              Text(right, style: style ?? tt.bodyMedium),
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(ContractTerms.title.toUpperCase(),
              style: tt.labelSmall?.copyWith(
                  color: AppColors.accentDeep, letterSpacing: 1)),
          const SizedBox(height: AppSpacing.xs),
          Text('StrongBox Logistics and $clientName',
              style: tt.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            [
              'Order ${jobRef(job)}',
              date,
              if (address.isNotEmpty) 'collected from $address',
            ].join(' · '),
            style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const Divider(height: AppSpacing.lg),
          Text('Items to store (${units.length})', style: tt.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          for (final unit in units)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(unit.label.isEmpty ? 'Box' : unit.label,
                            style: tt.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600)),
                        Text(
                          [
                            unit.displayCode,
                            if (unit.sizeLabel.isNotEmpty) unit.sizeLabel,
                            if (unit.condition != null) unit.condition!.label,
                          ].join(' · '),
                          style: tt.bodySmall?.copyWith(
                              color: unit.condition == UnitCondition.damaged
                                  ? AppColors.statusError
                                  : AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                      unit.monthlyRateZar > 0
                          ? formatZarMonthly(unit.monthlyRateZar)
                          : '—',
                      style: tt.bodyMedium),
                ],
              ),
            ),
          const Divider(height: AppSpacing.md),
          row('Storage, every month', formatZarMonthly(monthly),
              style: tt.titleSmall),
          if (charges.isNotEmpty)
            for (final line in charges)
              row(line.label, formatZar(line.amountZar))
          else if (job.onceOffZar > 0)
            row('Pickup and extras, once-off', formatZar(job.onceOffZar)),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Your first invoice — ${formatZar(monthly + job.onceOffZar)} — '
            'is issued when you sign, and storage renews monthly from today.',
            style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          const Divider(height: AppSpacing.lg),
          Text('Key terms', style: tt.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          for (final (heading, body) in ContractTerms.terms)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '$heading. ',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  TextSpan(text: body),
                ]),
                style: tt.bodySmall?.copyWith(color: AppColors.textPrimary),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.xs),
            padding: const EdgeInsets.all(AppSpacing.sm + 4),
            decoration: const BoxDecoration(
              color: AppColors.skyTint,
              borderRadius: AppRadius.sm,
            ),
            child: Text(ContractTerms.acceptance,
                style: tt.bodySmall?.copyWith(color: AppColors.textPrimary)),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero, minimumSize: const Size(0, 44)),
              onPressed: () => launchUrl(Uri.parse(ContractTerms.termsUrl),
                  mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(
                  'Full Terms of Service (version ${ContractTerms.version})'),
            ),
          ),
        ],
      ),
    );
  }
}
