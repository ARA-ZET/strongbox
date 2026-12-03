/// The three critical user flows (Stage 7.7), driven through the real
/// providers and the real Firestore repositories on an in-memory Firestore,
/// so batches, transactions, unit status changes and audit events are all
/// exercised. Push, email and invoices happen server-side and are covered by
/// functions/test-emulator.
library;

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/errors/app_exception.dart';
import 'package:strong_box/core/models/value_objects.dart';
import 'package:strong_box/core/models/job.dart';
import 'package:strong_box/core/models/photo.dart';
import 'package:strong_box/features/admin/providers/inventory_providers.dart';
import 'package:strong_box/features/admin/providers/jobs_providers.dart';
import 'package:strong_box/features/auth/providers/auth_provider.dart';
import 'package:strong_box/features/client/providers/client_providers.dart';
import 'package:strong_box/features/driver/providers/driver_jobs_providers.dart';
import 'package:strong_box/repositories/booking_repository.dart';
import 'package:strong_box/repositories/photo_repository.dart';
import 'package:strong_box/repositories/repository_providers.dart';

const _tenant = 'strongbox-default';

class _FakeUser implements User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Storage stand-in: records the signature path and hands back a URL.
class _FakePhotoRepository implements PhotoRepository {
  final signatures = <String>[];
  final unitPhotos = <String>[];

  @override
  Future<String> addUnitPhoto({
    required String tenantId,
    required String unitId,
    required Uint8List bytes,
    required PhotoType type,
    required String storagePath,
    required String uploadedBy,
  }) async {
    unitPhotos.add('$unitId $type $storagePath $uploadedBy');
    return 'photo-${unitPhotos.length}';
  }

  /// Driver captures, as `entityId storagePath`.
  final captures = <String>[];

  @override
  Future<String> upload({
    required String tenantId,
    required Uint8List bytes,
    required PhotoType type,
    required String entityType,
    required String entityId,
    required String storagePath,
    String? jobId,
    required String uploadedBy,
  }) async {
    captures.add('$entityId $storagePath');
    return 'capture-${captures.length}';
  }

  @override
  Future<String> uploadSignature(
      {required Uint8List png, required String storagePath}) async {
    signatures.add(storagePath);
    return 'https://storage.test/$storagePath';
  }

  @override
  Future<List<Photo>> getForEntity(String entityId) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeFirebaseFirestore db;
  late _FakePhotoRepository photos;

  setUp(() async {
    db = FakeFirebaseFirestore();
    photos = _FakePhotoRepository();
    await db.collection('clients').doc('client-1').set({
      'tenantId': _tenant,
      'primaryUserId': 'client-user',
      'displayName': 'Thandi Nkosi',
      'phone': '071 909 0839',
      'address': {'line1': '12 Long St', 'city': 'Cape Town'},
      'isDeleted': false,
    });
  });

  ProviderContainer containerFor(String uid,
      {List<Override> extra = const []}) {
    final container = ProviderContainer(overrides: [
      ...extra,
      firestoreProvider.overrideWithValue(db),
      photoRepositoryProvider.overrideWithValue(photos),
      authStateProvider.overrideWith((ref) => Stream.value(_FakeUser(uid))),
      currentActorIdProvider.overrideWithValue(uid),
      currentUserIdProvider.overrideWithValue(uid),
    ]);
    addTearDown(container.dispose);
    return container;
  }

  Future<void> seedUnits(StorageStatus status, {String? jobId}) async {
    for (final id in ['u1', 'u2']) {
      await db.collection('storageUnits').doc(id).set({
        'tenantId': _tenant,
        'clientId': 'client-1',
        'qrCodeId': 'SBX-000${id.substring(1)}-A1',
        'label': 'Box $id',
        'priceKey': 'small',
        'monthlyRateZar': 195,
        'status': status.name,
        'jobId': jobId,
        'isDeleted': false,
      });
    }
  }

  Future<Map<String, String>> unitStatuses() async {
    final snap = await db.collection('storageUnits').get();
    return {for (final d in snap.docs) d.id: d['status'] as String};
  }

  Future<List<String>> auditActions() async {
    final snap = await db.collection('auditEvents').get();
    return snap.docs.map((d) => d['action'] as String).toList();
  }

  /// The admin Jobs list, as the Jobs screen reads it.
  Future<List<Job>> adminJobsList() async {
    final admin = containerFor('admin-1');
    final sub = admin.listen(allJobsProvider, (_, _) {});
    addTearDown(sub.close);
    return admin.read(allJobsProvider.future);
  }

  test('1. an admin creates a delivery and it appears in the Jobs list',
      () async {
    await seedUnits(StorageStatus.inStorage);
    final admin = containerFor('admin-1');

    await admin.read(jobMutationsProvider.notifier).submit(NewJobData(
          type: JobType.delivery,
          clientId: 'client-1',
          unitIds: const {'u1', 'u2'},
          scheduledDate: DateTime(2026, 11, 3),
          timeWindow: TimeWindow.afternoon,
          driverId: 'driver-1',
        ));

    final jobs = await adminJobsList();
    expect(jobs, hasLength(1));
    final job = jobs.single;
    expect(job.type, JobType.delivery);
    expect(job.status, JobStatus.assigned); // driver chosen in the wizard
    expect(job.driverId, 'driver-1');
    // Drivers can't read client records: who to ask for travels on the job.
    expect(job.clientName, 'Thandi Nkosi');
    expect(job.clientPhone, '071 909 0839');
    expect(job.storageUnitIds, unorderedEquals(['u1', 'u2']));
    expect(await unitStatuses(),
        {'u1': 'pendingDelivery', 'u2': 'pendingDelivery'});
    expect(await auditActions(), ['jobCreated']);
  });

  /// A job doc as the bookPickup / requestDelivery functions write it.
  Future<void> seedJob(String id, Map<String, dynamic> fields) =>
      db.collection('jobs').doc(id).set({
        'tenantId': _tenant,
        'clientId': 'client-1',
        'driverId': null,
        'status': 'pendingConfirmation',
        'timeWindow': 'morning',
        'storageUnitIds': ['u1', 'u2'],
        'scannedUnitIds': <String>[],
        'receivedUnitIds': <String>[],
        'handedOverUnitIds': <String>[],
        'isDeleted': false,
        ...fields,
      });

  Future<Map<String, dynamic>> unitData(String id) async =>
      (await db.collection('storageUnits').doc(id).get()).data()!;

  test('2. a booked pickup: confirm, collect at the door, receive at the '
      'facility', () async {
    await seedJob('job-1', {'type': 'pickup', 'source': 'quote'});
    await seedUnits(StorageStatus.pendingPickup, jobId: 'job-1');
    final admin = containerFor('admin-1');
    final driver = containerFor('driver-1');
    final actions = driver.read(driverJobActionsProvider.notifier);
    final jobs = driver.read(jobRepositoryProvider);
    Future<Job> job() async => (await jobs.getJob('job-1'))!;

    // Ops confirms and dispatches in one go.
    await admin
        .read(jobMutationsProvider.notifier)
        .confirm(await job(), driverId: 'driver-1');
    expect((await job()).status, JobStatus.assigned);
    expect((await job()).confirmedBy, 'admin-1');
    expect((await job()).clientName, 'Thandi Nkosi');
    expect((await job()).clientPhone, '071 909 0839');

    // Starting a pickup means leaving for the client; units stay put.
    await actions.startJob(await job());
    expect((await job()).status, JobStatus.inProgress);
    expect((await job()).departedAt, isNotNull);
    expect(scanStepFor(await job()), isNull); // not there yet
    await actions.markArrived(await job());
    expect(scanStepFor(await job()), ScanStep.collect);
    expect(await unitStatuses(), {'u1': 'pendingPickup', 'u2': 'pendingPickup'});

    expect(ScanStep.collect.total(await job()), 2);

    // Scan each label as the scanner screen does — the job comes back as it
    // was just before the scan, which the scanner counts what's left from —
    // then photograph that box: the camera opens on the box just scanned.
    for (final (code, left) in [('SBX-0001-A1', 1), ('SBX-0002-A1', 0)]) {
      final unit = await driver.read(unitByScanProvider(code).future);
      expect(unit, isNotNull, reason: code);
      final before = await actions.confirmUnit('job-1', unit!.id,
          step: ScanStep.collect);
      expect(ScanStep.collect.remaining(before), contains(unit.id));
      expect(ScanStep.collect.remaining(await job()), hasLength(left));
      expect((await job()).unphotographedUnitIds, [unit.id]);
      await actions.uploadCapturePhoto('job-1', unit.id, Uint8List(1));
      expect((await job()).photographedUnitIds, contains(unit.id));
    }
    expect((await job()).allUnitsScanned, isTrue);
    expect((await job()).allCollectedPhotographed, isTrue);
    expect(photos.captures, [
      startsWith('u1 $_tenant/jobs/job-1/driver-photos/'),
      startsWith('u2 $_tenant/jobs/job-1/driver-photos/'),
    ]);
    expect(await unitStatuses(), {'u1': 'inTransit', 'u2': 'inTransit'});

    // The client signs on the driver's phone; the driver countersigns.
    // Without the countersignature the contract isn't complete.
    await expectLater(
        actions.completeJob(await job(), Uint8List.fromList([1, 2, 3])),
        throwsA(isA<AppException>()
            .having((e) => e.message, 'message', contains('Countersign'))));
    await actions.completeJob(await job(), Uint8List.fromList([1, 2, 3]),
        recipientName: 'Thandi',
        driverPng: Uint8List.fromList([4, 5]),
        driverName: 'Sipho Dlamini');
    final collected = await job();
    expect(collected.status, JobStatus.collected); // not stored yet
    expect(collected.recipientName, 'Thandi');
    expect(collected.clientSignatureUrl,
        'https://storage.test/$_tenant/jobs/job-1/signature.png');
    expect(collected.clientSignedOn, SignedOn.driverPhone);
    expect(collected.clientSignedAt, isNotNull);
    expect(collected.driverSignatureUrl,
        'https://storage.test/$_tenant/jobs/job-1/driver-signature.png');
    expect(collected.driverSignerName, 'Sipho Dlamini');
    expect(collected.driverSignedAt, isNotNull);
    expect(await unitStatuses(), {'u1': 'inTransit', 'u2': 'inTransit'});
    expect(scanStepFor(collected), ScanStep.receive);

    // At the facility each scan puts a unit in storage at a bay.
    await actions.confirmUnit('job-1', 'u1', step: ScanStep.receive, bay: 'B-12');
    expect((await job()).status, JobStatus.collected);
    await actions.confirmUnit('job-1', 'u2', step: ScanStep.receive);
    final done = await job();
    expect(done.status, JobStatus.completed);
    expect(await unitStatuses(), {'u1': 'inStorage', 'u2': 'inStorage'});
    expect((await unitData('u1'))['warehouseLocationId'], 'B-12');
    expect(await auditActions(), containsAll([
      'jobConfirmed', 'jobStarted', 'driverArrived', 'qrScanned',
      'jobCollected', 'unitReceived',
    ]));
  });

  test('3. a client requests a delivery; ops confirms; the driver loads, '
      'hands over and the client signs', () async {
    await seedUnits(StorageStatus.inStorage);
    final booking = _FakeBooking();
    final client = containerFor('client-user',
        extra: [bookingRepositoryProvider.overrideWithValue(booking)]);
    final sub = client.listen(currentClientProvider, (_, _) {});
    addTearDown(sub.close);
    expect((await client.read(currentClientProvider.future))!.id, 'client-1');

    client.read(deliveryRequestProvider.notifier)
      ..toggleUnit('u1')
      ..setSchedule(date: DateTime(2026, 11, 5), timeWindow: TimeWindow.morning)
      ..setInstructions('Ring the gate bell');
    expect(await client.read(deliveryRequestProvider.notifier).submit(),
        'delivery-1');
    expect(booking.requested, {
      'unitIds': ['u1'],
      'address': '12 Long St', // saved address by default
      'notes': 'Ring the gate bell',
    });

    // What requestDelivery writes server-side.
    await seedJob('delivery-1',
        {'type': 'delivery', 'source': 'request', 'storageUnitIds': ['u1']});
    await db.collection('storageUnits').doc('u1').update(
        {'status': 'pendingDelivery', 'jobId': 'delivery-1'});

    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);
    Future<Job> job() async => (await jobs.getJob('delivery-1'))!;
    await admin.read(jobMutationsProvider.notifier)
        .confirm(await job(), driverId: 'driver-1');

    final driver = containerFor('driver-1');
    final actions = driver.read(driverJobActionsProvider.notifier);
    await actions.startJob(await job());
    expect((await job()).departedAt, isNull); // loading at the facility
    expect(scanStepFor(await job()), ScanStep.load);
    await actions.confirmUnit('delivery-1', 'u1', step: ScanStep.load);
    expect(await unitStatuses(), {'u1': 'inTransit', 'u2': 'inStorage'});
    await actions.markDeparted(await job());
    await actions.markArrived(await job());
    expect(scanStepFor(await job()), ScanStep.handOver);
    await actions.confirmUnit('delivery-1', 'u1', step: ScanStep.handOver);
    await actions.completeJob(await job(), Uint8List.fromList([1]));

    expect((await job()).status, JobStatus.completed);
    expect(await unitStatuses(), {'u1': 'delivered', 'u2': 'inStorage'});
  });

  test('4. supplies first: confirming the pickup confirms its drop-off, '
      'which the client signs for', () async {
    await seedJob('pickup-1', {'type': 'pickup', 'source': 'quote',
      'suppliesFirst': true, 'linkedJobId': 'drop-1'});
    await seedJob('drop-1', {'type': 'supplyDrop', 'source': 'quote',
      'suppliesFirst': true, 'linkedJobId': 'pickup-1',
      'storageUnitIds': <String>[], 'emptyBoxes': {'small': 2},
      'supplies': [
        {'id': 'bubble-wrap', 'label': 'Bubble wrap', 'qty': 1, 'unitZar': 50},
      ]});
    final admin = containerFor('admin-1');
    expect(admin.read(jobsToConfirmProvider), isEmpty); // not loaded yet
    final jobs = admin.read(jobRepositoryProvider);

    await admin.read(jobMutationsProvider.notifier)
        .confirm((await jobs.getJob('pickup-1'))!, driverId: 'driver-1');
    final drop = (await jobs.getJob('drop-1'))!;
    expect(drop.status, JobStatus.assigned);
    expect(drop.driverId, 'driver-1');
    expect(drop.supplyItemCount, 3);

    final actions =
        containerFor('driver-1').read(driverJobActionsProvider.notifier);
    await actions.startJob(drop);
    await actions.markArrived((await jobs.getJob('drop-1'))!);
    await actions.completeJob(
        (await jobs.getJob('drop-1'))!, Uint8List.fromList([1]));
    expect((await jobs.getJob('drop-1'))!.status, JobStatus.completed);
    expect((await jobs.getJob('pickup-1'))!.status, JobStatus.assigned);
  });

  test('5. declining a booking cancels it and the items it created',
      () async {
    await seedJob('job-1', {'type': 'pickup', 'source': 'quote'});
    await seedUnits(StorageStatus.pendingPickup, jobId: 'job-1');
    final admin = containerFor('admin-1');
    final job = (await admin.read(jobRepositoryProvider).getJob('job-1'))!;

    await admin
        .read(jobMutationsProvider.notifier)
        .decline(job, "We don't collect there yet.");

    final declined = (await admin.read(jobRepositoryProvider).getJob('job-1'))!;
    expect(declined.status, JobStatus.cancelled);
    expect(declined.cancelReason, "We don't collect there yet.");
    expect(await unitStatuses(), {'u1': 'cancelled', 'u2': 'cancelled'});
    expect(await auditActions(), ['jobDeclined']);
  });

  test("declining a supplies-first booking from its drop-off also releases "
      "the pickup's items", () async {
    await seedJob('pickup-1', {'type': 'pickup', 'source': 'quote',
      'suppliesFirst': true, 'linkedJobId': 'drop-1'});
    await seedJob('drop-1', {'type': 'supplyDrop', 'source': 'quote',
      'suppliesFirst': true, 'linkedJobId': 'pickup-1',
      'storageUnitIds': <String>[]});
    await seedUnits(StorageStatus.pendingPickup, jobId: 'pickup-1');
    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);

    // The drop-off is in the Jobs list too, with its own Decline button.
    await admin
        .read(jobMutationsProvider.notifier)
        .decline((await jobs.getJob('drop-1'))!, 'Out of area.');

    expect((await jobs.getJob('drop-1'))!.status, JobStatus.cancelled);
    final pickup = (await jobs.getJob('pickup-1'))!;
    expect(pickup.status, JobStatus.cancelled);
    expect(pickup.cancelReason, 'Out of area.');
    expect(await unitStatuses(), {'u1': 'cancelled', 'u2': 'cancelled'});
    expect((await unitData('u1'))['jobId'], isNull);
  });

  test('cancelling a confirmed supplies-first pickup cancels its drop-off '
      'too', () async {
    await seedJob('pickup-1', {'type': 'pickup', 'source': 'quote',
      'suppliesFirst': true, 'linkedJobId': 'drop-1'});
    await seedJob('drop-1', {'type': 'supplyDrop', 'source': 'quote',
      'suppliesFirst': true, 'linkedJobId': 'pickup-1',
      'storageUnitIds': <String>[]});
    await seedUnits(StorageStatus.pendingPickup, jobId: 'pickup-1');
    final admin = containerFor('admin-1');
    final mutations = admin.read(jobMutationsProvider.notifier);
    final jobs = admin.read(jobRepositoryProvider);

    await mutations.confirm((await jobs.getJob('pickup-1'))!,
        driverId: 'driver-1');
    expect((await jobs.getJob('drop-1'))!.status, JobStatus.assigned);

    await mutations.cancelJob((await jobs.getJob('pickup-1'))!,
        reason: 'Client moved the date.');

    expect((await jobs.getJob('pickup-1'))!.status, JobStatus.cancelled);
    final drop = (await jobs.getJob('drop-1'))!;
    expect(drop.status, JobStatus.cancelled); // driver no longer goes out
    expect(drop.cancelReason, 'Client moved the date.');
    expect(await unitStatuses(), {'u1': 'cancelled', 'u2': 'cancelled'});
  });

  test('a supply drop-off already under way is not cancelled with its '
      'pickup', () async {
    await seedJob('pickup-1', {'type': 'pickup', 'source': 'quote',
      'status': 'assigned', 'driverId': 'driver-1',
      'suppliesFirst': true, 'linkedJobId': 'drop-1'});
    await seedJob('drop-1', {'type': 'supplyDrop', 'source': 'quote',
      'status': 'inProgress', 'driverId': 'driver-1',
      'suppliesFirst': true, 'linkedJobId': 'pickup-1',
      'storageUnitIds': <String>[]});
    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);

    await admin
        .read(jobMutationsProvider.notifier)
        .cancelJob((await jobs.getJob('pickup-1'))!);

    expect((await jobs.getJob('pickup-1'))!.status, JobStatus.cancelled);
    expect((await jobs.getJob('drop-1'))!.status, JobStatus.inProgress);
  });

  test('a client cancels their own order through the cancelOrder function',
      () async {
    final booking = _FakeBooking();
    final client = containerFor('client-user',
        extra: [bookingRepositoryProvider.overrideWithValue(booking)]);
    await seedJob('job-1', {'type': 'pickup', 'source': 'quote'});
    final job = (await client.read(jobRepositoryProvider).getJob('job-1'))!;

    await client
        .read(orderCancellationProvider.notifier)
        .cancel(job, reason: 'Moving next month');

    // Clients can't write jobs (firestore.rules): the function does it.
    expect(booking.cancelled, {'job-1': 'Moving next month'});
  });

  test("a driver can't start a job the client cancelled moments ago",
      () async {
    await seedJob('job-1',
        {'type': 'pickup', 'status': 'assigned', 'driverId': 'driver-1'});
    final driver = containerFor('driver-1');
    final jobs = driver.read(jobRepositoryProvider);
    final stale = (await jobs.getJob('job-1'))!; // still on the driver's screen

    // What cancelOrder writes server-side.
    await db.collection('jobs').doc('job-1').update(
        {'status': 'cancelled', 'cancelledBy': 'client'});

    await expectLater(
      driver.read(driverJobActionsProvider.notifier).startJob(stale),
      throwsA(isA<AppException>()
          .having((e) => e.message, 'message', contains('cancelled'))),
    );
    final job = (await jobs.getJob('job-1'))!;
    expect(job.status, JobStatus.cancelled);
    expect(job.departedAt, isNull);
  });

  test('the dashboard lists confirmed jobs that still need a driver, '
      'supply drop-offs included', () async {
    await seedJob('pickup-1', {'type': 'pickup', 'status': 'scheduled',
      'scheduledDate': DateTime(2026, 11, 20)});
    await seedJob('drop-1', {'type': 'supplyDrop', 'status': 'scheduled',
      'scheduledDate': DateTime(2026, 11, 18), 'linkedJobId': 'pickup-1',
      'storageUnitIds': <String>[]});
    await seedJob('assigned-1', {'type': 'delivery', 'status': 'assigned',
      'driverId': 'driver-1', 'scheduledDate': DateTime(2026, 11, 19)});
    await seedJob('pending-1', {'type': 'pickup'});
    final admin = containerFor('admin-1');
    final sub = admin.listen(allJobsProvider, (_, _) {});
    addTearDown(sub.close);
    await admin.read(allJobsProvider.future);

    expect(admin.read(jobsToDispatchProvider).map((j) => j.id),
        ['drop-1', 'pickup-1']); // soonest first
    expect(admin.read(jobsToConfirmProvider).map((j) => j.id), ['pending-1']);
  });

  test("assigning a driver later saves the client's name and phone on the "
      'job, and reassigning refreshes them', () async {
    await seedJob('job-1', {'type': 'pickup', 'source': 'quote'});
    await seedUnits(StorageStatus.pendingPickup, jobId: 'job-1');
    final mutations = containerFor('admin-1').read(jobMutationsProvider.notifier);
    final jobs = containerFor('admin-1').read(jobRepositoryProvider);
    Future<Job> job() async => (await jobs.getJob('job-1'))!;

    // Confirmed with no driver yet: nothing to pass on.
    await mutations.confirm(await job());
    expect((await job()).clientName, isNull);

    await mutations.assignDriver(await job(), 'driver-1');
    expect((await job()).clientName, 'Thandi Nkosi');
    expect((await job()).clientPhone, '071 909 0839');

    await db.collection('clients').doc('client-1').update({'phone': '082 555 0101'});
    await mutations.assignDriver(await job(), 'driver-2');
    expect((await job()).clientPhone, '082 555 0101');
  });

  test('a client photographs and describes a box while packing it',
      () async {
    await seedUnits(StorageStatus.pendingPickup);
    await db.collection('storageUnits').doc('u2').update({'status': 'inStorage'});
    final client = containerFor('client-user');
    final units = client.read(storageUnitRepositoryProvider);
    final packing = client.read(packingActionsProvider.notifier);
    final u1 = (await units.getUnit('u1'))!;
    expect(canPack(u1), isTrue);

    await packing.addPhoto(u1, Uint8List.fromList([1, 2]));
    await packing.addPhoto(u1, Uint8List.fromList([3]),
        type: PhotoType.exterior);
    expect(photos.unitPhotos, [
      allOf(startsWith('u1 PhotoType.interior $_tenant/storageUnits/u1/client/'),
          endsWith(' client-user')),
      startsWith('u1 PhotoType.exterior'),
    ]);

    await packing.saveNotes(u1, '  Winter clothes, boots  ');
    expect((await unitData('u1'))['description'], 'Winter clothes, boots');
    expect(await auditActions(), ['unitUpdated']);

    // Once it's with us, the box is read-only for the client.
    final u2 = (await units.getUnit('u2'))!;
    expect(canPack(u2), isFalse);
    expect(() => packing.addPhoto(u2, Uint8List.fromList([1])),
        throwsStateError);
  });

  test('a driver can\'t scan a unit off the manifest or skip a step',
      () async {
    await seedJob('job-1', {'type': 'pickup', 'status': 'inProgress',
      'driverId': 'driver-1', 'storageUnitIds': ['u1']});
    await seedUnits(StorageStatus.inStorage, jobId: 'job-1');
    final jobs = containerFor('driver-1').read(jobRepositoryProvider);
    final job = (await jobs.getJob('job-1'))!;
    await expectLater(jobs.collectUnit(job, 'u2', actorId: 'driver-1'),
        throwsA(isA<AppException>()));
    // u1 is already in storage — a pickup can't move it.
    await expectLater(jobs.collectUnit(job, 'u1', actorId: 'driver-1'),
        throwsA(isA<AppException>()));
    // Nobody signs before every unit is scanned.
    await expectLater(jobs.signOff(job, 'sig', actorId: 'driver-1'),
        throwsA(isA<AppException>()));
  });

  test('a short pickup: an item that is not there is written off, and the '
      'rest is signed for and received', () async {
    await seedJob('job-1', {
      'type': 'pickup',
      'source': 'quote',
      'status': 'assigned',
      'driverId': 'driver-1',
    });
    await seedUnits(StorageStatus.pendingPickup, jobId: 'job-1');
    final driver = containerFor('driver-1');
    final actions = driver.read(driverJobActionsProvider.notifier);
    final jobs = driver.read(jobRepositoryProvider);
    Future<Job> job() async => (await jobs.getJob('job-1'))!;

    await actions.startJob(await job());
    await actions.markArrived(await job());
    await actions.confirmUnit('job-1', 'u1', step: ScanStep.collect);
    // Without it the pickup could never be signed off.
    expect((await job()).allUnitsScanned, isFalse);
    expect(scanStepFor(await job()), ScanStep.collect);

    await actions.markNotCollected(await job(), 'u2');
    final short = await job();
    expect(short.notCollectedUnitIds, ['u2']);
    expect(short.expectedUnitIds, ['u1']);
    expect(short.allUnitsScanned, isTrue);
    expect(scanStepFor(short), isNull); // nothing left to scan
    // Cancelled, so it is never billed; and off the job.
    expect(await unitStatuses(), {'u1': 'inTransit', 'u2': 'cancelled'});
    expect((await unitData('u2'))['jobId'], isNull);
    // What is already on the truck can't be written off.
    await expectLater(actions.markNotCollected(await job(), 'u1'),
        throwsA(isA<AppException>()));

    await actions.uploadCapturePhoto('job-1', 'u1', Uint8List(1));
    await actions.completeJob(await job(), Uint8List.fromList([1]),
        driverPng: Uint8List.fromList([2]));
    expect((await job()).status, JobStatus.collected);
    // Receiving the one unit that came back completes the job.
    await actions.confirmUnit('job-1', 'u1', step: ScanStep.receive);
    expect((await job()).status, JobStatus.completed);
    expect(await unitStatuses(), {'u1': 'inStorage', 'u2': 'cancelled'});
  });

  /// A pickup at the door with both boxes scanned and photographed.
  Future<ProviderContainer> pickupReadyToSign() async {
    await seedJob('job-1', {
      'type': 'pickup',
      'source': 'quote',
      'status': 'inProgress',
      'driverId': 'driver-1',
      'clientName': 'Thandi Nkosi',
      'departedAt': DateTime(2026, 12, 1, 8),
      'arrivedAt': DateTime(2026, 12, 1, 9),
      'scannedUnitIds': ['u1', 'u2'],
      'photographedUnitIds': ['u1', 'u2'],
    });
    await seedUnits(StorageStatus.inTransit, jobId: 'job-1');
    return containerFor('driver-1');
  }

  test('the client signs the contract on their own phone and the driver '
      'countersigns', () async {
    final driver = await pickupReadyToSign();
    final actions = driver.read(driverJobActionsProvider.notifier);
    final jobs = driver.read(jobRepositoryProvider);
    Future<Job> job() async => (await jobs.getJob('job-1'))!;

    await actions.sendContract(await job());
    expect((await job()).contractSentAt, isNotNull);
    expect((await job()).contractAwaitingClient, isTrue);
    expect(await auditActions(), ['contractSent']);
    // The driver can't finish while the client is still signing.
    await expectLater(
        actions.completeJob(await job(), null,
            driverPng: Uint8List.fromList([2])),
        throwsA(isA<AppException>()
            .having((e) => e.message, 'message', contains('sign first'))));

    // The client signs in their app: the signContract function records it
    // (src/contract.js) — here, what it writes.
    final booking = _FakeBooking()
      ..onSign = (jobId, png, name) => db.collection('jobs').doc(jobId).update({
            'clientSignatureUrl': 'https://storage.test/client-signature.png',
            'clientConfirmMethod': 'signature',
            'clientSignedAt': DateTime(2026, 12, 1, 9, 30),
            'clientSignedOn': 'clientPhone',
            'recipientName': name,
          });
    final client = containerFor('client-user',
        extra: [bookingRepositoryProvider.overrideWithValue(booking)]);
    await client
        .read(contractSigningProvider.notifier)
        .sign(await job(), Uint8List.fromList([9]), name: 'Thandi Nkosi');
    expect((await job()).clientSignedOnTheirPhone, isTrue);
    expect((await job()).contractAwaitingClient, isFalse);

    await actions.completeJob(await job(), null,
        driverPng: Uint8List.fromList([2]), driverName: 'Sipho');
    final collected = await job();
    expect(collected.status, JobStatus.collected);
    // The client's own signature is kept as they gave it.
    expect(collected.clientSignatureUrl,
        'https://storage.test/client-signature.png');
    expect(collected.clientSignedOn, SignedOn.clientPhone);
    expect(collected.clientSignedAt, DateTime(2026, 12, 1, 9, 30));
    expect(collected.recipientName, 'Thandi Nkosi');
    expect(collected.driverSignatureUrl,
        'https://storage.test/$_tenant/jobs/job-1/driver-signature.png');
    // Nothing was signed for the client on the driver's phone.
    expect(photos.signatures,
        everyElement('$_tenant/jobs/job-1/driver-signature.png'));
    final audit = await db.collection('auditEvents')
        .where('action', isEqualTo: 'jobCollected').get();
    expect(audit.docs.single['metadata'], {'signedOn': 'clientPhone'});
  });

  test('no sign-off while a collected box has no photo', () async {
    final driver = await pickupReadyToSign();
    await db.collection('jobs').doc('job-1')
        .update({'photographedUnitIds': ['u1']});
    final actions = driver.read(driverJobActionsProvider.notifier);
    final jobs = driver.read(jobRepositoryProvider);
    final job = (await jobs.getJob('job-1'))!;
    expect(job.unphotographedUnitIds, ['u2']);

    await expectLater(
        actions.completeJob(job, Uint8List.fromList([1]),
            driverPng: Uint8List.fromList([2])),
        throwsA(isA<AppException>()
            .having((e) => e.message, 'message', contains('Photograph'))));
    expect((await jobs.getJob('job-1'))!.status, JobStatus.inProgress);
  });

  test('a sign-off on a stale list is refused: the item list changed at the '
      'door', () async {
    final driver = await pickupReadyToSign();
    final jobs = driver.read(jobRepositoryProvider);
    final onScreen = (await jobs.getJob('job-1'))!;
    // What amendPickup writes when an item is added at the door.
    await db.collection('jobs').doc('job-1').update({
      'storageUnitIds': ['u1', 'u2', 'u3'],
      'scannedUnitIds': ['u1', 'u2', 'u3'],
    });

    await expectLater(
        driver.read(driverJobActionsProvider.notifier).completeJob(
            onScreen, Uint8List.fromList([1]),
            driverPng: Uint8List.fromList([2])),
        throwsA(isA<AppException>()
            .having((e) => e.message, 'message', contains('list changed'))));
    expect((await jobs.getJob('job-1'))!.status, JobStatus.inProgress);
  });

  test("an admin can't dispatch a job the client cancelled moments ago",
      () async {
    await seedJob('job-1', {'type': 'pickup', 'source': 'quote'});
    await seedUnits(StorageStatus.pendingPickup, jobId: 'job-1');
    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);
    final stale = (await jobs.getJob('job-1'))!; // still on the admin's screen

    // What cancelOrder writes server-side.
    await db.collection('jobs').doc('job-1').update(
        {'status': 'cancelled', 'cancelledBy': 'client'});
    for (final id in ['u1', 'u2']) {
      await db.collection('storageUnits').doc(id)
          .update({'status': 'cancelled', 'jobId': null});
    }

    await expectLater(
      jobs.assignDriver(stale, 'driver-1', actorId: 'admin-1'),
      throwsA(isA<AppException>()
          .having((e) => e.message, 'message', contains('cancelled'))),
    );
    final job = (await jobs.getJob('job-1'))!;
    expect(job.status, JobStatus.cancelled); // not brought back to life
    expect(job.driverId, isNull);
    expect(await unitStatuses(), {'u1': 'cancelled', 'u2': 'cancelled'});
  });

  test('cancelling a delivery under way: items on the truck stay out until '
      'checked back in at the facility', () async {
    await seedJob('job-1', {
      'type': 'delivery',
      'status': 'inProgress',
      'driverId': 'driver-1',
      'scannedUnitIds': ['u1'],
    });
    await seedUnits(StorageStatus.pendingDelivery, jobId: 'job-1');
    // u1 is already scanned onto the truck (it was received long ago).
    await db.collection('storageUnits').doc('u1').update({
      'status': 'inTransit',
      'receivedAt': Timestamp.fromDate(DateTime(2026, 9, 1)),
    });
    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);

    await jobs.cancel((await jobs.getJob('job-1'))!, actorId: 'admin-1');

    expect((await jobs.getJob('job-1'))!.status, JobStatus.cancelled);
    // Never "in storage" unseen: u1 is physically still on the truck.
    expect(await unitStatuses(), {'u1': 'inTransit', 'u2': 'inStorage'});
    expect((await unitData('u1'))['jobId'], isNull);

    // It waits on the dashboard until someone checks it back in.
    final sub = admin.listen(unitsBackFromDeliveryProvider, (_, _) {});
    addTearDown(sub.close);
    await admin.read(allUnitsProvider.future);
    await admin.read(allJobsProvider.future);
    expect(admin.read(unitsBackFromDeliveryProvider).map((u) => u.id),
        ['u1']);

    await admin.read(jobMutationsProvider.notifier).checkBackIn(['u1']);
    expect(await unitStatuses(), {'u1': 'inStorage', 'u2': 'inStorage'});
  });

  test('a confirmed job moves to another day; a supply drop-off stays '
      'before its pickup', () async {
    await seedJob('pickup-1', {
      'type': 'pickup',
      'source': 'quote',
      'status': 'assigned',
      'driverId': 'driver-1',
      'scheduledDate': Timestamp.fromDate(DateTime(2026, 12, 10)),
      'linkedJobId': 'drop-1',
    });
    await seedJob('drop-1', {
      'type': 'supplyDrop',
      'status': 'assigned',
      'driverId': 'driver-1',
      'storageUnitIds': <String>[],
      'scheduledDate': Timestamp.fromDate(DateTime(2026, 12, 8)),
      'linkedJobId': 'pickup-1',
    });
    await seedUnits(StorageStatus.pendingPickup, jobId: 'pickup-1');
    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);
    final mutations = admin.read(jobMutationsProvider.notifier);

    // The pickup can't land on (or before) its supply drop-off.
    await expectLater(
        mutations.reschedule((await jobs.getJob('pickup-1'))!,
            DateTime(2026, 12, 8), TimeWindow.afternoon),
        throwsA(isA<AppException>().having(
            (e) => e.message, 'message', contains('supply drop-off'))));
    // Nor the drop-off on its pickup's day.
    await expectLater(
        mutations.reschedule((await jobs.getJob('drop-1'))!,
            DateTime(2026, 12, 10), TimeWindow.morning),
        throwsA(isA<AppException>()));

    await mutations.reschedule((await jobs.getJob('pickup-1'))!,
        DateTime(2026, 12, 12), TimeWindow.afternoon);
    final moved = (await jobs.getJob('pickup-1'))!;
    expect(moved.scheduledDate, DateTime(2026, 12, 12));
    expect(moved.timeWindow, TimeWindow.afternoon);
    expect(moved.status, JobStatus.assigned);
    expect(await auditActions(), contains('jobRescheduled'));
  });

  test('a failed pickup visit is rebooked: check-ins and scans start over, '
      'boxes stay with the client', () async {
    await seedJob('job-1', {
      'type': 'pickup',
      'source': 'quote',
      'status': 'inProgress',
      'driverId': 'driver-1',
      'scheduledDate': Timestamp.fromDate(DateTime(2026, 12, 3)),
      'departedAt': Timestamp.fromDate(DateTime(2026, 12, 3, 9)),
      'arrivedAt': Timestamp.fromDate(DateTime(2026, 12, 3, 10)),
      'contractSentAt': Timestamp.fromDate(DateTime(2026, 12, 3, 10, 5)),
      'scannedUnitIds': ['u1'],
    });
    await seedUnits(StorageStatus.pendingPickup, jobId: 'job-1');
    await db.collection('storageUnits').doc('u1')
        .update({'status': 'inTransit'});
    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);

    await admin.read(jobMutationsProvider.notifier).reschedule(
        (await jobs.getJob('job-1'))!, DateTime(2026, 12, 5),
        TimeWindow.morning, reason: 'Visit not completed');

    final job = (await jobs.getJob('job-1'))!;
    expect(job.status, JobStatus.assigned);
    expect(job.driverId, 'driver-1');
    expect(job.scheduledDate, DateTime(2026, 12, 5));
    expect(job.departedAt, isNull);
    expect(job.arrivedAt, isNull);
    expect(job.contractSentAt, isNull);
    expect(job.scannedUnitIds, isEmpty);
    expect(await unitStatuses(),
        {'u1': 'pendingPickup', 'u2': 'pendingPickup'});

    // A signed pickup can't be moved.
    await db.collection('jobs').doc('job-1').update({'status': 'collected'});
    await expectLater(
        jobs.reschedule((await jobs.getJob('job-1'))!,
            date: DateTime(2026, 12, 6),
            window: TimeWindow.morning,
            actorId: 'admin-1'),
        throwsA(isA<AppException>()));
  });

  test('a rebooked delivery: items back on the shelf wait for the next '
      'attempt', () async {
    await seedJob('job-1', {
      'type': 'delivery',
      'status': 'inProgress',
      'driverId': 'driver-1',
      'departedAt': Timestamp.fromDate(DateTime(2026, 12, 3, 9)),
      'scannedUnitIds': ['u1', 'u2'],
    });
    await seedUnits(StorageStatus.inTransit, jobId: 'job-1');
    for (final id in ['u1', 'u2']) {
      await db.collection('storageUnits').doc(id).update(
          {'receivedAt': Timestamp.fromDate(DateTime(2026, 9, 1))});
    }
    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);
    final mutations = admin.read(jobMutationsProvider.notifier);

    await mutations.reschedule((await jobs.getJob('job-1'))!,
        DateTime(2026, 12, 5), TimeWindow.afternoon);
    final job = (await jobs.getJob('job-1'))!;
    expect(job.status, JobStatus.assigned);
    expect(job.scannedUnitIds, isEmpty); // loaded again next time
    // Still on the truck until checked back in.
    expect(await unitStatuses(), {'u1': 'inTransit', 'u2': 'inTransit'});

    await mutations.checkBackIn(['u1', 'u2']);
    expect(await unitStatuses(),
        {'u1': 'pendingDelivery', 'u2': 'pendingDelivery'});
    expect((await unitData('u1'))['jobId'], 'job-1');
  });

  test('a driver checking in on a job ops cancelled is told so', () async {
    await seedJob('job-1', {
      'type': 'pickup',
      'status': 'inProgress',
      'driverId': 'driver-1',
    });
    final driver = containerFor('driver-1');
    final jobs = driver.read(jobRepositoryProvider);
    final stale = (await jobs.getJob('job-1'))!;
    await db.collection('jobs').doc('job-1').update({'status': 'cancelled'});

    await expectLater(
        jobs.markArrived(stale, actorId: 'driver-1'),
        throwsA(isA<AppException>().having(
            (e) => e.message, 'message', contains('cancelled'))));
    expect((await jobs.getJob('job-1'))!.arrivedAt, isNull);
  });

  test("a job the client has signed for can't be cancelled", () async {
    await seedJob('job-1', {'type': 'pickup', 'source': 'quote'});
    await seedUnits(StorageStatus.inTransit, jobId: 'job-1');
    final admin = containerFor('admin-1');
    final jobs = admin.read(jobRepositoryProvider);
    final stale = (await jobs.getJob('job-1'))!; // not started, on screen

    await db.collection('jobs').doc('job-1').update({'status': 'collected'});

    await expectLater(jobs.cancel(stale, actorId: 'admin-1'),
        throwsA(isA<AppException>()));
    expect((await jobs.getJob('job-1'))!.status, JobStatus.collected);
    expect(await unitStatuses(), {'u1': 'inTransit', 'u2': 'inTransit'});
  });
}

/// The requestDelivery callable stand-in: records what the client sent.
class _FakeBooking implements BookingRepository {
  Map<String, Object?>? requested;

  @override
  Future<String> requestDelivery({
    required List<String> unitIds,
    required DateTime date,
    required TimeWindow timeWindow,
    required Address address,
    String? notes,
  }) async {
    requested = {'unitIds': unitIds, 'address': address.line1, 'notes': notes};
    return 'delivery-1';
  }

  final cancelled = <String, String?>{};

  @override
  Future<void> cancelOrder(String jobId, {String? reason}) async =>
      cancelled[jobId] = reason;

  /// Called with what the signContract function receives.
  void Function(String jobId, Uint8List png, String? name)? onSign;

  @override
  Future<void> signContract(String jobId, Uint8List png,
          {String? name}) async =>
      onSign?.call(jobId, png, name);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
