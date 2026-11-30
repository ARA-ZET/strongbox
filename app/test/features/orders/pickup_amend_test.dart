import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/constants/price_list.g.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/job.dart';
import 'package:strong_box/core/models/price_catalog.dart';
import 'package:strong_box/features/orders/providers/pickup_amend_providers.dart';

Job _job({
  JobType type = JobType.pickup,
  JobStatus status = JobStatus.assigned,
  DateTime? arrivedAt,
}) =>
    Job(
      id: 'job-1',
      tenantId: 'strongbox-default',
      clientId: 'client-1',
      type: type,
      status: status,
      arrivedAt: arrivedAt,
    );

void main() {
  group('who can change a pickup, and when', () {
    final atDoor = _job(status: JobStatus.inProgress, arrivedAt: DateTime(2026));

    test('the client until the driver arrives', () {
      for (final status in [
        JobStatus.pendingConfirmation,
        JobStatus.scheduled,
        JobStatus.assigned,
        JobStatus.inProgress, // on the way
      ]) {
        expect(canAmendPickup(_job(status: status), PickupEditor.client),
            isTrue, reason: status.name);
      }
      expect(canAmendPickup(atDoor, PickupEditor.client), isFalse);
    });

    test('the driver only at the door', () {
      expect(canAmendPickup(atDoor, PickupEditor.driver), isTrue);
      expect(canAmendPickup(_job(), PickupEditor.driver), isFalse);
      expect(
          canAmendPickup(
              _job(status: JobStatus.inProgress), PickupEditor.driver),
          isFalse);
    });

    test('nobody once the client has signed, or on other jobs', () {
      for (final editor in PickupEditor.values) {
        for (final status in [
          JobStatus.collected,
          JobStatus.completed,
          JobStatus.cancelled,
        ]) {
          expect(
              canAmendPickup(
                  _job(status: status, arrivedAt: DateTime(2026)), editor),
              isFalse,
              reason: '${editor.name} ${status.name}');
        }
        expect(canAmendPickup(_job(type: JobType.delivery), editor), isFalse);
      }
    });
  });

  group('an item priced by its measured size', () {
    const rate = MeasuredItemPrice(perM3Zar: 200);

    // The same cases as functions/test/amend.test.js — the preview must
    // match what the amendPickup function charges.
    test('volume × rate, rounded up, with no minimum', () {
      expect(MeasuredItemPrice.volumeM3(200, 80, 90), 1.44);
      expect(rate.monthlyFor(1.44), 288);
      expect(rate.monthlyFor(MeasuredItemPrice.volumeM3(150, 70, 70)), 148);
      expect(MeasuredItemPrice.volumeM3(30, 30, 30), 0.03);
      expect(rate.monthlyFor(0.03), 6);
      expect(MeasuredItemPrice.volumeM3(1, 1, 1), 0.01);
      // Boxes by their exact litres: 45 L at R185/m³ = R8.33 → R9.
      expect(const MeasuredItemPrice(perM3Zar: 185).boxMonthly(45), 9);
    });

    test('the default price list offers it', () {
      expect(PriceList.catalog.offersMeasured, isTrue);
      expect(PriceList.catalog.measuredItem.perM3Zar, greaterThan(0));
    });

    test('round-trips with the price list document keys', () {
      final json = rate.toJson();
      expect(json['price'], 200);
      expect(json.containsKey('minMonthly'), isFalse);
      expect(MeasuredItemPrice.fromJson(json), rate);
    });
  });
}
