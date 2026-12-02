import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/constants/pricing.dart';
import '../../../core/providers/price_catalog_provider.dart';
import '../../../core/utils/currency.dart';
import '../../../core/enums/app_enums.dart';
import '../../../core/models/storage_unit.dart';
import '../../../core/models/client.dart';
import '../../../core/models/invoice.dart';
import '../../../core/models/job.dart';
import '../../billing/providers/billing_providers.dart';
import '../../billing/utils/invoice_status.dart';
import '../../billing/widgets/invoice_documents.dart';
import '../../billing/widgets/invoice_table.dart';
import '../providers/clients_providers.dart';
import '../widgets/account_closure_card.dart';
import '../widgets/client_form_dialog.dart';
import '../../../core/widgets/table_scroll.dart';
import '../../../core/utils/public_ref.dart';

/// Single client view: profile header, subscription + insight, stored
/// inventory grid, job history. Design: admin_client_detail/screen.png.
class AdminClientDetailScreen extends ConsumerWidget {
  const AdminClientDetailScreen({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final client = ref.watch(clientByIdProvider(clientId));
    final textTheme = Theme.of(context).textTheme;

    return client.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Text('Could not load client: $error',
            style:
                textTheme.bodyMedium?.copyWith(color: AppColors.statusError)),
      ),
      data: (model) {
        if (model == null) {
          return Center(
            child: Text('Client not found.', style: textTheme.titleMedium),
          );
        }
        return _ClientDetailBody(client: model);
      },
    );
  }
}

class _ClientDetailBody extends ConsumerWidget {
  const _ClientDetailBody({required this.client});

  final Client client;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth > 900;

      return SingleChildScrollView(
        padding: EdgeInsets.all(desktop ? 24 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Breadcrumb(name: client.displayName),
            const SizedBox(height: 16),
            _HeaderCard(client: client, desktop: desktop),
            const SizedBox(height: 24),
            if (client.closure != null) ...[
              AccountClosureCard(client: client),
              const SizedBox(height: 24),
            ],
            if (desktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 35,
                    child: Column(
                      children: [
                        _SubscriptionCard(client: client),
                        const SizedBox(height: 24),
                        _InsightCard(insight: client.notes),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                      flex: 65,
                      child: _StoredInventoryCard(clientId: client.id)),
                ],
              )
            else ...[
              _SubscriptionCard(client: client),
              const SizedBox(height: 24),
              _InsightCard(insight: client.notes),
              const SizedBox(height: 24),
              _StoredInventoryCard(clientId: client.id),
            ],
            const SizedBox(height: 24),
            Text('Invoices', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            InvoiceTable(
              invoices: ref.watch(clientInvoicesProvider(client.id)),
              client: client,
              canSettle: true,
              onRetry: () => ref.invalidate(clientInvoicesProvider(client.id)),
            ),
            const SizedBox(height: 24),
            _JobHistoryCard(clientId: client.id),
          ],
        ),
      );
    });
  }
}

// -------------------------------------------------------------- breadcrumb

class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back, size: 20),
          onPressed: () => context.go('/admin/clients'),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text.rich(
            TextSpan(
              style: textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
              children: [
                const TextSpan(text: 'Clients / '),
                TextSpan(
                  text: name,
                  style: textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- header card

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.client, required this.desktop});

  final Client client;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final identity = Row(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.accent, width: 2.5),
          ),
          child: InitialsAvatar(name: client.displayName, size: 72),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(client.displayName, style: textTheme.headlineSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  _contactRow(Icons.mail_outline, client.email, textTheme),
                  _contactRow(Icons.phone_outlined, client.phone, textTheme),
                  _contactRow(
                      Icons.location_on_outlined, client.address.line1, textTheme),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    // A closed account is a record: nothing more to edit or book. Wrap,
    // not Row: three actions don't fit one line on a phone.
    final actions = client.isClosed
        ? const StatusChip(status: 'archived', label: 'Closed')
        : Wrap(
      // 8, not 12: Edit, New job and ⋮ then fit one line on a phone.
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: Size(0, context.buttonHeight),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          onPressed: () => ClientFormDialog.show(context, existing: client),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Edit profile'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            minimumSize: Size(0, context.buttonHeight),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          onPressed: () => context.go('/admin/jobs/new'),
          icon: const Icon(Icons.add),
          label: const Text('New job'),
        ),
        if (!client.isClosing)
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: const Icon(Icons.more_vert),
            onSelected: (_) => StartClosureDialog.show(context, client),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'close',
                child: ListTile(
                  leading: Icon(Icons.lock_outline),
                  title: Text('Close account…'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
      ],
    );

    return Container(
      // 16 on phones like every other card, so the actions fit one line.
      padding: EdgeInsets.all(context.cardPadding),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.md,
        boxShadow: [AppTheme.cardShadow],
      ),
      child: desktop
          ? Row(children: [Expanded(child: identity), actions])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [identity, const SizedBox(height: 16), actions],
            ),
    );
  }

  Widget _contactRow(IconData icon, String value, TextTheme textTheme) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Text(value,
            style: textTheme.bodyMedium
                ?.copyWith(color: AppColors.textSecondary)),
      ],
    );
  }
}

// ------------------------------------------------------------ billing card

/// Storage billing for one client: per-unit monthly rates from the shared
/// price list (the same numbers as the website), billed monthly.
class _SubscriptionCard extends ConsumerWidget {
  const _SubscriptionCard({required this.client});

  final Client client;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final units = ref.watch(clientUnitsProvider(client.id)).valueOrNull ??
        const <StorageUnit>[];
    final bill = StorageBill.fromUnits(units, ref.watch(priceCatalogProvider));
    final outstanding = (ref.watch(clientInvoicesProvider(client.id))
                .valueOrNull ??
            const <Invoice>[])
        .where((invoice) => invoice.isOpen)
        .fold<double>(0, (sum, invoice) => sum + invoice.amount);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [AppTheme.cardShadow],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Billing', style: textTheme.titleMedium),
              StatusChip(status: client.subscriptionStatus.name),
            ],
          ),
          const SizedBox(height: 20),
          Text('MONTHLY STORAGE',
              style: textTheme.bodySmall?.copyWith(letterSpacing: 0.8)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatZar(bill.monthlyZar), style: textTheme.headlineSmall),
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(' /mo', style: textTheme.bodySmall),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _fieldColumn(
                  'Billing',
                  Text('Monthly', style: textTheme.bodyMedium),
                  textTheme,
                ),
              ),
              Expanded(
                child: _fieldColumn(
                  'Units billed',
                  Text('${bill.billableUnits.length}',
                      style: textTheme.bodyMedium),
                  textTheme,
                ),
              ),
            ],
          ),
          if (bill.unpricedUnits > 0) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.statusWarningBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      size: 18, color: AppColors.statusWarning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${bill.unpricedUnits} '
                      'unit${bill.unpricedUnits == 1 ? ' has' : 's have'} '
                      'no size, so ${bill.unpricedUnits == 1 ? 'it is' : 'they are'} '
                      'not billed. Set a size on the unit page.',
                      style: textTheme.bodySmall
                          ?.copyWith(color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (outstanding > 0) ...[
            const SizedBox(height: 20),
            Text('OUTSTANDING',
                style: textTheme.bodySmall?.copyWith(letterSpacing: 0.8)),
            const SizedBox(height: 4),
            Text(formatZarExact(outstanding),
                style: textTheme.titleMedium?.copyWith(
                    color: client.subscriptionStatus ==
                            SubscriptionStatus.pastDue
                        ? AppColors.statusError
                        : null)),
          ],
        ],
      ),
    );
  }

  Widget _fieldColumn(String label, Widget value, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.bodySmall),
        const SizedBox(height: 4),
        value,
      ],
    );
  }
}

// ------------------------------------------------------------ insight card

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.insight});

  final String? insight;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.insights, color: AppColors.sky, size: 22),
              const SizedBox(width: 10),
              Text(
                'Logistics Insight',
                style: textTheme.titleMedium
                    ?.copyWith(color: AppColors.sky),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            insight ??
                'No insight recorded for this client yet. Notes added by '
                    'operations will appear here.',
            style: textTheme.bodyMedium
                ?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------- stored inventory card

class _StoredInventoryCard extends ConsumerStatefulWidget {
  const _StoredInventoryCard({required this.clientId});

  final String clientId;

  @override
  ConsumerState<_StoredInventoryCard> createState() =>
      _StoredInventoryCardState();
}

class _StoredInventoryCardState extends ConsumerState<_StoredInventoryCard> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final boxes = ref.watch(clientUnitsProvider(widget.clientId));
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(24),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Stored Inventory', style: textTheme.titleMedium),
                    Text('Active boxes under custody',
                        style: textTheme.bodySmall),
                  ],
                ),
              ),
              SizedBox(
                width: 200,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'Filter boxes...',
                    prefixIcon: Icon(Icons.search,
                        size: 18, color: AppColors.textSecondary),
                    isDense: true,
                  ),
                  onChanged: (value) =>
                      setState(() => _filter = value.toLowerCase()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          boxes.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (error, _) => Text('Could not load boxes: $error',
                style: textTheme.bodyMedium
                    ?.copyWith(color: AppColors.statusError)),
            data: (list) => _buildGrid(list, textTheme),
          ),
        ],
      ),
    );
  }

  Widget _buildGrid(List<StorageUnit> all, TextTheme textTheme) {
    final list = _filter.isEmpty
        ? all
        : all
            .where((box) =>
                box.qrCodeId.toLowerCase().contains(_filter) ||
                box.label.toLowerCase().contains(_filter))
            .toList();

    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          all.isEmpty
              ? 'No boxes in custody for this client yet.'
              : 'No boxes match the filter.',
          style:
              textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      );
    }

    final visible = list.take(6).toList();

    return Column(
      children: [
        LayoutBuilder(builder: (context, constraints) {
          final columns = constraints.maxWidth > 640 ? 3 : 2;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 0.95,
            ),
            itemCount: visible.length,
            itemBuilder: (context, index) =>
                _MiniBoxCard(box: visible[index]),
          );
        }),
        if (list.length > visible.length) ...[
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => context.go('/admin/inventory'),
            child: Text('View All ${list.length} Boxes'),
          ),
        ],
      ],
    );
  }
}

class _MiniBoxCard extends StatelessWidget {
  const _MiniBoxCard({required this.box});

  final StorageUnit box;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.go('/admin/inventory/${box.id}'),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                child: Container(
                  width: double.infinity,
                  color: AppColors.border.withValues(alpha: 0.4),
                  child: const Icon(Icons.inventory_2_outlined,
                      size: 36, color: AppColors.textSecondary),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          box.qrCodeId.isEmpty ? 'Unlabelled' : box.qrCodeId,
                          style: textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.arrow_forward,
                          size: 16, color: AppColors.textSecondary),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    box.label.isEmpty ? 'Unlabelled' : box.label,
                    style: textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  StatusChip(status: box.status.name),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------- job history card

class _JobHistoryCard extends ConsumerWidget {
  const _JobHistoryCard({required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(clientJobsProvider(clientId));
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
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                    child:
                        Text('Job History', style: textTheme.headlineSmall)),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: () => context.go('/admin/jobs'),
                  child: const Text('View All Jobs'),
                ),
              ],
            ),
          ),
          jobs.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Text('Could not load jobs: $error',
                  style: textTheme.bodyMedium
                      ?.copyWith(color: AppColors.statusError)),
            ),
            data: (list) => list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Text('No jobs recorded for this client yet.',
                        style: textTheme.bodyMedium
                            ?.copyWith(color: AppColors.textSecondary)),
                  )
                : _buildTable(context, ref, list, textTheme),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(BuildContext context, WidgetRef ref, List<Job> jobs,
      TextTheme textTheme) {
    final invoices =
        ref.watch(clientInvoicesProvider(clientId)).valueOrNull ?? const [];
    final now = DateTime.now();
    Widget headerCell(String label, {required int flex}) => Expanded(
          flex: flex,
          child: Text(label,
              style: textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600, letterSpacing: 0.5)),
        );

    return TableScroll(
  minWidth: 880,
  child: Column(
          children: [
            Container(
              color: AppColors.surfaceContainer,
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  headerCell('REFERENCE', flex: 2),
                  headerCell('SERVICE TYPE', flex: 3),
                  headerCell('STATUS', flex: 2),
                  headerCell('DATE', flex: 2),
                  headerCell('BOXES', flex: 1),
                  headerCell('INVOICE', flex: 2),
                  headerCell('CONTRACT', flex: 2),
                ],
              ),
            ),
            for (final job in jobs)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        jobRef(job),
                        style: textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          Icon(
                            job.type == JobType.pickup
                                ? Icons.archive_outlined
                                : Icons.local_shipping_outlined,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            job.type == JobType.pickup
                                ? 'Pickup Service'
                                : 'Delivery Service',
                            style: textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: StatusChip(status: job.status.name),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        job.scheduledDate == null ? '' : DateFormat('MMM d, y').format(job.scheduledDate!),
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Text('${job.storageUnitIds.length}',
                          style: textTheme.bodyMedium),
                    ),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: switch (invoiceForOrder(job, invoices)) {
                          final invoice? => Builder(builder: (context) {
                              final status = invoiceStatus(invoice, now);
                              return StatusChip(
                                  status: status.chip, label: status.label);
                            }),
                          null => Text('—', style: textTheme.bodyMedium),
                        },
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _ContractCell(job: job),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
);
  }
}

/// A pickup's contract on the client's job history: signed (the PDF once
/// filed), sent and waiting, or nothing.
class _ContractCell extends ConsumerWidget {
  const _ContractCell({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    if (job.type != JobType.pickup) return Text('—', style: tt.bodyMedium);
    final path = job.contractPath;
    if (path != null && path.isNotEmpty) {
      return TextButton.icon(
        style: TextButton.styleFrom(
            padding: EdgeInsets.zero, minimumSize: const Size(0, 36)),
        onPressed: () => openDocument(context, ref, path),
        icon: const Icon(Icons.description_outlined, size: 16),
        label: const Text('Signed · PDF'),
      );
    }
    if (job.clientSignedAt != null) {
      return StatusChip(
          status: job.driverSignedAt != null ? 'completed' : 'inProgress',
          label: job.driverSignedAt != null ? 'Signed' : 'Client signed');
    }
    if (job.contractAwaitingClient) {
      return const StatusChip(status: 'pending', label: 'Sent');
    }
    return Text('—', style: tt.bodyMedium);
  }
}
