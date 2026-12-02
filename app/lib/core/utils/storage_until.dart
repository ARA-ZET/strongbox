import 'dart:math' as math;

import '../models/storage_unit.dart';

/// What a client still pays for items before they come back on a chosen
/// day: every monthly renewal on or before it (the daily run bills at
/// 06:00, before the driver arrives). Mirrors the billing functions —
/// `addMonths` / `nextPeriod` in functions/src/billing.js and the noticed
/// rate changes in `buildInvoice`.
///
/// Days are SAST calendar days held as UTC midnights, so time zones never
/// shift them.

const _sastOffset = Duration(hours: 2);

/// How far ahead a return can be booked (functions/src/delivery.js
/// `MAX_MONTHS_AHEAD`).
const maxReturnMonthsAhead = 3;

/// The SAST calendar day of [instant].
DateTime sastDay(DateTime instant) {
  final local = instant.toUtc().add(_sastOffset);
  return DateTime.utc(local.year, local.month, local.day);
}

/// A day picked in the app's calendar, whatever the device's time zone.
DateTime calendarDay(DateTime picked) =>
    DateTime.utc(picked.year, picked.month, picked.day);

/// [day] plus [months] calendar months, on the same day of the month or
/// the month's last day when it has no such day (31 Jan + 1 = 28 Feb).
DateTime addMonthsClamped(DateTime day, int months) {
  final first = DateTime.utc(day.year, day.month + months);
  final lastDay = DateTime.utc(first.year, first.month + 1, 0).day;
  return DateTime.utc(first.year, first.month, math.min(day.day, lastDay));
}

/// The last day a return can be booked for, from [now]: 3 months ahead.
DateTime lastReturnDay(DateTime now) =>
    addMonthsClamped(sastDay(now), maxReturnMonthsAhead);

/// One renewal before the return: its day, what it costs for the chosen
/// items and how many of them renew that day.
class ReturnPayment {
  const ReturnPayment(this.day, this.amountZar, this.items);

  final DateTime day;
  final int amountZar;
  final int items;
}

/// The renewals the chosen items still have before they come back.
class ReturnEstimate {
  const ReturnEstimate(this.payments);

  /// In date order.
  final List<ReturnPayment> payments;

  bool get isEmpty => payments.isEmpty;
  int get totalZar => payments.fold(0, (sum, p) => sum + p.amountZar);

  /// The last renewal, if booking the day before it would skip it and that
  /// day is still bookable (on or after [earliest]).
  ReturnPayment? avoidable(DateTime earliest) {
    if (payments.isEmpty) return null;
    final last = payments.last;
    final dayBefore = last.day.subtract(const Duration(days: 1));
    return dayBefore.isBefore(calendarDay(earliest)) ? null : last;
  }
}

/// The renewals of [units] on or before [returnDay] (a calendar day).
/// Units not billed yet, or with no recorded rate, are left out.
ReturnEstimate storageBeforeReturn(
  Iterable<StorageUnit> units,
  DateTime returnDay,
) {
  final day = calendarDay(returnDay);
  final byDay = <DateTime, (int, int)>{};
  for (final unit in units) {
    final billedThrough = unit.billedThrough;
    if (billedThrough == null || unit.monthlyRateZar <= 0) continue;
    final next = sastDay(billedThrough);
    final start = sastDay(unit.billingStart ?? billedThrough);
    final change = unit.rateChange;
    final changeFrom = change?.effectiveFrom == null || change!.rateZar <= 0
        ? null
        : sastDay(change.effectiveFrom!);
    // A cycle is at most a few years ahead; the cap guards bad data.
    for (var months = 0; months < 1200; months++) {
      final renewal = addMonthsClamped(start, months);
      if (renewal.isBefore(next)) continue;
      if (renewal.isAfter(day)) break;
      final rate = changeFrom != null && !renewal.isBefore(changeFrom)
          ? change!.rateZar
          : unit.monthlyRateZar;
      final (amount, count) = byDay[renewal] ?? (0, 0);
      byDay[renewal] = (amount + rate, count + 1);
    }
  }
  final days = byDay.keys.toList()..sort();
  return ReturnEstimate([
    for (final d in days) ReturnPayment(d, byDay[d]!.$1, byDay[d]!.$2),
  ]);
}
