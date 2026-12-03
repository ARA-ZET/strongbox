import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/job.dart';
import 'package:strong_box/core/models/storage_unit.dart';
import 'package:strong_box/features/admin/providers/jobs_providers.dart';
import 'package:strong_box/repositories/job_repository.dart';

const _t = 'strongbox-default';

StorageUnit _unit(String id, {String? jobId, bool received = true}) =>
    StorageUnit(
      id: id,
      tenantId: _t,
      clientId: 'c1',
      status: StorageStatus.inTransit,
      jobId: jobId,
      receivedAt: received ? DateTime(2026, 9, 1) : null,
    );

Job _delivery(String id, JobStatus status) => Job(
      id: id,
      tenantId: _t,
      clientId: 'c1',
      type: JobType.delivery,
      status: status,
    );

void main() {
  test('a supply drop-off lands at least a calendar day before its pickup',
      () {
    final pickup = DateTime(2026, 12, 10, 8);
    expect(supplyDropFits(drop: DateTime(2026, 12, 9, 17), pickup: pickup),
        isTrue);
    // Same day, even earlier in the day, is too late to pack.
    expect(supplyDropFits(drop: DateTime(2026, 12, 10, 6), pickup: pickup),
        isFalse);
    expect(supplyDropFits(drop: DateTime(2026, 12, 11), pickup: pickup),
        isFalse);
  });

  test('items back from a delivery wait to be checked in; ones out on a '
      'delivery under way do not', () {
    final units = [
      _unit('cancelled', jobId: null), // its delivery was cancelled
      _unit('rebooked', jobId: 'd-rebooked'),
      _unit('on-the-road', jobId: 'd-live'),
      _unit('coming-in', jobId: 'p1', received: false), // a pickup's
    ];
    final jobs = [
      _delivery('d-rebooked', JobStatus.assigned),
      _delivery('d-live', JobStatus.inProgress),
    ];
    expect(backFromDelivery(units, jobs).map((u) => u.id),
        ['cancelled', 'rebooked']);
  });
}
