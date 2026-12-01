import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/app_enums.dart';
import '../utils/timestamp_converter.dart';

part 'invoice.freezed.dart';
part 'invoice.g.dart';

/// A client's storage invoice (doc 03, doc 23).
///
/// The first is issued when the client signs for a pickup — one line per
/// unit collected, for its first month, plus the job's once-off charges
/// (pickup vehicle, supplies, packing help). Each unit then renews monthly
/// from that day (`dailyInvoices` Cloud Function). Clients pay online or by
/// EFT quoting [reference]; an admin marks an EFT [PaymentStatus.paid]. The
/// app never creates invoices or changes amounts.
@freezed
class Invoice with _$Invoice {
  const Invoice._();

  const factory Invoice({
    required String id,
    required String tenantId,
    required String clientId,

    /// EFT reference, e.g. `INV-202611-AB12CD`.
    @Default('') String reference,

    /// Rand, VAT inclusive.
    @Default(0) double amount,
    @Default('zar') String currency,
    @Default(PaymentStatus.open) PaymentStatus status,
    String? description,
    @Default([]) List<InvoiceLine> lines,

    /// Once-off job charges on this invoice.
    @Default([]) List<InvoiceCharge> charges,
    @Default(0) int unitCount,

    /// Billable units with no size — not on this invoice.
    @Default(0) int unpricedUnitCount,
    String? pdfUrl,

    /// The invoice PDF in Storage, built by the onInvoiceCreated Cloud
    /// Function (null on invoices issued before it existed — the app builds
    /// those itself).
    String? pdfPath,

    /// Once paid: the receipt's number (`RCT-…`) and its PDF in Storage,
    /// built by onInvoiceUpdated.
    String? receiptNumber,
    String? receiptPath,
    @NullableTimestampConverter() DateTime? periodStart,
    @NullableTimestampConverter() DateTime? periodEnd,
    @NullableTimestampConverter() DateTime? dueAt,
    @NullableTimestampConverter() DateTime? paidAt,
    String? paidBy,

    /// How it was paid, e.g. "EFT 12 Nov, FNB ref 8841".
    String? paymentNote,
    String? voidReason,
    @Default(false) bool isDeleted,
    @NullableTimestampConverter() DateTime? createdAt,
    @NullableTimestampConverter() DateTime? updatedAt,
  }) = _Invoice;

  factory Invoice.fromJson(Map<String, dynamic> json) =>
      _$InvoiceFromJson(json);

  factory Invoice.fromFirestore(DocumentSnapshot doc) =>
      Invoice.fromJson({...doc.data()! as Map<String, dynamic>, 'id': doc.id});

  bool get isOpen => status == PaymentStatus.open;

  /// Open and past its due date.
  bool isOverdue(DateTime now) =>
      isOpen && dueAt != null && dueAt!.isBefore(now);
}

/// One storage unit on an [Invoice].
@freezed
class InvoiceLine with _$InvoiceLine {
  const factory InvoiceLine({
    required String unitId,
    @Default('') String qrCodeId,
    @Default('') String label,
    String? priceKey,
    @Default(0) int rateZar,
  }) = _InvoiceLine;

  factory InvoiceLine.fromJson(Map<String, dynamic> json) =>
      _$InvoiceLineFromJson(json);
}

/// A once-off job charge on an [Invoice].
@freezed
class InvoiceCharge with _$InvoiceCharge {
  const factory InvoiceCharge({
    required String jobId,
    @Default('') String label,
    @Default(0) int amountZar,
  }) = _InvoiceCharge;

  factory InvoiceCharge.fromJson(Map<String, dynamic> json) =>
      _$InvoiceChargeFromJson(json);
}
