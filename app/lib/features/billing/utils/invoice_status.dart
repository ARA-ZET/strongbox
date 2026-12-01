import '../../../core/enums/app_enums.dart';
import '../../../core/models/invoice.dart';
import '../../../core/models/job.dart';

/// An invoice's state as clients and admins read it — the [StatusChip]
/// key (its colour) and the word on it. One wording everywhere: the order
/// page, the orders list, Billing and the admin job sheet.
({String chip, String label}) invoiceStatus(Invoice invoice, DateTime now) =>
    switch (invoice.status) {
      PaymentStatus.paid => (chip: 'paid', label: 'Paid'),
      PaymentStatus.voided => (chip: 'voided', label: 'Void'),
      PaymentStatus.uncollectible => (chip: 'unpaid', label: 'Written off'),
      PaymentStatus.open when invoice.isOverdue(now) =>
        (chip: 'pastDue', label: 'Overdue'),
      PaymentStatus.open => (chip: 'open', label: 'Unpaid'),
    };

/// The invoice [job] started: the one its sign-off raised (`invoicedIn`, or
/// for invoices issued before pickups were stamped, the id ending in the
/// job's), else null — not signed for yet, or never billed.
Invoice? invoiceForOrder(Job job, Iterable<Invoice> invoices) {
  for (final invoice in invoices) {
    if (invoice.isDeleted) continue;
    if (invoice.id == job.invoicedIn || invoice.id.endsWith('_${job.id}')) {
      return invoice;
    }
  }
  return null;
}

/// Paid invoices, newest payment first — the client's receipts.
List<Invoice> receiptsFrom(Iterable<Invoice> invoices) => [
      for (final invoice in invoices)
        if (invoice.status == PaymentStatus.paid && !invoice.isDeleted)
          invoice,
    ]..sort((a, b) => (b.paidAt ?? b.updatedAt ?? DateTime(0))
        .compareTo(a.paidAt ?? a.updatedAt ?? DateTime(0)));

/// How it was paid, in a few words: "Paid online", "EFT", or the note an
/// admin left when marking it paid.
String paymentMethodLabel(Invoice invoice) {
  if (invoice.paidBy == 'paystack') return 'Paid online';
  final note = invoice.paymentNote?.trim();
  return note == null || note.isEmpty ? 'EFT' : note;
}
