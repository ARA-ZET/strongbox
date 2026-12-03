import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../utils/timestamp_converter.dart';

part 'price_notice.freezed.dart';
part 'price_notice.g.dart';

/// A formal notice that the storage price of items a client has stored is
/// changing — `priceNotices/{id}`, written by the announcePriceChange
/// function (functions/src/repricing.js) and filed as a PDF ([pdfPath]).
@freezed
class PriceNotice with _$PriceNotice {
  const PriceNotice._();

  const factory PriceNotice({
    required String id,
    @Default('') String tenantId,
    @Default('') String clientId,
    @Default('') String reference,

    /// `increase`, `decrease`, `mixed` or `withdrawn`.
    @Default('increase') String direction,
    @Default(30) int noticeDays,
    @Default([]) List<PriceNoticeLine> lines,

    /// What the listed items cost a month now, and once every change has
    /// started.
    @Default(0) int currentMonthlyZar,
    @Default(0) int newMonthlyZar,

    /// The earliest change; null when the notice only withdraws one.
    @NullableTimestampConverter() DateTime? effectiveFrom,
    @NullableTimestampConverter() DateTime? issuedAt,
    String? pdfPath,
  }) = _PriceNotice;

  factory PriceNotice.fromJson(Map<String, dynamic> json) =>
      _$PriceNoticeFromJson(json);

  factory PriceNotice.fromFirestore(DocumentSnapshot doc) =>
      PriceNotice.fromJson({
        ...doc.data()! as Map<String, dynamic>,
        'id': doc.id,
      });

  bool get isWithdrawal => direction == 'withdrawn';

  /// Lines that change a price (not ones withdrawing an earlier change).
  List<PriceNoticeLine> get changes =>
      lines.where((line) => !line.withdrawn).toList();
}

/// One item on a [PriceNotice].
@freezed
class PriceNoticeLine with _$PriceNoticeLine {
  const factory PriceNoticeLine({
    @Default('') String unitId,
    @Default('') String qrCodeId,
    @Default('') String label,
    @Default(0) int oldRateZar,
    @Default(0) int newRateZar,
    @NullableTimestampConverter() DateTime? effectiveFrom,
    @Default(false) bool withdrawn,
  }) = _PriceNoticeLine;

  factory PriceNoticeLine.fromJson(Map<String, dynamic> json) =>
      _$PriceNoticeLineFromJson(json);
}

/// What sending a price notice would do (or did), from the
/// announcePriceChange function.
class PriceNoticeSummary {
  const PriceNoticeSummary({
    this.clients = 0,
    this.items = 0,
    this.increases = 0,
    this.decreases = 0,
    this.withdrawn = 0,
    this.effectiveFrom,
    this.currentMonthlyZar = 0,
    this.newMonthlyZar = 0,
    this.sent = 0,
  });

  factory PriceNoticeSummary.fromMap(Map<String, dynamic> map) {
    int number(String key) => (map[key] as num?)?.toInt() ?? 0;
    final from = map['effectiveFrom'] as String?;
    return PriceNoticeSummary(
      clients: number('clients'),
      items: number('items'),
      increases: number('increases'),
      decreases: number('decreases'),
      withdrawn: number('withdrawn'),
      effectiveFrom: from == null ? null : DateTime.parse(from),
      currentMonthlyZar: number('currentMonthlyZar'),
      newMonthlyZar: number('newMonthlyZar'),
      sent: number('sent'),
    );
  }

  /// Clients with items on older prices.
  final int clients;
  final int items;
  final int increases;
  final int decreases;
  final int withdrawn;

  /// The earliest day a new price would start.
  final DateTime? effectiveFrom;
  final int currentMonthlyZar;
  final int newMonthlyZar;

  /// Notices sent (0 for a preview).
  final int sent;

  bool get isEmpty => items == 0;
}
