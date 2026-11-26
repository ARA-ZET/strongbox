import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/job.dart';
import 'package:strong_box/core/models/value_objects.dart';

void main() {
  Job pickup({required int onceOffZar, List<ChargeLine> lines = const []}) =>
      Job(
        id: 'job-1',
        tenantId: 'strongbox-default',
        type: JobType.pickup,
        clientId: 'client-1',
        status: JobStatus.collected,
        scheduledDate: DateTime(2026, 12, 1),
        timeWindow: TimeWindow.morning,
        address: const Address(line1: '12 Long St', city: 'Cape Town'),
        onceOffZar: onceOffZar,
        onceOffLines: lines,
      );

  const lines = [
    ChargeLine(label: 'Collection · Small Van', amountZar: 650),
    ChargeLine(label: 'Return delivery · Small Van', amountZar: 650),
    ChargeLine(label: 'Bubble wrap roll × 2', amountZar: 100),
  ];

  test('the order shows the invoice lines when they add up', () {
    final job = pickup(onceOffZar: 1400, lines: lines);
    expect(job.itemisedCharges.map((l) => l.amountZar), [650, 650, 100]);
    expect(job.itemisedCharges.first.label, 'Collection · Small Van');
  });

  test('lines that do not add up, or none, fall back like billing does', () {
    expect(pickup(onceOffZar: 1500, lines: lines).itemisedCharges, isEmpty);
    expect(pickup(onceOffZar: 1400).itemisedCharges, isEmpty);
    expect(
      pickup(
        onceOffZar: 650,
        lines: const [ChargeLine(label: ' ', amountZar: 650)],
      ).itemisedCharges,
      isEmpty,
    );
  });

  test('old job docs without the field still parse', () {
    final json = pickup(onceOffZar: 650).toJson()..remove('onceOffLines');
    expect(Job.fromJson(json).onceOffLines, isEmpty);
  });
}
