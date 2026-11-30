import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/enums/app_enums.dart';
import '../../../core/models/client.dart';
import '../../../core/models/invoice.dart';
import '../../../core/providers/business_settings_provider.dart';
import '../../../core/providers/price_catalog_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_shadow.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/responsive.dart';
import '../../../core/utils/currency.dart';
import '../../../core/utils/invoice_pdf.dart';
import '../../../core/widgets/app_data_table.dart';
import '../../../core/widgets/error_retry.dart';
import '../../../core/widgets/status_chip.dart';
import '../providers/billing_providers.dart';
import 'pay_online.dart';

final _date = DateFormat('d MMM y');

/// A client's invoices: period, reference, amount, due date, status and a
/// PDF download. With [canSettle] (admin), open invoices also get
/// "Mark paid" and "Void"; with [canPay] (the client's own billing page),
/// "Pay online".
class InvoiceTable extends ConsumerWidget {
  const InvoiceTable({
    super.key,
    required this.invoices,
    required this.client,
    this.canSettle = false,
    this.canPay = false,
    this.onRetry,
  });

  final AsyncValue<List<Invoice>> invoices;
  final Client client;
  final bool canSettle;
  final bool canPay;
  final VoidCallback? onRetry;

  static const _columns = [
    TableColumnSpec('Period', flex: 3),
    TableColumnSpec('Reference', flex: 3),
    TableColumnSpec('Amount', flex: 2),
    TableColumnSpec('Due', flex: 2),
    TableColumnSpec('Status', flex: 2),
    TableColumnSpec('', flex: 2),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final now = DateTime.now();

    return invoices.when(
      loading: () =>
          const AppDataTable(columns: _columns, rows: [], isLoading: true),
      error: (error, _) => ErrorRetry(error: error, onRetry: onRetry),
      data: (list) {
        if (list.isEmpty) {
          return Container(
            width: double.infinity,
            padding: EdgeInsets.all(context.cardPadding),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.md,
              boxShadow: AppShadow.card,
            ),
            child: Text(
              'No invoices yet — the first one is issued when we collect your '
              'items.',
              style: tt.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          );
        }
        if (context.isCompact) {
          // Phones: a six-column table scrolls the amount, status and Pay
          // off-screen, so each invoice stacks into one row instead.
          return Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.md,
              boxShadow: AppShadow.card,
            ),
            child: Column(
              children: [
                for (final (index, invoice) in list.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  _CompactInvoiceRow(
                    invoice: invoice,
                    overdue: invoice.isOverdue(now),
                    menu: _InvoiceMenu(
                        invoice: invoice,
                        client: client,
                        canSettle: canSettle,
                        canPay: canPay),
                  ),
                ],
              ],
            ),
          );
        }
        return AppDataTable(
          columns: _columns,
          minWidth: 760,
          rows: [
            for (final invoice in list)
              [
                Text(invoice.description ?? 'Storage',
                    style: tt.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                SelectableText(invoice.reference, style: tt.bodyMedium),
                Text(formatZarExact(invoice.amount),
                    style:
                        tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                Text(
                  invoice.dueAt == null ? '—' : _date.format(invoice.dueAt!),
                  style: tt.bodyMedium?.copyWith(
                      color: invoice.isOverdue(now)
                          ? AppColors.statusError
                          : null),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatusChip(
                      status: invoice.isOverdue(now)
                          ? 'pastDue'
                          : invoice.status.name),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: _InvoiceMenu(
                      invoice: invoice,
                      client: client,
                      canSettle: canSettle,
                      canPay: canPay),
                ),
              ],
          ],
        );
      },
    );
  }
}

/// One invoice on a phone: reference + status, what and when, amount, and
/// the same actions menu as the table.
class _CompactInvoiceRow extends StatelessWidget {
  const _CompactInvoiceRow({
    required this.invoice,
    required this.overdue,
    required this.menu,
  });

  final Invoice invoice;
  final bool overdue;
  final Widget menu;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final what = invoice.description ?? 'Storage';
    final due = invoice.dueAt == null
        ? null
        : 'Due ${_date.format(invoice.dueAt!)}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.md, AppSpacing.sm + 4, AppSpacing.xs, AppSpacing.sm + 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(invoice.reference,
                          style: tt.titleSmall, maxLines: 1),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusChip(
                        status: overdue ? 'pastDue' : invoice.status.name),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  due == null ? what : '$what · $due',
                  style: tt.bodySmall?.copyWith(
                      color: overdue ? AppColors.statusError : null),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(formatZarExact(invoice.amount), style: tt.titleMedium),
              ],
            ),
          ),
          menu,
        ],
      ),
    );
  }
}

enum _Action { download, pay, markPaid, voidInvoice }

class _InvoiceMenu extends ConsumerWidget {
  const _InvoiceMenu({
    required this.invoice,
    required this.client,
    required this.canSettle,
    required this.canPay,
  });

  final Invoice invoice;
  final Client client;
  final bool canSettle;
  final bool canPay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settle = canSettle && invoice.status == PaymentStatus.open;
    final pay = canPay && invoice.isOpen && invoice.amount > 0;
    return PopupMenuButton<_Action>(
      tooltip: 'Invoice actions',
      icon: const Icon(Icons.more_horiz, color: AppColors.textSecondary),
      onSelected: (action) => switch (action) {
        _Action.download => _download(context, ref),
        _Action.pay => payInvoiceOnline(context, ref, invoice),
        _Action.markPaid => showDialog<void>(
            context: context,
            builder: (_) => _SettleDialog(invoice: invoice, paid: true)),
        _Action.voidInvoice => showDialog<void>(
            context: context,
            builder: (_) => _SettleDialog(invoice: invoice, paid: false)),
      },
      itemBuilder: (_) => [
        if (pay)
          const PopupMenuItem(value: _Action.pay, child: Text('Pay online')),
        const PopupMenuItem(
            value: _Action.download, child: Text('Download PDF')),
        if (settle) ...[
          const PopupMenuItem(
              value: _Action.markPaid, child: Text('Mark paid…')),
          const PopupMenuItem(
              value: _Action.voidInvoice, child: Text('Void…')),
        ],
      ],
    );
  }

  Future<void> _download(BuildContext context, WidgetRef ref) async {
    try {
      await printInvoice(
        invoice,
        client: client,
        business: ref.read(businessSettingsProvider),
        prices: ref.read(priceCatalogProvider),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not create the PDF: $error')));
      }
    }
  }
}

/// Mark paid (optional note on how) or void (reason required).
class _SettleDialog extends ConsumerStatefulWidget {
  const _SettleDialog({required this.invoice, required this.paid});

  final Invoice invoice;
  final bool paid;

  @override
  ConsumerState<_SettleDialog> createState() => _SettleDialogState();
}

class _SettleDialogState extends ConsumerState<_SettleDialog> {
  final _text = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!widget.paid && _text.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final actions = ref.read(invoiceActionsProvider.notifier);
    try {
      if (widget.paid) {
        await actions.markPaid(widget.invoice, note: _text.text);
      } else {
        await actions.voidInvoice(widget.invoice, _text.text);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(
          content: Text(widget.paid
              ? '${widget.invoice.reference} marked paid'
              : '${widget.invoice.reference} voided')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
          SnackBar(content: Text('Could not update the invoice: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoice;
    final tt = Theme.of(context).textTheme;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.paid ? 'Mark invoice paid' : 'Void invoice'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${invoice.reference} · ${formatZarExact(invoice.amount)}',
              style: tt.titleSmall,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _text,
              autofocus: true,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: widget.paid
                    ? 'Payment note (optional)'
                    : 'Reason (required)',
                hintText: widget.paid
                    ? 'e.g. EFT received 12 Nov, FNB'
                    : 'e.g. Units returned in October',
              ),
            ),
            if (!widget.paid)
              Text('The client will no longer owe this invoice.',
                  style: tt.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: widget.paid
              ? null
              : ElevatedButton.styleFrom(
                  backgroundColor: AppColors.statusError,
                  foregroundColor: AppColors.onAccent),
          onPressed: _saving ? null : _submit,
          child: Text(widget.paid ? 'Mark paid' : 'Void invoice'),
        ),
      ],
    );
  }
}
