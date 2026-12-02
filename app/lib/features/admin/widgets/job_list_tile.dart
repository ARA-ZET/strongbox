import 'package:flutter/material.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/models/job.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/utils/public_ref.dart';
import '../../../core/widgets/status_chip.dart';

/// A job as one row on a phone, where the jobs table would be cut off at
/// the right edge. What an admin scans for comes first — the client and the
/// status — then the type, reference and when, then the driver.
class JobListTile extends StatelessWidget {
  const JobListTile({
    super.key,
    required this.job,
    required this.clientName,
    required this.driverName,
    required this.when,
    required this.onTap,
  });

  final Job job;
  final String clientName;

  /// Null while no driver is assigned.
  final String? driverName;

  /// Day and/or booked time window, already formatted.
  final String when;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary =
        textTheme.bodySmall?.copyWith(color: AppColors.textSecondary);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.skyTint,
                borderRadius: AppRadius.md,
              ),
              child: Icon(
                switch (job.type) {
                  JobType.pickup => Icons.move_to_inbox_outlined,
                  JobType.delivery => Icons.local_shipping_outlined,
                  JobType.supplyDrop => Icons.inventory_2_outlined,
                },
                size: 20,
                color: AppColors.accentDeep,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          clientName,
                          style:
                              textTheme.bodyMedium?.weight(FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Admin's view of "awaiting confirmation": theirs
                      // to confirm (and short enough to leave the name).
                      StatusChip(
                        status: job.status.name,
                        label: job.status == JobStatus.pendingConfirmation
                            ? 'To confirm'
                            : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [job.type.label, jobRef(job), if (when.isNotEmpty) when]
                        .join(' · '),
                    style: secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    driverName ?? 'No driver yet',
                    style: driverName == null
                        ? secondary?.copyWith(color: AppColors.statusWarning)
                        : secondary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppColors.textHint),
          ],
        ),
      ),
    );
  }
}
