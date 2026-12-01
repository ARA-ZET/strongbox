import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/job.dart';
import 'package:strong_box/core/utils/phone.dart';
import 'package:strong_box/features/driver/providers/driver_jobs_providers.dart';
import 'package:strong_box/features/driver/utils/driver_step_hint.dart';
import 'package:strong_box/features/driver/utils/job_address.dart';

Job _job({
  JobType type = JobType.pickup,
  JobStatus status = JobStatus.inProgress,
  DateTime? departedAt,
  DateTime? arrivedAt,
  List<String> scanned = const [],
  List<String> notCollected = const [],
  List<String> received = const [],
  List<String> handedOver = const [],
  List<String> photoIds = const [],
  String? clientName,
  String? clientPhone,
}) =>
    Job(
      id: 'job-1',
      tenantId: 't',
      clientId: 'client-1',
      type: type,
      status: status,
      storageUnitIds: const ['u1', 'u2', 'u3'],
      departedAt: departedAt,
      arrivedAt: arrivedAt,
      scannedUnitIds: scanned,
      notCollectedUnitIds: notCollected,
      receivedUnitIds: received,
      handedOverUnitIds: handedOver,
      photoIds: photoIds,
      clientName: clientName,
      clientPhone: clientPhone,
    );

void main() {
  final now = DateTime(2026, 12, 1, 9);

  group('driverStepHint walks a pickup from the road to the facility', () {
    test('nothing to say before the start or once it is done', () {
      expect(driverStepHint(_job(status: JobStatus.assigned)), isNull);
      expect(driverStepHint(_job(status: JobStatus.completed)), isNull);
      expect(driverStepHint(_job(status: JobStatus.cancelled)), isNull);
    });

    test('on the way, then scan and photograph each box, then the contract',
        () {
      expect(driverStepHint(_job(departedAt: now)), contains('at the door'));
      expect(driverStepHint(_job(departedAt: now, arrivedAt: now)),
          contains('Scan each box, then photograph it'));
      final scanned = _job(
          departedAt: now, arrivedAt: now, scanned: const ['u1', 'u2', 'u3']);
      // A box scanned without its photo (camera closed): photograph it.
      expect(
          driverStepHint(
              scanned.copyWith(photographedUnitIds: const ['u1', 'u2'])),
          contains('"Needs photo"'));
      final ready =
          scanned.copyWith(photographedUnitIds: const ['u1', 'u2', 'u3']);
      expect(driverStepHint(ready), contains('Go through the contract'));
      expect(driverStepHint(ready.copyWith(contractSentAt: now)),
          contains("on the client's phone"));
      expect(
          driverStepHint(ready.copyWith(
              contractSentAt: now,
              clientSignedAt: now,
              clientSignedOn: SignedOn.clientPhone)),
          contains('Countersign to finish'));
    });

    test('an item marked not here no longer holds up the scan step', () {
      final job = _job(
          departedAt: now,
          arrivedAt: now,
          scanned: const ['u1', 'u2'],
          notCollected: const ['u3'],
          photoIds: const ['p1']).copyWith(
        photographedUnitIds: const ['u1', 'u2'],
      );
      expect(driverStepHint(job), contains('Go through the contract'));
    });

    test('a delivery still needs one photo, then the client signs', () {
      final delivery = _job(
          type: JobType.delivery,
          scanned: const ['u1', 'u2', 'u3'],
          departedAt: now,
          arrivedAt: now,
          handedOver: const ['u1', 'u2', 'u3']);
      expect(driverStepHint(delivery), contains('at least one photo'));
      expect(driverStepHint(delivery.copyWith(photoIds: const ['p1'])),
          contains('Hand your phone to the client'));
    });

    test('collected: scan in at the facility', () {
      expect(driverStepHint(_job(status: JobStatus.collected)),
          contains('scan each item in'));
    });

    test('a delivery loads first, then hands over at the door', () {
      final delivery = _job(type: JobType.delivery);
      expect(driverStepHint(delivery), contains('out of storage'));
      expect(
          driverStepHint(delivery.copyWith(
              scannedUnitIds: const ['u1', 'u2', 'u3'])),
          contains('when you set off'));
      expect(
          driverStepHint(delivery.copyWith(
              scannedUnitIds: const ['u1', 'u2', 'u3'],
              departedAt: now,
              arrivedAt: now)),
          contains('hand it over'));
    });

    test('a supply drop-off needs no photo before signing', () {
      expect(
          driverStepHint(_job(
              type: JobType.supplyDrop, departedAt: now, arrivedAt: now)),
          contains('Hand your phone'));
    });
  });

  group('ScanStep counts what is left', () {
    test('collecting skips items marked not here', () {
      final job = _job(scanned: const ['u1'], notCollected: const ['u3']);
      expect(ScanStep.collect.total(job), 2);
      expect(ScanStep.collect.remaining(job), ['u2']);
    });

    test('receiving counts what was collected, in manifest order', () {
      final job = _job(
          status: JobStatus.collected,
          scanned: const ['u1', 'u2'],
          notCollected: const ['u3'],
          received: const ['u2']);
      expect(ScanStep.receive.total(job), 2);
      expect(ScanStep.receive.remaining(job), ['u1']);
    });

    test('a delivery moves the whole manifest', () {
      final job = _job(type: JobType.delivery, handedOver: const ['u2']);
      expect(ScanStep.handOver.total(job), 3);
      expect(ScanStep.handOver.remaining(job), ['u1', 'u3']);
      expect(ScanStep.load.remaining(job), ['u1', 'u2', 'u3']);
    });
  });

  group('who the driver is visiting', () {
    test('the name saved on the job wins, then the lookup, then "Client"', () {
      final names = {'client-1': 'From lookup'};
      expect(jobClientName(_job(clientName: 'Thandi Nkosi'), names),
          'Thandi Nkosi');
      expect(jobClientName(_job(clientName: '  '), names), 'From lookup');
      expect(jobClientName(_job(), const {}), 'Client');
    });

    test('a call link only when the job has a phone', () {
      expect(jobClientPhoneUri(_job(clientPhone: '071 909 0839')),
          'tel:+27719090839');
      expect(jobClientPhoneUri(_job()), isNull);
      expect(jobClientPhoneUri(_job(clientPhone: 'n/a')), isNull);
    });
  });

  test('telUri folds the South African trunk 0 into +27', () {
    expect(telUri('071 909 0839'), 'tel:+27719090839');
    expect(telUri('+27 (0)71 909-0839'), 'tel:+27719090839');
    expect(telUri('+27 71 909 0839'), 'tel:+27719090839');
    expect(telUri(''), isNull);
    expect(telUri(null), isNull);
  });
}
