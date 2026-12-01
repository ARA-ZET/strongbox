import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/models/job.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/public_ref.dart';
import '../../../core/widgets/mobile_page.dart';
import '../../../core/widgets/signature_pad.dart';
import '../../../core/widgets/storage_image.dart';
import '../../admin/providers/clients_providers.dart';
import '../../auth/providers/auth_provider.dart';
import '../../contract/widgets/contract_summary.dart';
import '../providers/driver_jobs_providers.dart';
import '../utils/job_address.dart';

/// Sign-off on the driver's device. Design: driver_client_sign_off.
///
/// A pickup is the storage contract, in three parts on one page: the
/// client goes through it ([ContractSummary]); the client signs — here, or
/// on their own phone after "Send to …'s phone" (the page follows the job
/// live and shows their signature when it arrives); then the driver
/// countersigns for StrongBox. Completing makes it collected; the client
/// gets the signed contract and their first invoice.
///
/// A delivery or supply drop-off: the client checks the list and signs
/// here, and it is completed.
class DriverSignOffScreen extends ConsumerStatefulWidget {
  const DriverSignOffScreen({super.key, required this.jobId});

  final String jobId;

  @override
  ConsumerState<DriverSignOffScreen> createState() =>
      _DriverSignOffScreenState();
}

class _DriverSignOffScreenState extends ConsumerState<DriverSignOffScreen> {
  final _client = signatureController();
  final _driver = signatureController();
  final _recipient = TextEditingController();
  final _driverName = TextEditingController();
  bool _submitting = false;
  bool _sending = false;

  /// The names start as the client's and the driver's own; set once.
  bool _prefilled = false;

  /// Sent to the client's phone, but they'd rather sign here after all.
  bool _signHere = false;

  @override
  void dispose() {
    _client.dispose();
    _driver.dispose();
    _recipient.dispose();
    _driverName.dispose();
    super.dispose();
  }

  void _say(String message) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _confirm(Job job) async {
    final pickup = job.type == JobType.pickup;
    final onTheirPhone = pickup && job.clientSignedOnTheirPhone;
    if (!onTheirPhone && _client.isEmpty) {
      _say(pickup && job.contractAwaitingClient && !_signHere
          ? 'Waiting for the client to sign on their phone.'
          : 'The client needs to sign first.');
      return;
    }
    if (pickup && _driver.isEmpty) {
      _say('Countersign for StrongBox first.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final clientPng = onTheirPhone ? null : await _client.toPngBytes();
      if (!onTheirPhone && clientPng == null) {
        throw Exception('Could not read the signature');
      }
      final driverPng = pickup ? await _driver.toPngBytes() : null;
      await ref.read(driverJobActionsProvider.notifier).completeJob(
            job,
            clientPng,
            recipientName: onTheirPhone ? null : _recipient.text,
            driverPng: driverPng,
            driverName: _driverName.text,
          );
      if (mounted) await _showSuccess(job);
    } catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        _say('Could not complete the job: $error');
      }
    }
  }

  Future<void> _send(Job job, String clientName) async {
    setState(() => _sending = true);
    try {
      await ref.read(driverJobActionsProvider.notifier).sendContract(job);
      if (!mounted) return;
      setState(() => _signHere = false);
      _say("Sent. It's on ${_first(clientName)}'s phone to sign.");
    } catch (error) {
      if (mounted) _say('Could not send it: $error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _showSuccess(Job job) async {
    final pickup = job.type == JobType.pickup;
    final tt = Theme.of(context).textTheme;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: AppColors.surface,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle,
                    color: AppColors.statusSuccess, size: 64),
                const SizedBox(height: AppSpacing.md),
                Text(pickup ? 'Contract signed — collected' : 'Job completed',
                    textAlign: TextAlign.center, style: tt.headlineSmall),
                const SizedBox(height: AppSpacing.sm),
                Text(
                    pickup
                        ? 'The client gets their signed contract and first '
                            'invoice. At the facility, open this job and '
                            'scan each item into storage.'
                        : 'Signature captured.',
                    textAlign: TextAlign.center,
                    style: tt.bodyMedium
                        ?.copyWith(color: AppColors.textSecondary)),
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Back to my jobs'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted) context.go('/driver/jobs');
  }

  @override
  Widget build(BuildContext context) {
    final job = ref.watch(driverJobProvider(widget.jobId));
    final tt = Theme.of(context).textTheme;
    final pickup = job.valueOrNull?.type == JobType.pickup;

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        leading: PageBackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go('/driver/jobs/${widget.jobId}'),
        ),
        title: Text(pickup ? 'Storage contract' : 'Client sign-off'),
      ),
      // Pinned: after signing, nobody should have to scroll for it.
      bottomNavigationBar: switch (job.valueOrNull) {
        final model? => PageBottomBar(
            child: SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _submitting ? null : () => _confirm(model),
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.accentDeep),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(model.type == JobType.pickup
                    ? 'Complete sign-off'
                    : 'Confirm signature'),
              ),
            ),
          ),
        null => null,
      },
      body: job.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text('Could not load job: $error',
              style: tt.bodyMedium?.copyWith(color: AppColors.statusError)),
        ),
        data: (model) {
          if (model == null) {
            return Center(child: Text('Job not found.', style: tt.titleMedium));
          }
          final clientName =
              jobClientName(model, ref.watch(clientNamesProvider));
          if (!_prefilled) {
            _prefilled = true;
            if (clientName != 'Client') _recipient.text = clientName;
            _driverName.text = model.driverName ??
                ref.read(currentUserProvider).valueOrNull?.name ??
                '';
          }
          final manifest = ref.watch(jobManifestProvider(model.id)).valueOrNull ??
              const <StorageUnit>[];
          return model.type == JobType.pickup
              ? _contract(model, manifest, clientName)
              : _handover(model, manifest, clientName);
        },
      ),
    );
  }

  // ------------------------------------------------------------- pickup

  Widget _contract(Job job, List<StorageUnit> manifest, String clientName) {
    final tt = Theme.of(context).textTheme;
    final driverId = job.driverId;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        const _Step(number: 1, title: 'Go through the contract together'),
        ContractSummary(
          job: job,
          units: ContractSummary.collected(job, manifest),
          clientName: clientName,
        ),
        const SizedBox(height: AppSpacing.lg),
        const _Step(number: 2, title: 'The client signs'),
        _clientSignature(job, clientName),
        const SizedBox(height: AppSpacing.lg),
        const _Step(number: 3, title: 'You countersign for StrongBox'),
        TextField(
          controller: _driverName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Your name'),
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        SignaturePad(controller: _driver, title: 'Driver signature'),
        const SizedBox(height: AppSpacing.sm),
        Text(
          [
            'Signed for StrongBox Logistics',
            if (driverId != null) 'E-ID ${staffRef(driverId)}',
          ].join(' · '),
          style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }

  /// Part 2: signed on their phone (shown), waiting for it, or the pad here
  /// with the option to send it to their phone instead.
  Widget _clientSignature(Job job, String clientName) {
    final tt = Theme.of(context).textTheme;
    final first = _first(clientName);

    if (job.clientSignedOnTheirPhone) {
      final at = job.clientSignedAt;
      return _Panel(
        color: AppColors.statusSuccessBg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.verified_outlined,
                    color: AppColors.statusSuccess),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Signed by ${job.recipientName ?? clientName} on their '
                    'phone${at == null ? '' : ' at ${DateFormat.Hm().format(at)}'}',
                    style: tt.titleSmall,
                  ),
                ),
              ],
            ),
            if (job.clientSignatureUrl != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                height: 96,
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.sm,
                ),
                child: StorageImage(job.clientSignatureUrl!,
                    fit: BoxFit.contain),
              ),
            ],
          ],
        ),
      );
    }

    if (job.contractAwaitingClient && !_signHere) {
      return _Panel(
        color: AppColors.skyTint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: AppSpacing.sm + 4),
                Expanded(
                  child: Text('Waiting for $first to sign on their phone…',
                      style: tt.titleSmall),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              "It's in their StrongBox app with a notification. This "
              'updates by itself the moment they sign.',
              style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            TextButton(
              style: TextButton.styleFrom(
                  padding: EdgeInsets.zero, minimumSize: const Size(0, 44)),
              onPressed: () => setState(() => _signHere = true),
              child: const Text('Sign on this phone instead'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _recipient,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Name of person signing',
            helperText: 'Change it if someone else is signing.',
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        SignaturePad(controller: _client, title: 'Client signature'),
        const SizedBox(height: AppSpacing.sm + 4),
        if (!job.contractAwaitingClient)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: _sending ? null : () => _send(job, clientName),
            icon: _sending
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send_to_mobile_outlined, size: 18),
            label: Text("Send to $first's phone instead"),
          ),
        if (!job.contractAwaitingClient)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              'They read and sign it in their StrongBox app.',
              textAlign: TextAlign.center,
              style: tt.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
          ),
      ],
    );
  }

  // ------------------------------------------ delivery / supply drop-off

  Widget _handover(Job job, List<StorageUnit> manifest, String clientName) {
    final tt = Theme.of(context).textTheme;
    final supplyRun = job.type == JobType.supplyDrop;
    final expected = job.expectedUnitIds.toSet();
    final units = [
      for (final unit in manifest)
        if (expected.contains(unit.id)) unit,
    ];

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text(
            supplyRun
                ? 'Client signs for the supplies'
                : 'Client confirms the delivery',
            style: tt.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Text(
            supplyRun
                ? 'Hand the phone to the client to check the quantities and '
                    'sign.'
                : 'Hand the phone to the client to check every item below '
                    'and sign.',
            style: tt.bodyMedium?.copyWith(color: AppColors.textSecondary)),
        if (!supplyRun) ...[
          const SizedBox(height: AppSpacing.md),
          _Panel(
            child: Column(
              children: [
                for (final unit in units)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline,
                            size: 18, color: AppColors.statusSuccess),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                            child: Text(unit.label.isEmpty ? 'Box' : unit.label,
                                style: tt.bodyMedium)),
                        Text(unit.displayCode, style: tt.bodySmall),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _recipient,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Name of person signing',
            helperText: 'Change it if someone else is signing.',
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SignaturePad(controller: _client, title: 'Client signature'),
        const SizedBox(height: AppSpacing.md),
        _Panel(
          color: AppColors.surfaceContainer,
          child: Row(
            children: [
              const Icon(Icons.inventory_2_outlined,
                  color: AppColors.accentDeep),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Job ${jobRef(job)}', style: tt.bodySmall),
                    Text(
                        supplyRun
                            ? '$clientName · ${job.supplyItemCount} supplies'
                            : '$clientName · ${units.length} items',
                        style: tt.titleMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _first(String name) {
  final first = name.trim().split(' ').first;
  return first.isEmpty || first == 'Client' ? 'the client' : first;
}

/// "1  Go through the contract together".
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title});

  final int number;
  final String title;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 4),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: AppColors.navyDeep, shape: BoxShape.circle),
            child: Text('$number',
                style: tt.labelLarge?.copyWith(color: AppColors.onNavy)),
          ),
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(child: Text(title, style: tt.headlineSmall)),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.color = AppColors.surface});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpacing.sm + 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: AppRadius.md,
          boxShadow: color == AppColors.surface ? AppShadow.card : null,
        ),
        child: child,
      );
}
