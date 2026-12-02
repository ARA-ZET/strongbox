import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:strong_box/core/models/price_notice.dart';
import 'package:strong_box/core/theme/app_theme.dart';
import 'package:strong_box/features/billing/widgets/price_notice_card.dart';

final _now = DateTime(2026, 12, 2, 10);

PriceNotice notice(
  String id, {
  String direction = 'increase',
  DateTime? from,
  DateTime? issued,
}) {
  final start = from ?? DateTime(2027, 1, 14);
  return PriceNotice(
    id: id,
    reference: 'PN-20261202-7K3QX9-$id',
    direction: direction,
    currentMonthlyZar: 195,
    newMonthlyZar: 220,
    effectiveFrom: direction == 'withdrawn' ? null : start,
    issuedAt: issued ?? DateTime(2026, 12, 2),
    pdfPath: 'documents/c/notices/$id.pdf',
    lines: [
      PriceNoticeLine(
        unitId: 'u1',
        oldRateZar: 195,
        newRateZar: 220,
        effectiveFrom: direction == 'withdrawn' ? null : start,
        withdrawn: direction == 'withdrawn',
      ),
    ],
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test("the server's summary reads back, with or without a date", () {
    final summary = PriceNoticeSummary.fromMap({
      'clients': 6,
      'items': 14,
      'increases': 9,
      'decreases': 5,
      'withdrawn': 0,
      'effectiveFrom': '2026-12-13T22:00:00.000Z',
      'currentMonthlyZar': 2340,
      'newMonthlyZar': 2610,
      'sent': 0,
    });
    expect(summary.clients, 6);
    expect(summary.effectiveFrom, DateTime.utc(2026, 12, 13, 22));
    expect(summary.isEmpty, isFalse);
    expect(PriceNoticeSummary.fromMap({}).isEmpty, isTrue);
  });

  test('a notice drops off a month after its last change starts', () {
    final shown = PriceNoticeCard.current([
      notice('a'), // starts 14 Jan
      notice('b', from: DateTime(2026, 10, 1)), // long started
      notice('c', from: DateTime(2026, 11, 20)), // started 12 days ago
      notice('d', direction: 'withdrawn'), // issued today
      notice('e', direction: 'withdrawn', issued: DateTime(2026, 9, 1)),
    ], _now);
    expect(shown.map((n) => n.id), ['a', 'c', 'd']);
  });

  testWidgets('Billing says what changes, when, and links the letter', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: PriceNoticeCard(
              notices: [
                notice('a'),
                notice('d', direction: 'withdrawn'),
              ],
              now: _now,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Price change from 14 Jan 2027'), findsOneWidget);
    expect(
      find.textContaining('R195 a month now, R220 once the new prices'),
      findsOneWidget,
    );
    expect(find.text('Notice PN-20261202-7K3QX9-a'), findsOneWidget);
    expect(find.text('A price change is cancelled'), findsOneWidget);
  });

  testWidgets('nothing shows without notices', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: PriceNoticeCard(notices: [])),
        ),
      ),
    );
    expect(find.byType(Container), findsNothing);
  });
}
