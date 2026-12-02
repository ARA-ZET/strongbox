import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/storage_unit.dart';
import 'package:strong_box/core/utils/storage_until.dart';

/// SAST midnight of [y]-[m]-[d] as the instant Firestore holds.
DateTime sast(int y, int m, int d) =>
    DateTime.utc(y, m, d).subtract(const Duration(hours: 2));

StorageUnit unit(
  String id, {
  int rate = 195,
  DateTime? start,
  DateTime? through,
  RateChange? change,
}) => StorageUnit(
  id: id,
  tenantId: 't',
  clientId: 'c',
  status: StorageStatus.inStorage,
  monthlyRateZar: rate,
  billingStart: start ?? sast(2026, 11, 14),
  billedThrough: through ?? sast(2026, 12, 14),
  rateChange: change,
);

void main() {
  test('months clamp to the last day, like billing', () {
    expect(
      addMonthsClamped(DateTime.utc(2027, 1, 31), 1),
      DateTime.utc(2027, 2, 28),
    );
    expect(
      addMonthsClamped(DateTime.utc(2026, 11, 30), 3),
      DateTime.utc(2027, 2, 28),
    );
    expect(
      addMonthsClamped(DateTime.utc(2026, 12, 2), -1),
      DateTime.utc(2026, 11, 2),
    );
    // 3 months ahead of 10:00 SAST on 2 Dec.
    expect(
      lastReturnDay(DateTime.utc(2026, 12, 2, 8)),
      DateTime.utc(2027, 3, 2),
    );
    // 23:30 SAST is still that SAST day, though it's the next day in UTC+3.
    expect(
      sastDay(DateTime.utc(2026, 12, 2, 21, 30)),
      DateTime.utc(2026, 12, 2),
    );
  });

  test('every renewal up to and on the return day is still paid', () {
    final units = [
      unit('a'),
      // A cycle from the 20th, at R90.
      unit(
        'b',
        rate: 90,
        start: sast(2026, 11, 20),
        through: sast(2026, 12, 20),
      ),
    ];
    // Back on 19 Dec: only a's renewal on 14 Dec.
    var estimate = storageBeforeReturn(units, DateTime(2026, 12, 19));
    expect(estimate.payments.map((p) => (p.day, p.amountZar, p.items)), [
      (DateTime.utc(2026, 12, 14), 195, 1),
    ]);
    // Back on 20 Jan: b renews that morning, before the driver comes.
    estimate = storageBeforeReturn(units, DateTime(2027, 1, 20));
    expect(estimate.payments.map((p) => (p.day, p.amountZar)), [
      (DateTime.utc(2026, 12, 14), 195),
      (DateTime.utc(2026, 12, 20), 90),
      (DateTime.utc(2027, 1, 14), 195),
      (DateTime.utc(2027, 1, 20), 90),
    ]);
    expect(estimate.totalZar, 570);
  });

  test('renewals on the same day are one payment', () {
    final estimate = storageBeforeReturn([
      unit('a'),
      unit('b'),
    ], DateTime(2026, 12, 14));
    expect(estimate.payments.single.amountZar, 390);
    expect(estimate.payments.single.items, 2);
  });

  test('a noticed price applies from its day', () {
    final estimate = storageBeforeReturn([
      unit(
        'a',
        change: RateChange(rateZar: 220, effectiveFrom: sast(2027, 1, 14)),
      ),
    ], DateTime(2027, 2, 1));
    expect(estimate.payments.map((p) => p.amountZar), [195, 220]);
  });

  test('nothing to pay before an early return; unbilled units are skipped', () {
    expect(
      storageBeforeReturn([unit('a')], DateTime(2026, 12, 10)).isEmpty,
      isTrue,
    );
    final unbilled = StorageUnit(
      id: 'x',
      tenantId: 't',
      clientId: 'c',
      monthlyRateZar: 195,
    );
    expect(
      storageBeforeReturn([unbilled], DateTime(2027, 3, 1)).isEmpty,
      isTrue,
    );
  });

  test('the last payment can be skipped by coming back a day earlier', () {
    final estimate = storageBeforeReturn([unit('a')], DateTime(2027, 1, 20));
    expect(
      estimate.avoidable(DateTime(2026, 12, 3))?.day,
      DateTime.utc(2027, 1, 14),
    );
    // Not when the day before is already too soon to book.
    final soon = storageBeforeReturn([unit('a')], DateTime(2026, 12, 14));
    expect(soon.avoidable(DateTime(2026, 12, 14)), isNull);
  });
}
