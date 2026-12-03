import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/widgets/status_chip.dart';

/// WCAG contrast ratio of [a] on [b] (alpha ignored: chip text is opaque).
double _contrast(Color a, Color b) {
  double lum(Color c) {
    double ch(double v) =>
        v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  final (hi, lo) = lum(a) > lum(b) ? (lum(a), lum(b)) : (lum(b), lum(a));
  return (hi + 0.05) / (lo + 0.05);
}

/// Status chips must tell stages apart at a glance — by hue *and* icon —
/// stay readable, and never overflow the cell they sit in.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('each stage of an order has its own tone', () {
    final tones = [
      JobStatus.pendingConfirmation,
      JobStatus.assigned,
      JobStatus.inProgress,
      JobStatus.completed,
      JobStatus.cancelled,
    ].map((s) => StatusTone.of(s.name)).toList();
    expect(tones.toSet().length, tones.length, reason: '$tones');
  });

  test('each stage of an item has its own tone', () {
    final tones = [
      StorageStatus.pendingPickup,
      StorageStatus.inTransit,
      StorageStatus.inStorage,
      StorageStatus.cancelled,
    ].map((s) => StatusTone.of(s.name)).toList();
    expect(tones.toSet().length, tones.length, reason: '$tones');
  });

  test('a booked return reads as booked, not on the move', () {
    // Returns can be booked weeks ahead; the item stays on the shelf.
    expect(StatusTone.of(StorageStatus.pendingDelivery.name), StatusTone.booked);
    expect(StorageStatus.pendingDelivery.label, 'Delivery booked');
  });

  test('statuses read the same in chips and in labels', () {
    for (final status in [
      ...StorageStatus.values.map((s) => (s.name, s.label)),
      ...JobStatus.values.map((s) => (s.name, s.label)),
    ]) {
      expect(StatusChip.labelFor(status.$1), status.$2, reason: status.$1);
    }
    expect(StatusChip.labelFor('pastDue'), SubscriptionStatus.pastDue.label);
  });

  test('unpaid and overdue invoices look different', () {
    expect(StatusTone.of('open'), isNot(StatusTone.of('pastDue')));
    expect(StatusTone.of('paid'), StatusTone.done);
  });

  test('no two tones share a fill or an icon', () {
    final fills = StatusTone.values.map((t) => t.colours.$1).toSet();
    final icons = StatusTone.values.map((t) => t.icon).toSet();
    expect(fills.length, StatusTone.values.length);
    expect(icons.length, StatusTone.values.length);
  });

  test('chip text passes AA (4.5:1) on its own fill', () {
    for (final tone in StatusTone.values) {
      final (fill, ink, _) = tone.colours;
      expect(_contrast(ink, fill), greaterThanOrEqualTo(4.5),
          reason: '$tone: ${_contrast(ink, fill).toStringAsFixed(2)}:1');
    }
  });

  test('enum chip colours come from the tones', () {
    for (final status in JobStatus.values) {
      expect(status.chipBgColour, StatusTone.of(status.name).colours.$1);
    }
    for (final status in StorageStatus.values) {
      expect(status.chipTextColour, StatusTone.of(status.name).colours.$2);
    }
  });

  testWidgets('chips shrink in a narrow column and fit an open row',
      (tester) async {
    final statuses = [
      ...JobStatus.values.map((s) => s.name),
      ...StorageStatus.values.map((s) => s.name),
      'outOfService',
      'maintenance',
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          children: [
            for (final status in statuses) ...[
              // A 72px table cell (admin Vehicles' Status column).
              SizedBox(
                width: 72,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: StatusChip(status: status),
                ),
              ),
              // Beside a name in a row, as on list tiles.
              Row(children: [
                const Expanded(child: Text('Pieter van der Merwe')),
                StatusChip(status: status),
              ]),
            ],
          ],
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
  });
}
