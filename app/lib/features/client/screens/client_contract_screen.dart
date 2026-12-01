import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/models/job.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/mobile_page.dart';
import '../../../core/widgets/signature_pad.dart';
import '../../contract/widgets/contract_summary.dart';
import '../providers/client_providers.dart';

/// The client signs their pickup's storage contract on their own phone —
/// after the driver at the door taps "Send to …'s phone". They read the
/// same contract the driver shows ([ContractSummary]: their items, monthly
/// price, charges and key terms), sign, and the driver countersigns. Opened
/// from the order page's "Sign your storage contract" card or the
/// notification; pushed over the tabs, back returns to the order.
class ClientContractScreen extends ConsumerStatefulWidget {
  const ClientContractScreen({super.key, required this.jobId});

  final String jobId;

  @override
  ConsumerState<ClientContractScreen> createState() =>
      _ClientContractScreenState();
}

class _ClientContractScreenState extends ConsumerState<ClientContractScreen> {
  final _pad = signatureController();
  final _name = TextEditingController();
  bool _prefilled = false;
  bool _signing = false;

  String get _orderRoute => '/client/orders/${widget.jobId}';

  @override
  void dispose() {
    _pad.dispose();
    _name.dispose();
    super.dispose();
  }

  void _close() =>
      context.canPop() ? context.pop() : context.go(_orderRoute);

  Future<void> _sign(Job job) async {
    final messenger = ScaffoldMessenger.of(context);
    if (_pad.isEmpty) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Sign in the box first.')));
      return;
    }
    setState(() => _signing = true);
    try {
      final png = await _pad.toPngBytes();
      if (png == null) throw Exception('Could not read your signature');
      await ref
          .read(contractSigningProvider.notifier)
          .sign(job, png, name: _name.text);
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(
          content: Text('Signed. Your driver countersigns and you get your '
              'copy by email.')));
      _close();
    } catch (error) {
      if (!mounted) return;
      setState(() => _signing = false);
      messenger.showSnackBar(SnackBar(
          content: Text(error is AppException
              ? error.message
              : 'Could not sign the contract. Try again.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = ref.watch(myOrderProvider(widget.jobId));
    final client = ref.watch(currentClientProvider).valueOrNull;
    final units = ref.watch(myUnitsProvider).valueOrNull ?? const [];
    final clientName = client?.displayName ?? '';
    if (!_prefilled && client != null) {
      _prefilled = true;
      _name.text = clientName;
    }
    final canSign = job != null && job.contractAwaitingClient;

    final byId = {for (final unit in units) unit.id: unit};
    final manifest = [
      for (final id in job?.storageUnitIds ?? const <String>[])
        if (byId[id] != null) byId[id]!,
    ];

    final body = job == null
        ? const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          )
        : _body(job, manifest, clientName);

    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth > 900;
      final bar = canSign
          ? PageBottomBar(
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _signing ? null : () => _sign(job),
                  icon: _signing
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.accentDeep))
                      : const Icon(Icons.draw_outlined),
                  label: const Text('Sign contract'),
                ),
              ),
            )
          : null;
      if (!desktop) {
        return MobilePage(
          title: 'Storage contract',
          leading: PageLeading.back,
          fallbackRoute: _orderRoute,
          bottomBar: bar,
          child: body,
        );
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _close,
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('Back to the order'),
                  ),
                ),
                body,
                // ignore: use_null_aware_elements
                if (bar != null) bar,
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _body(Job job, List<StorageUnit> manifest, String clientName) {
    final tt = Theme.of(context).textTheme;
    final signedAt = job.clientSignedAt;
    final summary = ContractSummary(
      job: job,
      units: ContractSummary.collected(job, manifest),
      clientName: clientName.isEmpty ? 'you' : clientName,
    );

    if (signedAt != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Note(
            icon: Icons.verified_outlined,
            color: AppColors.statusSuccessBg,
            iconColor: AppColors.statusSuccess,
            text: 'Signed ${DateFormat("d MMM y 'at' HH:mm").format(signedAt)}'
                '${job.driverSignedAt == null ? '. Your driver countersigns '
                    'next.' : ' and countersigned by your driver.'}',
          ),
          const SizedBox(height: AppSpacing.md),
          summary,
        ],
      );
    }
    if (!job.contractAwaitingClient) {
      return const _Note(
        icon: Icons.info_outline,
        color: AppColors.skyTint,
        iconColor: AppColors.accentDeep,
        text: 'Your driver goes through the contract with you at the door, '
            'once every item is scanned. You can sign on their phone, or '
            'they can send it here for you to sign.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Check your items and sign',
            style: tt.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Your driver is with you and has sent this to your phone. Read it '
          'through, then sign at the bottom.',
          style: tt.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        summary,
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Your name',
            helperText: 'As it should appear on the contract.',
          ),
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        SignaturePad(controller: _pad, title: 'Your signature'),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final Color iconColor;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(color: color, borderRadius: AppRadius.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor),
            const SizedBox(width: AppSpacing.sm + 4),
            Expanded(
                child: Text(text,
                    style: Theme.of(context).textTheme.bodyMedium)),
          ],
        ),
      );
}
