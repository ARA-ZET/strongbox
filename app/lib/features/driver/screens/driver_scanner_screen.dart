import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/models/job.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/qr_link.dart';
import '../providers/driver_jobs_providers.dart';

/// Full-screen camera QR scanner.
///
/// With a [jobId] it is scan-and-go: every label on the job's manifest is
/// recorded for the job's current step ([scanStepFor]: collect, receive into
/// storage, load out, or hand over) the moment it is read — a vibration and
/// a green banner confirm it, and the camera keeps running for the next one.
/// Labels that don't belong show a red banner instead.
///
/// Photos are only ever taken of a box just scanned, so each is filed
/// against the right one: collecting a box opens the camera for it straight
/// away (a pickup can't be signed until every collected box has a photo —
/// scanning one that hasn't opens its camera again); handing one over
/// offers the camera, which can be skipped. When nothing is left to scan or
/// photograph the scanner closes back to the job.
///
/// Without a job (the Jobs tab's scan button) a scan shows the item and
/// opens the job it is on. Design: driver_qr_scanner/screen.png.
class DriverScannerScreen extends ConsumerStatefulWidget {
  const DriverScannerScreen({super.key, this.jobId, this.photoOnly = false});

  final String? jobId;

  /// Scan an item only to photograph it (a delivery's photo) — nothing is
  /// recorded for the step; closes once a photo is saved.
  final bool photoOnly;

  @override
  ConsumerState<DriverScannerScreen> createState() =>
      _DriverScannerScreenState();
}

enum _Tone { success, error, info }

class _Banner {
  const _Banner(this.tone, this.title, [this.detail]);

  final _Tone tone;
  final String title;
  final String? detail;
}

class _DriverScannerScreenState extends ConsumerState<DriverScannerScreen> {
  final _controller = MobileScannerController();

  /// A scan is being looked up or recorded, or a dialog is open.
  bool _busy = false;

  /// Every unit is done; the scanner is about to close.
  bool _finished = false;

  /// The camera reads a label many times a second: the last code handled
  /// and when, so the same label isn't processed twice in a row.
  String? _lastCode;
  DateTime _lastAt = DateTime(0);

  _Banner? _banner;
  Timer? _bannerTimer;

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(widget.jobId == null
          ? '/driver/jobs'
          : '/driver/jobs/${widget.jobId}');
    }
  }

  void _show(_Banner banner) {
    _bannerTimer?.cancel();
    setState(() => _banner = banner);
    _bannerTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _banner = null);
    });
  }

  void _fail(String title, [String? detail]) {
    HapticFeedback.heavyImpact();
    _show(_Banner(_Tone.error, title, detail));
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy || _finished) return;
    final raw = capture.barcodes
        .map((barcode) => barcode.rawValue)
        .firstWhere((value) => value != null && value.isNotEmpty,
            orElse: () => null);
    if (raw == null) return;
    // Labels hold a link to the item; older ones just the code.
    final code = codeFromScan(raw);
    final now = DateTime.now();
    if (code == _lastCode &&
        now.difference(_lastAt) < const Duration(seconds: 3)) {
      return;
    }
    _lastCode = code;
    _lastAt = now;
    await _handleCode(code);
  }

  Future<void> _handleCode(String code) async {
    setState(() => _busy = true);
    try {
      final StorageUnit? unit;
      try {
        unit = await ref.read(unitByScanProvider(code).future);
      } catch (_) {
        _fail('Could not look up $code', 'Check your signal and try again.');
        return;
      }
      if (!mounted) return;
      if (unit == null) {
        _fail('Not a StrongBox label', 'No item is linked to $code.');
        return;
      }
      if (widget.jobId == null) {
        await _showUnitInfo(unit);
      } else {
        await _record(unit);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Records [unit] for the job's current step, then photographs it.
  Future<void> _record(StorageUnit unit) async {
    final actions = ref.read(driverJobActionsProvider.notifier);
    final Job? job;
    try {
      job = await actions.freshJob(widget.jobId!);
    } catch (_) {
      _fail('Could not load the job', 'Check your signal and try again.');
      return;
    }
    if (!mounted) return;
    if (job == null) {
      _fail('Job not found');
      return;
    }
    if (!job.storageUnitIds.contains(unit.id)) {
      _fail('Not on this job',
          '${unit.displayCode} belongs to another order — leave it.');
      return;
    }
    if (job.notCollectedUnitIds.contains(unit.id)) {
      _fail('Marked "not here"',
          '${unit.displayCode} was taken off this pickup. Call the office '
              'to put it back.');
      return;
    }
    if (widget.photoOnly) {
      if (!await _photograph(job, unit) || !mounted) return;
      setState(() => _finished = true);
      _show(_Banner(_Tone.success, 'Photo saved', _describe(unit)));
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) _close();
      return;
    }
    // A box collected earlier without its photo: photograph it now.
    if (_needsPhoto(job, unit.id)) {
      final saved = await _photograph(job, unit);
      await _settle(saved ? 'Photo saved' : 'No photo taken', unit,
          missed: !saved);
      return;
    }
    final step = scanStepFor(job);
    if (step == null) {
      _fail('Nothing to scan right now',
          'Close the scanner for the next step on the job.');
      return;
    }
    if (step.doneOn(job).contains(unit.id)) {
      _show(_Banner(_Tone.info, 'Already scanned', _describe(unit)));
      return;
    }

    try {
      await actions.confirmUnit(job.id, unit.id, step: step);
    } catch (error) {
      _fail('Could not record ${unit.displayCode}',
          error is AppException ? error.message : 'Try again.');
      return;
    }
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    // Straight to the camera for the box in hand: required when
    // collecting, offered at handover.
    final photo = step == ScanStep.collect || step == ScanStep.handOver;
    final saved = photo && await _photograph(job, unit);
    if (!mounted) return;
    await _settle(step.doneVerb, unit,
        missed: step == ScanStep.collect && !saved);
  }

  /// A pickup box collected without its photo yet.
  bool _needsPhoto(Job job, String unitId) =>
      job.type == JobType.pickup &&
      job.status == JobStatus.inProgress &&
      job.scannedUnitIds.contains(unitId) &&
      !job.photographedUnitIds.contains(unitId);

  /// Opens the camera for [unit] (the scanner's own camera pauses); true
  /// once its photo is saved.
  Future<bool> _photograph(Job job, StorageUnit unit) async {
    await _controller.stop();
    if (!mounted) return false;
    final saved = await context.push<bool>(
        '/driver/capture?jobId=${job.id}&boxId=${unit.id}&afterScan=1');
    if (!mounted) return saved == true;
    // The same label is probably still in view: don't read it again.
    _lastAt = DateTime.now();
    await _controller.start();
    return saved == true;
  }

  /// After a scan: what's left to scan and photograph, or — when nothing
  /// is — "All done" and back to the job for its next step.
  Future<void> _settle(String title, StorageUnit unit,
      {bool missed = false}) async {
    Job? job;
    try {
      job = await ref
          .read(driverJobActionsProvider.notifier)
          .freshJob(widget.jobId!);
    } catch (_) {
      job = null;
    }
    if (!mounted || job == null) return;
    final step = scanStepFor(job);
    final toScan = step?.remaining(job).length ?? 0;
    final toPhoto =
        job.type == JobType.pickup ? job.unphotographedUnitIds.length : 0;
    if (toScan == 0 && toPhoto == 0) {
      setState(() => _finished = true);
      _show(_Banner(_Tone.success, 'All done', '$title: ${_describe(unit)}'));
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (mounted) _close();
      return;
    }
    final left = [
      if (toScan > 0) '$toScan to scan',
      if (toPhoto > 0) '$toPhoto ${toPhoto == 1 ? 'needs' : 'need'} a photo',
    ].join(' · ');
    _show(_Banner(
      missed ? _Tone.info : _Tone.success,
      missed ? '$title — scan it again to photograph it' : title,
      '${_describe(unit)} · $left',
    ));
  }

  String _describe(StorageUnit unit) => [
        if (unit.label.isNotEmpty) unit.label,
        unit.displayCode,
      ].join(' · ');

  /// A scan with no job: what the item is, and the open job it's on.
  Future<void> _showUnitInfo(StorageUnit unit) async {
    await _controller.stop();
    if (!mounted) return;
    final job = (ref.read(driverAllJobsProvider).valueOrNull ?? const <Job>[])
        .where((j) => j.status.isOpen && j.storageUnitIds.contains(unit.id))
        .firstOrNull;
    final openJob = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        final tt = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(unit.displayCode, style: tt.titleMedium),
                const SizedBox(height: 4),
                Text(unit.label.isEmpty ? 'Storage item' : unit.label,
                    style: tt.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  [
                    if (unit.sizeLabel.isNotEmpty) unit.sizeLabel,
                    unit.status.label,
                    if (unit.warehouseLocationId?.isNotEmpty == true)
                      'Bay ${unit.warehouseLocationId}',
                  ].join(' · '),
                  style: tt.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () =>
                        Navigator.of(sheetContext).pop(job != null),
                    child: Text(job == null
                        ? 'Done'
                        : 'Open its ${job.type.label.toLowerCase()}'),
                  ),
                ),
                if (job != null)
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                    child: const Text('Keep scanning'),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    if (openJob == true && job != null) {
      // Swap the scanner for the job, so back returns to the list.
      context.pushReplacement('/driver/jobs/${job.id}');
      return;
    }
    await _controller.start();
  }

  /// The units still to scan or photograph, so the driver knows what to
  /// look for.
  Future<void> _showRemaining(Job job, _Progress progress) async {
    setState(() => _busy = true);
    final ids = progress.remaining.toSet();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => Consumer(builder: (context, ref, _) {
        final tt = Theme.of(context).textTheme;
        final units = [
          for (final unit
              in ref.watch(jobManifestProvider(job.id)).valueOrNull ??
                  const <StorageUnit>[])
            if (ids.contains(unit.id)) unit,
        ];
        return ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                  child: Text(
                      '${ids.length} still to '
                      '${progress.photos ? 'photograph' : 'scan'}',
                      style: tt.headlineSmall),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    children: [
                      for (final unit in units)
                        ListTile(
                          leading: Icon(
                            unit.type == UnitType.open
                                ? Icons.chair_outlined
                                : Icons.inventory_2_outlined,
                            color: AppColors.accentDeep,
                          ),
                          title: Text(
                              unit.label.isEmpty ? 'Storage item' : unit.label),
                          subtitle: Text([
                            unit.displayCode,
                            if (unit.sizeLabel.isNotEmpty) unit.sizeLabel,
                          ].join(' · ')),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: const Text('Keep scanning'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _manualEntry() async {
    final controller = TextEditingController();
    setState(() => _busy = true);
    final code = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Type the label code'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'SBX-9942-A1'),
          onSubmitted: (value) =>
              Navigator.of(dialogContext).pop(value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Look up'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted) return;
    setState(() => _busy = false);
    if (code != null && code.isNotEmpty) {
      _lastCode = null;
      await _handleCode(codeFromScan(code));
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.jobId == null
        ? null
        : ref.watch(driverJobProvider(widget.jobId!)).valueOrNull;
    final progress = job == null ? null : _Progress.of(job, widget.photoOnly);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 260,
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(
                  color: switch (_banner?.tone) {
                    _Tone.success => AppColors.statusSuccess,
                    _Tone.error => AppColors.statusError,
                    _ => AppColors.sky,
                  },
                  width: 3,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _CircleButton(
                            icon: Icons.close,
                            tooltip: 'Close scanner',
                            onTap: _close),
                        _CircleButton(
                            icon: Icons.flashlight_on_outlined,
                            tooltip: 'Torch',
                            onTap: () => _controller.toggleTorch()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _banner == null
                          ? const SizedBox.shrink()
                          : _BannerCard(
                              key: ValueKey(_banner), banner: _banner!),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: _BottomPanel(
              job: job,
              progress: progress,
              photoOnly: widget.photoOnly,
              busy: _busy,
              onRemaining: job == null || progress == null
                  ? null
                  : () => _showRemaining(job, progress),
              onType: _manualEntry,
            ),
          ),
        ],
      ),
    );
  }
}

/// Step, progress, what's left, and typing a code for a label the camera
/// can't read.
class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.job,
    required this.progress,
    required this.photoOnly,
    required this.busy,
    required this.onRemaining,
    required this.onType,
  });

  final Job? job;
  final _Progress? progress;
  final bool photoOnly;
  final bool busy;
  final VoidCallback? onRemaining;
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final job = this.job;
    final progress = this.progress;
    final total = progress?.total ?? 0;
    final left = progress?.remaining.length ?? 0;
    final done = total - left;

    const chipStyle = TextStyle(color: Colors.white);
    final outlined = OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: const BorderSide(color: Colors.white54),
      minimumSize: const Size(0, 44),
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black87],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (progress != null && job != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(progress.title,
                          style: tt.titleMedium?.copyWith(color: Colors.white)),
                    ),
                    Text('$done of $total',
                        style: tt.titleMedium?.copyWith(color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    minHeight: 6,
                    color: AppColors.statusSuccess,
                    backgroundColor: Colors.white24,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: outlined,
                        onPressed: busy || left == 0 ? null : onRemaining,
                        icon: const Icon(Icons.checklist, size: 18),
                        label: Text('$left left', style: chipStyle),
                      ),
                    ),
                  ],
                ),
                if (progress.photosToTake > 0 && !progress.photos) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${progress.photosToTake} collected '
                    '${progress.photosToTake == 1 ? 'box needs' : 'boxes need'}'
                    ' a photo — scan it to take one.',
                    textAlign: TextAlign.center,
                    style: tt.bodySmall?.copyWith(color: Colors.white),
                  ),
                ],
              ] else
                Text(
                  job == null
                      ? 'Point the camera at a StrongBox label'
                      : photoOnly
                          ? 'Scan an item to photograph it'
                          : 'Nothing to scan on this job right now',
                  textAlign: TextAlign.center,
                  style: tt.titleMedium?.copyWith(color: Colors.white),
                ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: busy ? null : onType,
                child: Text(
                  "Label won't scan? Type the code",
                  style: tt.labelLarge?.copyWith(
                    color: Colors.white,
                    decoration: TextDecoration.underline,
                    decorationColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the scanner's bottom panel counts: the step's scans, or — once a
/// pickup is all collected — the boxes still to photograph.
class _Progress {
  const _Progress({
    required this.title,
    required this.total,
    required this.remaining,
    this.photos = false,
    this.photosToTake = 0,
  });

  final String title;
  final int total;

  /// Unit ids still to do, in manifest order.
  final List<String> remaining;

  /// Counting photos rather than scans.
  final bool photos;

  /// Collected boxes still without a photo (pickups).
  final int photosToTake;

  /// Null when there is nothing to count (no step, or photo-only).
  static _Progress? of(Job job, bool photoOnly) {
    if (photoOnly) return null;
    final unphotographed = job.type == JobType.pickup &&
            job.status == JobStatus.inProgress
        ? job.unphotographedUnitIds
        : const <String>[];
    final step = scanStepFor(job);
    if (step != null) {
      return _Progress(
        title: step == ScanStep.collect
            ? 'Scan & photograph each box'
            : step.title,
        total: step.total(job),
        remaining: step.remaining(job),
        photosToTake: unphotographed.length,
      );
    }
    if (unphotographed.isEmpty) return null;
    return _Progress(
      title: 'Photograph each box',
      total: job.scannedUnitIds.length,
      remaining: unphotographed,
      photos: true,
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({super.key, required this.banner});

  final _Banner banner;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final (color, icon) = switch (banner.tone) {
      _Tone.success => (AppColors.statusSuccess, Icons.check_circle),
      _Tone.error => (AppColors.statusError, Icons.error_outline),
      _Tone.info => (AppColors.navy, Icons.info_outline),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(banner.title,
                      style: tt.titleMedium?.copyWith(color: Colors.white)),
                  if (banner.detail != null)
                    Text(banner.detail!,
                        style: tt.bodySmall?.copyWith(color: Colors.white)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton(
      {required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black54,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 48,
            child: Icon(icon, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
