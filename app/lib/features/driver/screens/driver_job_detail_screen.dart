import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/business_settings_provider.dart';
import '../../../core/providers/price_catalog_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/report_failure.dart';
import '../../../core/enums/app_enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/models/job.dart';
import '../../../core/widgets/label_print_dialog.dart';
import '../../admin/providers/clients_providers.dart';
import '../../admin/providers/inventory_providers.dart';
import '../../admin/providers/vehicle_providers.dart';
import '../../orders/providers/pickup_amend_providers.dart';
import '../../orders/widgets/pickup_items_dialogs.dart';
import '../providers/driver_jobs_providers.dart';
import '../utils/driver_step_hint.dart';
import '../utils/job_address.dart';
import '../../../core/widgets/storage_image.dart';
import '../../../core/widgets/mobile_page.dart';
import '../../../core/theme/responsive.dart';

/// Driver's single job: where, what, and the next step — start, check in,
/// scan, photograph, sign off and (pickups) receive at the facility.
/// Design: driver_job_detail/screen.png.
class DriverJobDetailScreen extends ConsumerWidget {
  const DriverJobDetailScreen({super.key, required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref.watch(driverJobProvider(jobId));
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        // Pop back to the list as it was; a job opened from a link has
        // nothing under it.
        leading: PageBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go('/driver/jobs'),
        ),
        title: const Text('Job'),
      ),
      body: job.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text(
            'Could not load job: $error',
            style: tt.bodyMedium?.copyWith(color: AppColors.statusError),
          ),
        ),
        data: (model) {
          if (model == null) {
            return Center(child: Text('Job not found.', style: tt.titleMedium));
          }
          return _JobDetailBody(job: model);
        },
      ),
    );
  }
}

class _JobDetailBody extends ConsumerWidget {
  const _JobDetailBody({required this.job});

  final Job job;

  Future<void> _openMaps(String query) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _call(String telUri) =>
      launchUrl(Uri.parse(telUri), mode: LaunchMode.externalApplication);

  /// Where to navigate: the job's delivery/pickup address when it has one.
  String _mapsQuery(String clientName) {
    final address = jobAddressLine(job);
    return address.isEmpty ? clientName : address;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final boxes = ref.watch(jobManifestProvider(job.id));
    final clientName = jobClientName(job, ref.watch(clientNamesProvider));
    final phone = jobClientPhoneUri(job);
    final step = scanStepFor(job);
    final pickup = job.type == JobType.pickup;
    final supplyRun = job.type == JobType.supplyDrop;
    final settings = ref.watch(businessSettingsProvider);
    final vehicle = ref
        .watch(fleetVehiclesProvider)
        .valueOrNull
        ?.where((v) => v.id == job.fleetVehicleId)
        .firstOrNull;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      clientName,
                      style: tt.headlineSmall?.copyWith(fontSize: 24),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: pickup || supplyRun
                          ? AppColors.skyTint
                          : AppColors.statusSuccessBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    // Same chip as the job list ("Pickup", not "PICKUP").
                    child: Text(
                      job.type.label,
                      style: tt.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: pickup || supplyRun
                            ? AppColors.accentDeep
                            : AppColors.statusSuccess,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                [
                  if (job.scheduledDate != null)
                    DateFormat('EEE d MMM').format(job.scheduledDate!),
                  settings.windowLabel(job.timeWindow),
                  job.status == JobStatus.assigned
                      ? 'Assigned to you'
                      : job.status.label,
                ].join(' · '),
                style: tt.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
              if (job.status.isOpen) ...[
                const SizedBox(height: 12),
                // The two things a driver reaches for on the road.
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          minimumSize: Size(0, context.buttonHeight),
                          backgroundColor: AppColors.navy,
                          foregroundColor: AppColors.onAccent,
                        ),
                        onPressed: () => _openMaps(_mapsQuery(clientName)),
                        icon: const Icon(Icons.navigation_outlined, size: 20),
                        label: const Text('Navigate'),
                      ),
                    ),
                    if (phone != null) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: Size(0, context.buttonHeight),
                            side: const BorderSide(color: AppColors.navy),
                            foregroundColor: AppColors.navy,
                          ),
                          onPressed: () => _call(phone),
                          icon: const Icon(Icons.call_outlined, size: 20),
                          label: const Text('Call client'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              const SizedBox(height: 12),
              _InfoCard(
                rows: [
                  (Icons.place_outlined, 'Address', _mapsQuery(clientName)),
                  if (job.clientPhone?.isNotEmpty == true)
                    (Icons.call_outlined, 'Phone', job.clientPhone!),
                  if (job.accessNotes?.isNotEmpty == true)
                    (Icons.vpn_key_outlined, 'Access', job.accessNotes!),
                  if (job.notes?.isNotEmpty == true)
                    (Icons.notes_outlined, 'Notes', job.notes!),
                  if (job.helperHours > 0)
                    (
                      Icons.groups_outlined,
                      'Packing helper',
                      '${job.helperHours} hours booked — help the client pack',
                    ),
                  if (vehicle != null)
                    (
                      Icons.local_shipping_outlined,
                      'Vehicle',
                      vehicle.displayName,
                    ),
                ],
              ),
              if (job.supplies.isNotEmpty || job.emptyBoxes.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  supplyRun ? 'DELIVER TO CLIENT' : 'BRING ON THE DAY',
                  style: tt.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                _SupplyChecklist(job: job),
              ],
              if (!supplyRun) ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ITEMS (${job.expectedUnitIds.length})',
                        style: tt.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    // At the door the list is still open: more, fewer or
                    // different items than were booked.
                    if (canAmendPickup(job, PickupEditor.driver))
                      TextButton.icon(
                        onPressed: () => AddPickupItemsDialog.show(context,
                            job: job, editor: PickupEditor.driver),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add items'),
                      ),
                    // Clients who couldn't print, or labels damaged on the
                    // way — a reprint is the same code, so it scans the same.
                    if (job.status != JobStatus.completed &&
                        job.status != JobStatus.cancelled)
                      TextButton.icon(
                        onPressed: () => LabelPrintDialog.show(
                          context,
                          units: boxes.valueOrNull ?? const [],
                          preselected: {
                            for (final id in job.storageUnitIds)
                              if (!job.scannedUnitIds.contains(id)) id,
                          },
                        ),
                        icon: const Icon(Icons.print_outlined, size: 18),
                        label: const Text('Print labels'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                boxes.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (error, _) => Text(
                    'Could not load manifest: $error',
                    style: tt.bodyMedium?.copyWith(
                      color: AppColors.statusError,
                    ),
                  ),
                  data: (list) => Column(
                    children: [
                      for (final box in list)
                        _ManifestTile(job: job, box: box, step: step),
                    ],
                  ),
                ),
              ],
              if (job.status.isOpen) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  // No side padding: the icon lines up with the cards above.
                  child: TextButton.icon(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () =>
                        context.push('/driver/report-issue?jobId=${job.id}'),
                    icon: const Icon(Icons.report_problem_outlined, size: 18),
                    label: const Text('Report a problem with this job'),
                  ),
                ),
              ],
            ],
          ),
        ),
        _BottomBar(job: job, step: step),
      ],
    );
  }
}

class _ManifestTile extends ConsumerWidget {
  const _ManifestTile({required this.job, required this.box, this.step});

  final Job job;
  final StorageUnit box;
  final ScanStep? step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final done = step?.doneOn(job).contains(box.id) ?? false;
    final (label, state) = _progress();
    final needsPhoto = job.type == JobType.pickup &&
        job.status == JobStatus.inProgress &&
        job.unphotographedUnitIds.contains(box.id);
    // At the door a booked item may simply not be there.
    final canSkip = step == ScanStep.collect && !done;
    final gone = job.notCollectedUnitIds.contains(box.id);
    // Until the client signs, an item can be re-sized or taken off again.
    final canEdit = canAmendPickup(job, PickupEditor.driver) && !gone;
    final listed = box.priceKey != null && box.priceKey != 'measured';
    // Loose items (listed or the client's own) can be measured at the door.
    final measurable = box.type == UnitType.open &&
        ref.watch(priceCatalogProvider).offersMeasured;

    // Each state has its own edge, chip and icon, so a glance down the list
    // shows what's done, what needs doing, and what isn't coming.
    final edge = needsPhoto
        ? AppColors.statusPastDue
        : switch (state) {
            _ItemState.done => AppColors.statusSuccess,
            _ItemState.todo || _ItemState.skipped => null,
          };
    // Not collected: flat on the page colour, no shadow — off the list,
    // but its text keeps full contrast (no fading: drivers read in sun).
    final skipped = state == _ItemState.skipped;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: skipped ? AppColors.scaffold : AppColors.surface,
        borderRadius: AppRadius.md,
        border: Border.all(
          color: edge?.withValues(alpha: 0.55) ??
              (skipped ? AppColors.border : Colors.transparent),
          width: 1.5,
        ),
        boxShadow: skipped ? null : const [AppTheme.cardShadow],
      ),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _UnitThumb(unitId: box.id),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      box.displayCode,
                      style: tt.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: state == _ItemState.skipped
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    Text(
                      [
                        box.label.isEmpty ? 'Box' : box.label,
                        if (box.sizeLabel.isNotEmpty) box.sizeLabel,
                        if (box.condition != null) box.condition!.label,
                        if (box.warehouseLocationId?.isNotEmpty == true)
                          'Bay ${box.warehouseLocationId}',
                      ].join(' · '),
                      style: tt.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    _ManifestStatusChip(
                        label: needsPhoto ? 'Needs photo' : label,
                        state: state,
                        warn: needsPhoto),
                  ],
                ),
              ),
              if (canEdit)
                PopupMenuButton<String>(
                  tooltip: 'Change this item',
                  icon: const Icon(Icons.more_vert,
                      color: AppColors.textSecondary),
                  onSelected: (action) => switch (action) {
                    'size' =>
                      changePickupItemSize(context, ref, job: job, unit: box),
                    'measure' =>
                      remeasurePickupItem(context, ref, job: job, unit: box),
                    _ => removePickupItem(context, ref, job: job, unit: box),
                  },
                  itemBuilder: (_) => [
                    if (listed)
                      const PopupMenuItem(
                          value: 'size', child: Text('Change size…')),
                    if (measurable)
                      const PopupMenuItem(
                          value: 'measure', child: Text('Re-measure…')),
                    // Unscanned items use "Not here" below.
                    if (job.scannedUnitIds.contains(box.id))
                      const PopupMenuItem(
                          value: 'remove',
                          child: Text('Take off the pickup…')),
                  ],
                ),
            ],
          ),
          // Scanning (and the photo that follows it) is the main button's
          // job; per item only "not here" — and a photo for an item added
          // at the door, which has no label to scan until the facility
          // prints one.
          if (needsPhoto && box.labelPending) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => context.push(
                      '/driver/capture?jobId=${job.id}&boxId=${box.id}'
                      '&afterScan=1'),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Take photo'),
                ),
              ],
            ),
          ],
          if (canSkip) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    foregroundColor: AppColors.textSecondary,
                  ),
                  onPressed: () => _notCollected(context, ref),
                  child: const Text('Not here'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _notCollected(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Not collecting ${box.displayCode}?',
      message: "For an item the client can't hand over. It's removed and not "
          "charged. To undo, ask the office.",
      confirmLabel: 'Not collected',
      cancelLabel: 'Back',
      isDestructive: true,
    );
    if (!confirmed) return;
    try {
      await ref
          .read(driverJobActionsProvider.notifier)
          .markNotCollected(job, box.id);
    } catch (error) {
      messenger.showSnackBar(SnackBar(
          content: Text(error is AppException
              ? error.message
              : 'Could not update the item. Try again.')));
    }
  }

  /// Where this unit is in the job, as the driver would say it.
  (String, _ItemState) _progress() {
    final id = box.id;
    if (job.notCollectedUnitIds.contains(id)) {
      return ('Not collected', _ItemState.skipped);
    }
    if (job.type == JobType.pickup) {
      if (job.receivedUnitIds.contains(id)) {
        return ('In storage', _ItemState.done);
      }
      if (job.scannedUnitIds.contains(id)) {
        return ('On the truck', _ItemState.done);
      }
      return ('To collect', _ItemState.todo);
    }
    if (job.handedOverUnitIds.contains(id) ||
        job.status == JobStatus.completed) {
      return ('Handed over', _ItemState.done);
    }
    if (job.scannedUnitIds.contains(id)) {
      return ('On the truck', _ItemState.done);
    }
    return ('In storage — load it', _ItemState.todo);
  }
}

/// Where one item is in the job.
enum _ItemState {
  /// Still to scan (collect, or load at the facility).
  todo,

  /// Scanned / handed over / checked in.
  done,

  /// Marked not collected: off the pickup, not charged.
  skipped,
}

class _ManifestStatusChip extends StatelessWidget {
  const _ManifestStatusChip(
      {required this.label, required this.state, this.warn = false});

  final String label;
  final _ItemState state;

  /// Amber: something to do on this item now (its photo).
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final (Color color, Color fill, IconData icon) = warn
        ? (
            AppColors.statusPastDue,
            AppColors.statusPastDueBg,
            Icons.photo_camera_outlined,
          )
        : switch (state) {
            _ItemState.done => (
                AppColors.statusSuccess,
                AppColors.statusSuccessBg,
                Icons.check_circle_outline,
              ),
            _ItemState.todo => (
                AppColors.textSecondary,
                AppColors.statusPendingBg,
                Icons.schedule,
              ),
            _ItemState.skipped => (
                AppColors.statusError,
                AppColors.statusErrorBg,
                Icons.block,
              ),
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppRadius.pill,
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: tt.bodySmall?.weight(FontWeight.w600).copyWith(
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon + label + value rows: address, access, helper, vehicle.
class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows});

  final List<(IconData, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [AppTheme.cardShadow],
      ),
      child: Column(
        children: [
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 18, color: AppColors.accentDeep),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 96,
                    child: Text(
                      label,
                      style: tt.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(child: Text(value, style: tt.bodyMedium)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Empty boxes and packing supplies the job carries.
class _SupplyChecklist extends ConsumerWidget {
  const _SupplyChecklist({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(priceCatalogProvider);
    final lines = [
      for (final MapEntry(:key, :value) in job.emptyBoxes.entries)
        if (value > 0) ('${catalog.box(key)?.label ?? key} (flat-pack)', value),
      for (final s in job.supplies)
        if (s.qty > 0) (s.label.isEmpty ? s.id : s.label, s.qty),
      ('QR label sheets for every box', 1),
    ];
    return _InfoCard(
      rows: [
        for (final (label, qty) in lines)
          (Icons.inventory_2_outlined, '× $qty', label),
      ],
    );
  }
}

class _BottomBar extends ConsumerWidget {
  const _BottomBar({required this.job, this.step});

  final Job job;
  final ScanStep? step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final actions = ref.read(driverJobActionsProvider.notifier);
    final busy = ref.watch(driverJobActionsProvider).isLoading;
    // What is actually being received: items not there at the door never
    // arrive at the facility.
    final total = job.expectedUnitIds.length;

    void run(String failure, Future<void> Function() op) =>
        reportFailure(context, failure, op);

    Widget button(String label, IconData icon, VoidCallback? onPressed) =>
        SizedBox(
          child: ElevatedButton.icon(
            onPressed: busy ? null : onPressed,
            icon: Icon(icon),
            label: Text(label),
          ),
        );

    Widget banner(String label, IconData icon, Color color) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: tt.titleMedium?.copyWith(color: color),
          ),
        ),
      ],
    );

    final Widget child = switch (job.status) {
      JobStatus.completed => banner(
        'Job completed',
        Icons.check_circle,
        AppColors.statusSuccess,
      ),
      JobStatus.cancelled => banner(
        'Job cancelled',
        Icons.cancel_outlined,
        AppColors.statusError,
      ),
      JobStatus.pendingConfirmation => banner(
        'Awaiting confirmation by ops',
        Icons.hourglass_top,
        AppColors.textSecondary,
      ),
      JobStatus.scheduled || JobStatus.assigned => button(
        job.type == JobType.delivery
            ? 'Start — load at facility'
            : "Start — I'm on my way",
        Icons.play_circle_outline,
        () => run('Could not start job', () => actions.startJob(job)),
      ),
      JobStatus.collected => button(
        'Receive at facility (${job.receivedUnitIds.length}/$total)',
        Icons.warehouse_outlined,
        () => context.push('/driver/scan?jobId=${job.id}'),
      ),
      JobStatus.inProgress => _inProgress(context, actions, button, run,
          ref.watch(jobManifestProvider(job.id)).valueOrNull ?? const []),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            blurRadius: 20,
            color: AppColors.cardShadowStrong,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (driverStepHint(job) case final hint?) ...[
              Text(
                hint,
                textAlign: TextAlign.center,
                style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 10),
            ],
            child,
          ],
        ),
      ),
    );
  }

  Widget _inProgress(
    BuildContext context,
    DriverJobActions actions,
    Widget Function(String, IconData, VoidCallback?) button,
    void Function(String, Future<void> Function()) run,
    List<StorageUnit> manifest,
  ) {
    final total = job.storageUnitIds.length;
    void scan() => context.push('/driver/scan?jobId=${job.id}');
    void signOff() => context.push('/driver/signoff/${job.id}');

    if (step == ScanStep.load) {
      return button(
        'Scan out of storage (${job.scannedUnitIds.length}/$total)',
        Icons.qr_code_scanner,
        scan,
      );
    }
    if (job.departedAt == null) {
      return button(
        "Loaded — I'm on my way",
        Icons.local_shipping_outlined,
        () => run('Could not check in', () => actions.markDeparted(job)),
      );
    }
    if (job.arrivedAt == null) {
      return button(
        "I've arrived",
        Icons.where_to_vote_outlined,
        () => run('Could not check in', () => actions.markArrived(job)),
      );
    }
    if (step == ScanStep.collect) {
      return button(
        'Scan & photograph (${job.scannedUnitIds.length}/'
            '${job.expectedUnitIds.length})',
        Icons.qr_code_scanner,
        scan,
      );
    }
    // Every collected box gets its photo — taken by scanning it first.
    // Items added at the door have no label yet: photographed from their
    // row instead.
    if (job.type == JobType.pickup && !job.allCollectedPhotographed) {
      final unlabelled = {
        for (final unit in manifest)
          if (unit.labelPending) unit.id: unit,
      };
      final left = job.unphotographedUnitIds;
      if (left.every(unlabelled.containsKey)) {
        final unit = unlabelled[left.first]!;
        return button(
          'Photograph ${unit.label.isEmpty ? 'the item you added' : unit.label}',
          Icons.photo_camera_outlined,
          () => context.push('/driver/capture?jobId=${job.id}'
              '&boxId=${unit.id}&afterScan=1'),
        );
      }
      return button(
        'Scan to photograph (${job.unphotographedUnitIds.length} left)',
        Icons.photo_camera_outlined,
        scan,
      );
    }
    if (step == ScanStep.handOver) {
      return button(
        'Scan at handover (${job.handedOverUnitIds.length}/$total)',
        Icons.qr_code_scanner,
        scan,
      );
    }
    if (job.type == JobType.supplyDrop) {
      return button('Client signs for supplies', Icons.draw_outlined, signOff);
    }
    // doc 02: a delivery needs at least one photo before the client
    // signs — of an item scanned first.
    if (job.photoIds.isEmpty) {
      return button(
        'Scan an item to photograph it',
        Icons.photo_camera_outlined,
        () => context.push('/driver/scan?jobId=${job.id}&photo=1'),
      );
    }
    return button('Get client sign-off', Icons.draw_outlined, signOff);
  }
}

/// Resolves a unit's first photo URL for the manifest thumbnail.
class _UnitThumb extends ConsumerWidget {
  const _UnitThumb({required this.unitId});

  final String unitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photos = ref.watch(entityPhotosProvider(unitId)).valueOrNull;
    final url = (photos != null && photos.isNotEmpty)
        ? photos.first.storageUrl
        : null;
    if (url == null) {
      return Container(
        width: 72,
        height: 72,
        color: AppColors.border.withValues(alpha: 0.4),
        child: const Icon(
          Icons.inventory_2_outlined,
          color: AppColors.textSecondary,
        ),
      );
    }
    return StorageImage(url, width: 72, height: 72);
  }
}
