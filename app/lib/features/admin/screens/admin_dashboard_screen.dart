import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/enums/app_enums.dart';
import '../../../core/models/audit_event.dart';
import '../../../core/models/job.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/providers/business_settings_provider.dart';
import '../../../core/utils/relative_time.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/summary_card.dart';
import '../providers/clients_providers.dart';
import '../providers/dashboard_providers.dart';
import '../providers/jobs_providers.dart';
import '../providers/notifications_providers.dart';
import '../../../core/widgets/table_scroll.dart';
import '../../../core/utils/public_ref.dart';
import '../../../core/widgets/stat_grid.dart';
import '../../notifications/widgets/important_alerts.dart';
import '../../notifications/widgets/push_permission_banner.dart';
import '../widgets/job_list_tile.dart';

/// Admin landing page: alert banner, summary counts, today's jobs table and
/// the recent activity feed. Design: admin_portal_dashboard/screen.png.
class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth > 900;
      final padding = EdgeInsets.all(desktop ? 24 : 16);

      return SingleChildScrollView(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banners carry their own bottom gap, so an empty queue leaves
            // no blank band above the stats.
            const ImportantAlerts(inboxRoute: '/admin/notifications'),
            const PushPermissionBanner(onHome: true),
            const _UnlinkedQrBanner(),
            const _ActionQueue(),
            const _BackFromDeliveryCard(),
            _SummaryRow(desktop: desktop),
            const SizedBox(height: 24),
            if (desktop)
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 65, child: _TodaysJobsCard()),
                  SizedBox(width: 24),
                  Expanded(flex: 35, child: _RecentActivityCard()),
                ],
              )
            else ...const [
              _TodaysJobsCard(),
              SizedBox(height: 24),
              _RecentActivityCard(),
            ],
          ],
        ),
      );
    });
  }
}

// ------------------------------------------------------------------ banner

class _UnlinkedQrBanner extends ConsumerWidget {
  const _UnlinkedQrBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unlinkedQrCountProvider).valueOrNull ?? 0;
    if (count == 0) return const SizedBox.shrink();

    final textTheme = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.statusWarningBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded,
              color: AppColors.statusWarning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count QR labels aren\'t linked to a box yet. Link them to '
              'keep tracking.',
              style: textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: () => context.go('/admin/qr'),
            child: const Text('Resolve'),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ action queue

/// What ops must act on now, stage by stage: client bookings and delivery
/// requests to confirm, confirmed jobs with no driver yet, and pickups
/// heading to the facility to be received. Each row opens its job.
class _ActionQueue extends ConsumerWidget {
  const _ActionQueue();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toConfirm = ref.watch(jobsToConfirmProvider);
    final toDispatch = ref.watch(jobsToDispatchProvider);
    final toReceive = ref.watch(jobsToReceiveProvider);
    if (toConfirm.isEmpty && toDispatch.isEmpty && toReceive.isEmpty) {
      return const SizedBox.shrink();
    }
    final clientNames = ref.watch(clientNamesProvider);
    final tt = Theme.of(context).textTheme;
    final day = DateFormat('EEE d MMM');

    void open(JobStatus status) {
      final filter = ref.read(jobsFilterStateProvider);
      ref
          .read(jobsFilterStateProvider.notifier)
          .update(filter.copyWith(status: status.name));
      context.go('/admin/jobs');
    }

    Widget card(String title, IconData icon, List<Job> jobs, JobStatus status,
            String cta) =>
        Container(
          margin: const EdgeInsets.only(bottom: 16),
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
                children: [
                  Icon(icon, color: AppColors.accentDeep),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('$title (${jobs.length})',
                        style: tt.titleMedium),
                  ),
                  TextButton(onPressed: () => open(status), child: Text(cta)),
                ],
              ),
              for (final job in jobs.take(5))
                InkWell(
                  onTap: () => context.go('/admin/jobs?job=${job.id}'),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${jobRef(job)} · ${job.type.label} · '
                          '${clientNames[job.clientId] ?? 'Client'}',
                          style: tt.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        job.scheduledDate == null
                            ? ''
                            : day.format(job.scheduledDate!),
                        style: tt.bodySmall,
                      ),
                    ],
                  ),
                  ),
                ),
            ],
          ),
        );

    return Column(
      children: [
        if (toConfirm.isNotEmpty)
          card('Bookings to confirm', Icons.fact_check_outlined, toConfirm,
              JobStatus.pendingConfirmation, 'Review'),
        if (toDispatch.isNotEmpty)
          card('Confirmed — needs a driver', Icons.person_add_alt_outlined,
              toDispatch, JobStatus.scheduled, 'Assign'),
        if (toReceive.isNotEmpty)
          card('Collected — arriving at the facility', Icons.warehouse_outlined,
              toReceive, JobStatus.collected, 'View'),
      ],
    );
  }
}

// ----------------------------------------------------- back from delivery

/// Items that went out for delivery and came back on the truck (the
/// delivery was cancelled or rebooked). They read "Out for delivery" until
/// someone sees them back on the shelf and checks them in here.
class _BackFromDeliveryCard extends ConsumerStatefulWidget {
  const _BackFromDeliveryCard();

  @override
  ConsumerState<_BackFromDeliveryCard> createState() =>
      _BackFromDeliveryCardState();
}

class _BackFromDeliveryCardState extends ConsumerState<_BackFromDeliveryCard> {
  final _busy = <String>{};

  Future<void> _checkIn(List<StorageUnit> units) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy.addAll(units.map((u) => u.id)));
    try {
      await ref
          .read(jobMutationsProvider.notifier)
          .checkBackIn([for (final u in units) u.id]);
    } catch (error) {
      messenger.showSnackBar(
          SnackBar(content: Text('Could not check in: $error')));
    } finally {
      if (mounted) setState(() => _busy.removeAll(units.map((u) => u.id)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final units = ref.watch(unitsBackFromDeliveryProvider);
    if (units.isEmpty) return const SizedBox.shrink();
    final clientNames = ref.watch(clientNamesProvider);
    final tt = Theme.of(context).textTheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
            children: [
              const Icon(Icons.assignment_return_outlined,
                  color: AppColors.accentDeep),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Back from a delivery — check in (${units.length})',
                    style: tt.titleMedium),
              ),
              if (units.length > 1)
                TextButton(
                  onPressed: _busy.isNotEmpty ? null : () => _checkIn(units),
                  child: const Text('Check all in'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'These came back on the truck. Check each one in once it is '
            'back on the shelf.',
            style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
          for (final unit in units.take(10))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        unit.displayCode,
                        if (unit.label.isNotEmpty) unit.label,
                        clientNames[unit.clientId] ?? 'Client',
                      ].join(' · '),
                      style: tt.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton(
                    onPressed: _busy.contains(unit.id)
                        ? null
                        : () => _checkIn([unit]),
                    child: const Text('Check in'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- summary cards

class _SummaryRow extends ConsumerWidget {
  const _SummaryRow({required this.desktop});

  final bool desktop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = ref.watch(unitsInStorageCountProvider);
    final active = ref.watch(activeJobsTodayCountProvider);
    final pickupsCount = ref.watch(pendingPickupsCountProvider);
    final deliveries = ref.watch(pendingDeliveriesCountProvider);

    final cards = [
      SummaryCard(
        icon: Icons.inventory_2_outlined,
        value: '$units',
        label: 'Units in storage',
      ),
      SummaryCard(
        icon: Icons.assignment_outlined,
        value: '$active',
        label: 'Active jobs today',
      ),
      SummaryCard(
        icon: Icons.upload_outlined,
        value: '$pickupsCount',
        // Confirmed but no driver yet — not bookings still to confirm, and
        // not units "awaiting pickup".
        label: 'Pickups needing a driver',
        trend: pickupsCount > 3 ? 'High priority' : null,
        trendPositive: false,
      ),
      SummaryCard(
        icon: Icons.local_shipping_outlined,
        value: '$deliveries',
        label: 'Deliveries needing a driver',
      ),
    ];

    return StatGrid(
      columns: desktop ? cards.length : 2,
      spacing: desktop ? 24 : 16,
      children: cards,
    );
  }
}

// -------------------------------------------------------- today's jobs card

class _TodaysJobsCard extends ConsumerStatefulWidget {
  const _TodaysJobsCard();

  @override
  ConsumerState<_TodaysJobsCard> createState() => _TodaysJobsCardState();
}

class _TodaysJobsCardState extends ConsumerState<_TodaysJobsCard> {
  int _visibleRows = 10;

  @override
  Widget build(BuildContext context) {
    final jobs = ref.watch(todaysJobsProvider);
    final clientNames = ref.watch(clientNamesProvider);
    final driverNames = ref.watch(driverNamesProvider);
    final settings = ref.watch(businessSettingsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [AppTheme.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.all(context.isCompact ? 16 : 20),
            child: Row(
              children: [
                Expanded(
                  child: Text("Today's jobs", style: textTheme.headlineSmall),
                ),
                if (context.isCompact)
                  IconButton(
                    tooltip: 'Filter',
                    onPressed: () => context.go('/admin/jobs'),
                    icon: const Icon(Icons.filter_list),
                  )
                else
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    onPressed: () => context.go('/admin/jobs'),
                    icon: const Icon(Icons.filter_list, size: 18),
                    label: const Text('Filter'),
                  ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: () => context.go('/admin/jobs/new'),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('New job'),
                ),
              ],
            ),
          ),
          _buildTable(jobs, clientNames, driverNames, settings),
        ],
      ),
    );
  }

  Widget _buildTable(
    List<Job> jobs,
    Map<String, String> clientNames,
    Map<String, String> driverNames,
    BusinessSettings settings,
  ) {
    final textTheme = Theme.of(context).textTheme;

    if (jobs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Text(
          'No jobs scheduled for today.',
          style:
              textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      );
    }

    final visible = jobs.take(_visibleRows).toList();

    return Column(
      children: [
        if (context.isCompact)
          Column(
            children: [
              for (final (i, job) in visible.indexed) ...[
                const Divider(height: 1),
                JobListTile(
                  job: job,
                  // Never show a Firebase id on screen.
                  clientName: clientNames[job.clientId] ?? 'Client',
                  driverName:
                      job.driverId == null ? null : driverNames[job.driverId],
                  when: settings.windowLabel(job.timeWindow),
                  onTap: () => context.go('/admin/jobs?job=${job.id}'),
                ),
                if (i == visible.length - 1) const Divider(height: 1),
              ],
            ],
          )
        else
        TableScroll(
  minWidth: 640,
  child: Column(
              children: [
                Container(
                  color: AppColors.surfaceContainer,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  child: Row(
                    children: [
                      _headerCell('CLIENT', flex: 3),
                      _headerCell('TYPE', flex: 2),
                      _headerCell('DRIVER', flex: 3),
                      _headerCell('TIME', flex: 2),
                      _headerCell('STATUS', flex: 2),
                    ],
                  ),
                ),
                for (final job in visible)
                  _JobRow(
                    job: job,
                    // Never show a Firebase id on screen.
                    clientName: clientNames[job.clientId] ?? 'Client',
                    driverName:
                        job.driverId == null ? null : driverNames[job.driverId],
                    window: settings.windowLabel(job.timeWindow),
                  ),
              ],
            ),
),
        if (jobs.length > _visibleRows)
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextButton(
              onPressed: () => setState(() => _visibleRows += 10),
              child: const Text('Load more'),
            ),
          )
        else
          const SizedBox(height: 12),
      ],
    );
  }

  Widget _headerCell(String label, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}

class _JobRow extends StatefulWidget {
  const _JobRow({
    required this.job,
    required this.clientName,
    required this.driverName,
    required this.window,
  });

  final Job job;
  final String clientName;
  final String? driverName;

  /// Booked time window — jobs carry a window, not a clock time.
  final String window;

  @override
  State<_JobRow> createState() => _JobRowState();
}

class _JobRowState extends State<_JobRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final job = widget.job;
    final pickup = job.type == JobType.pickup;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: () => context.go('/admin/jobs?job=${job.id}'),
        child: Container(
          color: _hovered ? AppColors.surfaceContainer : Colors.transparent,
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.clientName,
                        style: textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text(jobRef(job),
                        style: textTheme.bodySmall),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: pickup ? AppColors.accent : AppColors.navy,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      job.type.label.toUpperCase(),
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color:
                            pickup ? AppColors.onAccent : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Row(
                  children: [
                    InitialsAvatar(name: widget.driverName, size: 32),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.driverName ?? 'Unassigned',
                        style: textTheme.bodyMedium?.copyWith(
                          color: widget.driverName == null
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(widget.window, style: textTheme.bodyMedium),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StatusChip(status: job.status.name),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------- recent activity card

class _RecentActivityCard extends ConsumerWidget {
  const _RecentActivityCard();

  static const _categoryColors = {
    'critical': AppColors.statusError,
    'operational': AppColors.statusWarning,
    'system': AppColors.statusPending,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = ref.watch(recentActivityProvider);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [AppTheme.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Recent activity', style: textTheme.headlineSmall),
          const SizedBox(height: 16),
          activity.when(
            loading: () => const Center(
                child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            )),
            error: (error, _) => Text('Could not load activity: $error',
                style: textTheme.bodyMedium
                    ?.copyWith(color: AppColors.statusError)),
            data: (entries) => entries.isEmpty
                ? Text('No activity recorded yet.',
                    style: textTheme.bodyMedium
                        ?.copyWith(color: AppColors.textSecondary))
                : Column(
                    children: [
                      for (final entry in entries) _activityTile(entry, textTheme),
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.border)),
              onPressed: () => context.go('/admin/reports'),
              child: const Text('View full audit log'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityTile(AuditEvent entry, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _categoryColors[categoryOf(entry)] ??
                    AppColors.statusPending,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(auditTitle(entry),
                    style: textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600)),
                if (entry.timestamp != null) ...[
                  const SizedBox(height: 2),
                  Text(relativeTime(entry.timestamp!),
                      style: textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
