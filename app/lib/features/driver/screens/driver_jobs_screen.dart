import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/business_settings_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/enums/app_enums.dart';
import '../../../core/models/job.dart';
import '../../../core/widgets/mobile_page.dart';
import '../../../core/widgets/segmented_tabs.dart';
import '../../admin/providers/clients_providers.dart';
import '../providers/driver_jobs_providers.dart';
import '../utils/job_address.dart';
import '../widgets/driver_shell.dart';
import '../../notifications/widgets/important_alerts.dart';
import '../../notifications/widgets/push_permission_banner.dart';

/// Driver's daily job list. Design: driver_portal_jobs/screen.png.
class DriverJobsScreen extends ConsumerStatefulWidget {
  const DriverJobsScreen({super.key});

  @override
  ConsumerState<DriverJobsScreen> createState() => _DriverJobsScreenState();
}

class _DriverJobsScreenState extends ConsumerState<DriverJobsScreen> {
  bool _today = true;

  @override
  Widget build(BuildContext context) {
    final jobs = _today
        ? ref.watch(driverTodayJobsProvider)
        : ref.watch(driverUpcomingJobsProvider);
    final overdue = ref.watch(driverOverdueJobsProvider);
    final clientNames = ref.watch(clientNamesProvider);
    final textTheme = Theme.of(context).textTheme;

    return MobilePage(
      title: 'Jobs',
      largeTitle: true,
      actions: const [DriverNotificationBell()],
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Scan a label',
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        onPressed: () => context.push('/driver/scan'),
        child: const Icon(Icons.qr_code_scanner),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ImportantAlerts(inboxRoute: '/driver/notifications'),
          const PushPermissionBanner(onHome: true),
          SegmentedTabs<bool>(
            segments: const [(true, 'Today'), (false, 'Upcoming')],
            selected: _today,
            onChanged: (value) => setState(() => _today = value),
          ),
          const SizedBox(height: 16),
          if (_today && overdue.isNotEmpty) ...[
            Text('OVERDUE — STILL TO FINISH',
                style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: AppColors.statusError)),
            const SizedBox(height: 8),
            _buildList(overdue, clientNames, textTheme, showDate: true),
            const SizedBox(height: 16),
          ],
          _buildList(jobs, clientNames, textTheme, showDate: !_today),
        ],
      ),
    );
  }

  Widget _buildList(
      List<Job> jobs, Map<String, String> clientNames, TextTheme tt,
      {bool showDate = false}) {
    if (jobs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: Column(
          children: [
            const Icon(Icons.event_available_outlined,
                size: 48, color: AppColors.border),
            const SizedBox(height: 12),
            Text(
              _today
                  ? 'No jobs scheduled for today.'
                  : 'No upcoming jobs.',
              style: tt.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(children: [
      for (final (index, job) in jobs.indexed)
        _JobCard(
          job: job,
          stopNumber: index + 1,
          clientName: jobClientName(job, clientNames),
          showDate: showDate,
        ),
    ]);
  }
}

class _JobCard extends ConsumerWidget {
  const _JobCard({
    required this.job,
    required this.stopNumber,
    required this.clientName,
    this.showDate = false,
  });

  final Job job;
  final int stopNumber;
  final String clientName;

  /// Upcoming and overdue jobs say which day; today's say which stop.
  final bool showDate;

  Future<void> _openMaps(String query) async {
    final uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final delivery = job.type == JobType.delivery;
    final supplyRun = job.type == JobType.supplyDrop;
    final inProgress = job.status == JobStatus.inProgress;
    final settings = ref.watch(businessSettingsProvider);

    final address = jobAddressLine(job);

    // Fill and shadow on the Ink, under the InkWell, so the press shows.
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          // Over the list, so back returns to it as it was.
          onTap: () => context.push('/driver/jobs/${job.id}'),
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [AppTheme.cardShadow],
            ),
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: delivery
                        ? AppColors.statusSuccessBg
                        : AppColors.skyTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    supplyRun ? 'Supplies drop-off' : job.type.label,
                    style: tt.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: delivery
                          ? AppColors.statusSuccess
                          : AppColors.accentDeep,
                    ),
                  ),
                ),
                const Spacer(),
                // Bookings are for a window, not a time of day.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(settings.windowRange(job.timeWindow),
                        style: tt.titleMedium),
                    Text(
                        showDate && job.scheduledDate != null
                            ? '${job.timeWindow.title} · '
                                '${DateFormat('EEE d MMM').format(job.scheduledDate!)}'
                            : '${job.timeWindow.title} · Stop #$stopNumber',
                        style: tt.bodySmall),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(clientName, style: tt.headlineSmall?.copyWith(fontSize: 18)),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 16, color: AppColors.accentDeep),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    address.isNotEmpty
                        ? address
                        : job.notes?.isNotEmpty == true
                            ? job.notes!
                            : 'Address on the job',
                    style: tt.bodyMedium
                        ?.copyWith(color: AppColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                const Icon(Icons.inventory_2_outlined,
                    size: 18, color: AppColors.navy),
                const SizedBox(width: 6),
                Text(
                    supplyRun
                        ? '${job.supplyItemCount} supplies'
                        : '${job.expectedUnitIds.length} '
                            '${job.expectedUnitIds.length == 1 ? 'item' : 'items'}',
                    style: tt.bodyMedium),
                const Spacer(),
                _DriverStatusChip(status: job.status),
              ],
            ),
            if (inProgress) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () =>
                      _openMaps(address.isEmpty ? clientName : address),
                  icon: const Icon(Icons.navigation_outlined, size: 18),
                  label: const Text('Start Navigation'),
                ),
              ),
            ],
          ],
        ),
          ),
        ),
      ),
    );
  }
}

/// Small dotted status chip variant used on driver job cards.
class _DriverStatusChip extends StatelessWidget {
  const _DriverStatusChip({required this.status});

  final JobStatus status;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final (label, color) = switch (status) {
      JobStatus.inProgress => ('In Progress', AppColors.statusWarning),
      JobStatus.collected => ('Collected — to facility', AppColors.statusWarning),
      JobStatus.completed => ('Completed', AppColors.statusSuccess),
      JobStatus.cancelled => ('Cancelled', AppColors.statusError),
      JobStatus.assigned ||
      JobStatus.scheduled =>
        ('Ready to start', AppColors.textSecondary),
      _ => ('Pending', AppColors.textSecondary),
    };

    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: tt.bodySmall?.copyWith(color: color)),
      ],
    );
  }
}
