// ignore_for_file: use_null_aware_elements
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_constants.dart';
import '../core/constants/firestore_collections.dart';
import '../core/enums/app_enums.dart';
import '../core/errors/app_exception.dart';
import '../core/models/job.dart';
import 'repository_base.dart';

/// Data access for jobs (doc 09). Status changes cascade to the job's
/// storage units and write an AuditEvent, all in one transaction.
///
/// Lifecycle (docs 20, 21):
/// - client bookings and delivery requests arrive `pendingConfirmation`
///   (written by the `bookPickup` / `requestDelivery` functions); an admin
///   [confirm]s or [decline]s them.
/// - pickup: start → arrived → [collectUnit] each (unit → inTransit) →
///   [signOff] (job → collected) → [receiveUnit] each at the facility
///   (unit → inStorage; the last one completes the job).
/// - delivery: start → [loadUnit] each at the facility (unit → inTransit)
///   → [markDeparted] → arrived → [handOverUnit] each → [signOff]
///   (job → completed, units → delivered).
/// - supply drop-off: start → arrived → [signOff] (job → completed).
abstract class JobRepository {
  Stream<List<Job>> watchAll({
    required String tenantId,
    String? clientId,
    String? driverId,
    JobStatus? status,
    JobType? type,
  });
  Stream<Job?> watchJob(String id);
  Future<Job?> getJob(String id);
  Future<String> create(Job job,
      {required String actorId, bool moveUnits = true});

  /// Accepts a client booking or delivery request, optionally rescheduling
  /// it and dispatching a driver / vehicle. A Path A pickup's linked
  /// supply drop-off is confirmed with it.
  Future<void> confirm(
    Job job, {
    required String actorId,
    DateTime? scheduledDate,
    TimeWindow? timeWindow,
    String? driverId,
    String? driverName,
    String? fleetVehicleId,
  });

  /// Turns down a client booking or request, releasing its units.
  Future<void> decline(Job job,
      {required String actorId, required String reason});
  Future<void> assignDriver(Job job, String driverId,
      {required String actorId, String? driverName, String? fleetVehicleId});
  Future<void> cancel(Job job, {required String actorId, String? reason});

  /// Moves a confirmed job to [date] / [window]. Before the driver starts
  /// it is a plain date change. Once under way — a failed visit: nobody
  /// home, no access, wrong address — it is rebooked: back to assigned (or
  /// scheduled without a driver) with its check-ins, scans and any contract
  /// signatures cleared. Nothing is collected without a signature, so a
  /// pickup's scanned items go back to awaiting pickup; a delivery's items
  /// on the truck stay out for delivery until checked back in at the
  /// facility ([checkBackIn]). A supply drop-off must stay at least a day
  /// before its pickup.
  Future<void> reschedule(Job job,
      {required DateTime date,
      required TimeWindow window,
      required String actorId,
      String? reason});

  /// An item that went out for delivery is back on the shelf: the delivery
  /// was cancelled (→ in storage) or rebooked (→ delivery booked again).
  Future<void> checkBackIn(String unitId, {required String actorId});

  Future<void> startJob(Job job, {required String actorId});
  Future<void> markDeparted(Job job, {required String actorId});
  Future<void> markArrived(Job job, {required String actorId});

  /// Pickup, at the client: unit scanned onto the truck.
  Future<void> collectUnit(Job job, String unitId,
      {required String actorId, UnitCondition? condition});

  /// Pickup, at the facility: unit scanned into storage at [bay].
  Future<void> receiveUnit(Job job, String unitId,
      {required String actorId, String? bay, UserRole role = UserRole.driver});

  /// Delivery, at the facility: unit scanned out onto the truck.
  /// A booked pickup unit that isn't there to collect: cancelled, never
  /// billed, and no longer needed for the sign-off.
  Future<void> markNotCollected(Job job, String unitId,
      {required String actorId});
  Future<void> loadUnit(Job job, String unitId, {required String actorId});

  /// Delivery, at the door: unit scanned and handed to the client.
  Future<void> handOverUnit(Job job, String unitId,
      {required String actorId});
  Future<void> setUnitCondition(String unitId, UnitCondition condition);
  /// Adds a driver's photo to the job — and, for a pickup box scanned
  /// first ([unitId]), marks that box photographed.
  Future<void> addDriverPhoto(String jobId, String photoUrl, {String? unitId});

  /// The driver sends a pickup's storage contract to the client's phone to
  /// sign there (the signContract function records their signature).
  Future<void> sendContractToClient(Job job, {required String actorId});

  /// Signed off: a pickup becomes `collected` (its units stay in transit
  /// until received); a delivery or supply drop-off is `completed`.
  ///
  /// [signatureUrl] is the client's signature taken on the driver's device.
  /// A pickup is the storage contract: it also needs every collected box
  /// photographed and the driver's countersignature ([driverSignatureUrl]);
  /// the client's signature may instead already be on the job, signed on
  /// their own phone — that one is kept, never replaced.
  Future<void> signOff(Job job, String? signatureUrl,
      {required String actorId,
      String? recipientName,
      String? driverSignatureUrl,
      String? driverSignerName});
  Future<void> addNote(String jobId, String note);
}

/// A Path A supply drop-off lands at least a calendar day before its
/// pickup, so the client has time to pack.
bool supplyDropFits({required DateTime drop, required DateTime pickup}) {
  final dropDay = DateTime(drop.year, drop.month, drop.day);
  final pickupDay = DateTime(pickup.year, pickup.month, pickup.day);
  return dropDay.isBefore(pickupDay);
}

class FirestoreJobRepository
    with FirestoreRepository
    implements JobRepository {
  FirestoreJobRepository(this.db);

  @override
  final FirebaseFirestore db;

  CollectionReference<Map<String, dynamic>> get _jobs =>
      col(Collections.jobs);

  DocumentReference<Map<String, dynamic>> _unit(String id) =>
      col(Collections.storageUnits).doc(id);

  static final _now = FieldValue.serverTimestamp;

  /// The client's name and phone, saved on a job when it is dispatched so
  /// the driver knows who to ask for and can call ahead — drivers can't
  /// read client records. Read inside [txn] when given.
  Future<Map<String, dynamic>> _clientContact(String clientId,
      [Transaction? txn]) async {
    final ref = col(Collections.clients).doc(clientId);
    final data = (txn == null ? await ref.get() : await txn.get(ref)).data();
    String? text(Object? value) =>
        value is String && value.trim().isNotEmpty ? value.trim() : null;
    return {
      'clientName': text(data?['displayName']),
      'clientPhone': text(data?['phone']),
    };
  }

  @override
  Stream<List<Job>> watchAll({
    required String tenantId,
    String? clientId,
    String? driverId,
    JobStatus? status,
    JobType? type,
  }) {
    Query<Map<String, dynamic>> query = _jobs
        .where('tenantId', isEqualTo: tenantId)
        .where('isDeleted', isEqualTo: false);
    if (clientId != null) query = query.where('clientId', isEqualTo: clientId);
    if (driverId != null) query = query.where('driverId', isEqualTo: driverId);
    if (status != null) query = query.where('status', isEqualTo: status.name);
    if (type != null) query = query.where('type', isEqualTo: type.name);

    return query.snapshots().map((snap) {
      final jobs = snap.docs.map(Job.fromFirestore).toList()
        ..sort((a, b) => (b.scheduledDate ?? DateTime(0))
            .compareTo(a.scheduledDate ?? DateTime(0)));
      return jobs;
    });
  }

  @override
  Stream<Job?> watchJob(String id) => _jobs
      .doc(id)
      .snapshots()
      .map((doc) => doc.exists ? Job.fromFirestore(doc) : null);

  @override
  Future<Job?> getJob(String id) => guardRepo(() async {
        final doc = await _jobs.doc(id).get();
        return doc.exists ? Job.fromFirestore(doc) : null;
      });

  @override
  Future<String> create(Job job,
          {required String actorId, bool moveUnits = true}) =>
      guardRepo(() async {
        final doc = _jobs.doc();
        final data = job.toJson()
          ..remove('id')
          ..['createdAt'] = _now()
          ..['updatedAt'] = _now();
        if (job.driverId != null) data.addAll(await _clientContact(job.clientId));

        final batch = db.batch();
        batch.set(doc, data);

        if (moveUnits && job.type != JobType.supplyDrop) {
          final unitStatus = job.type == JobType.pickup
              ? StorageStatus.pendingPickup
              : StorageStatus.pendingDelivery;
          for (final unitId in job.storageUnitIds) {
            batch.update(_unit(unitId), {
              'status': unitStatus.name,
              'jobId': doc.id,
              'updatedAt': _now(),
            });
          }
        }
        batch.set(
          auditDoc(),
          auditEventData(
            tenantId: job.tenantId,
            actorId: actorId,
            action: AuditAction.jobCreated,
            entityType: 'job',
            entityId: doc.id,
            metadata: {'type': job.type.name, 'units': job.storageUnitIds.length},
          ),
        );
        await batch.commit();
        return doc.id;
      });

  // ------------------------------------------------------------ ops

  @override
  Future<void> confirm(
    Job job, {
    required String actorId,
    DateTime? scheduledDate,
    TimeWindow? timeWindow,
    String? driverId,
    String? driverName,
    String? fleetVehicleId,
  }) =>
      guardRepo(() async {
        await db.runTransaction((txn) async {
          final linked = await _linked(txn, job, _awaitingConfirmation);
          final current = await txn.get(_jobs.doc(job.id));
          if (current.data()?['status'] != JobStatus.pendingConfirmation.name) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'This booking was already confirmed or closed.');
          }
          if (scheduledDate != null) {
            _checkSupplyOrder(
                job, scheduledDate, await _linked(txn, job, _open));
          }
          final contact = driverId == null
              ? const <String, dynamic>{}
              : await _clientContact(job.clientId, txn);
          final dispatched =
              driverId != null ? JobStatus.assigned : JobStatus.scheduled;
          final fields = {
            'status': dispatched.name,
            'confirmedAt': _now(),
            'confirmedBy': actorId,
            if (driverId != null) 'driverId': driverId,
            if (driverId != null) 'driverName': driverName,
            ...contact,
            if (fleetVehicleId != null) 'fleetVehicleId': fleetVehicleId,
            'updatedAt': _now(),
          };
          txn.update(_jobs.doc(job.id), {
            ...fields,
            if (scheduledDate != null)
              'scheduledDate': Timestamp.fromDate(scheduledDate),
            if (timeWindow != null) 'timeWindow': timeWindow.name,
          });
          if (linked != null) txn.update(linked.reference, fields);
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              action: AuditAction.jobConfirmed,
              entityType: 'job',
              entityId: job.id,
              metadata: {
                if (driverId != null) 'driverId': driverId,
                if (linked != null) 'linkedJobId': linked.id,
              },
            ),
          );
        });
      });

  @override
  Future<void> decline(Job job,
          {required String actorId, required String reason}) =>
      guardRepo(() async {
        await db.runTransaction((txn) async {
          final linked = await _linked(txn, job, _awaitingConfirmation);
          // Declined from its supply drop-off, a Path A pickup's units are
          // released too.
          final linkedJob = linked == null ? null : Job.fromFirestore(linked);
          final snaps = await _ownUnits(txn, job);
          final linkedSnaps =
              linkedJob == null ? null : await _ownUnits(txn, linkedJob);
          final fields = {
            'status': JobStatus.cancelled.name,
            'cancelledAt': _now(),
            'cancelReason': reason,
            'updatedAt': _now(),
          };
          txn.update(_jobs.doc(job.id), fields);
          if (linked != null) txn.update(linked.reference, fields);
          _releaseUnits(txn, job, snaps);
          if (linkedJob != null) _releaseUnits(txn, linkedJob, linkedSnaps!);
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              action: AuditAction.jobDeclined,
              entityType: 'job',
              entityId: job.id,
              metadata: {
                'reason': reason,
                if (linked != null) 'linkedJobId': linked.id,
              },
            ),
          );
        });
      });

  /// Dispatches [job] to [driverId]. Also claims its units, which a job
  /// created without moving them has not done yet.
  @override
  Future<void> assignDriver(Job job, String driverId,
          {required String actorId,
          String? driverName,
          String? fleetVehicleId}) =>
      guardRepo(() async {
        await db.runTransaction((txn) async {
          // Re-read: the screen's copy may be stale — the client can cancel
          // (or the job finish) while the admin is choosing a driver, and
          // dispatching then would bring a dead job back to life.
          final status = await _freshStatus(txn, job);
          if (status == JobStatus.cancelled || status == JobStatus.completed) {
            throw AppException(
                code: 'failed-precondition',
                message: status == JobStatus.cancelled
                    ? 'This job was cancelled — it can no longer be '
                        'dispatched.'
                    : 'This job is already completed.');
          }
          final notStarted = status.index <= JobStatus.assigned.index;
          final contact = await _clientContact(job.clientId, txn);
          txn.update(_jobs.doc(job.id), {
            'driverId': driverId,
            'driverName': driverName,
            ...contact,
            if (fleetVehicleId != null) 'fleetVehicleId': fleetVehicleId,
            // Assigning a booking nobody confirmed yet confirms it.
            if (status == JobStatus.pendingConfirmation) ...{
              'confirmedAt': _now(),
              'confirmedBy': actorId,
            },
            // Reassigning a job already under way keeps its status.
            if (notStarted) 'status': JobStatus.assigned.name,
            'updatedAt': _now(),
          });
          if (job.type != JobType.supplyDrop && notStarted) {
            final pending = job.type == JobType.pickup
                ? StorageStatus.pendingPickup
                : StorageStatus.pendingDelivery;
            for (final unitId in job.storageUnitIds) {
              txn.update(_unit(unitId), {
                'status': pending.name,
                'jobId': job.id,
                'updatedAt': _now(),
              });
            }
          }
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              action: AuditAction.jobAssigned,
              entityType: 'job',
              entityId: job.id,
              metadata: {'driverId': driverId},
            ),
          );
        });
      });

  /// Cancels a job the client hasn't signed for yet and releases its units:
  /// a delivery's units go back to storage (the truck brings back any
  /// already loaded); a booked pickup's units are cancelled (they only
  /// existed for that booking); an ops pickup's go back to pending pickup.
  /// Units that have since moved to another job are left alone. A Path A
  /// pickup takes its supply drop-off with it, unless the driver has
  /// already set off with the supplies. Once the client has signed
  /// (collected / completed) there is nothing left to cancel.
  @override
  Future<void> cancel(Job job, {required String actorId, String? reason}) =>
      guardRepo(() async {
        await db.runTransaction((txn) async {
          // Re-read: the driver may have finished it since the screen loaded.
          final status = await _freshStatus(txn, job);
          if (status == JobStatus.cancelled) return; // already done
          if (status.index > JobStatus.inProgress.index) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'The client has already signed for this job — it '
                    "can't be cancelled.");
          }
          final drop = job.type == JobType.pickup
              ? await _linked(txn, job, _notStarted)
              : null;
          final snaps = await _ownUnits(txn, job);
          final fields = {
            'status': JobStatus.cancelled.name,
            'cancelledAt': _now(),
            if (reason != null) 'cancelReason': reason,
            'updatedAt': _now(),
          };
          txn.update(_jobs.doc(job.id), fields);
          if (drop != null) txn.update(drop.reference, fields);
          _releaseUnits(txn, job, snaps);
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              action: AuditAction.jobCancelled,
              entityType: 'job',
              entityId: job.id,
              metadata: {
                if (reason != null) 'reason': reason,
                if (drop != null) 'linkedJobId': drop.id,
              },
            ),
          );
        });
      });

  @override
  Future<void> reschedule(Job job,
          {required DateTime date,
          required TimeWindow window,
          required String actorId,
          String? reason}) =>
      guardRepo(() async {
        await db.runTransaction((txn) async {
          final snap = await txn.get(_jobs.doc(job.id));
          if (!snap.exists) {
            throw const AppException(
                code: 'not-found', message: 'That job no longer exists.');
          }
          final fresh = Job.fromFirestore(snap);
          switch (fresh.status) {
            case JobStatus.pendingConfirmation:
              throw const AppException(
                  code: 'failed-precondition',
                  message: 'Confirm this booking first — you can change its '
                      'date as you confirm it.');
            case JobStatus.collected || JobStatus.completed:
              throw const AppException(
                  code: 'failed-precondition',
                  message: 'The client has already signed for this job — '
                      "it can't be moved.");
            case JobStatus.cancelled:
              throw const AppException(
                  code: 'failed-precondition',
                  message: "This job was cancelled — it can't be moved.");
            case JobStatus.scheduled ||
                  JobStatus.assigned ||
                  JobStatus.inProgress:
              break;
          }
          _checkSupplyOrder(fresh, date, await _linked(txn, fresh, _open));
          final rebook = fresh.status == JobStatus.inProgress;
          final units = rebook && fresh.type == JobType.pickup
              ? await _ownUnits(txn, fresh)
              : const <DocumentSnapshot<Map<String, dynamic>>>[];

          final gone = FieldValue.delete();
          txn.update(_jobs.doc(job.id), {
            'scheduledDate': Timestamp.fromDate(date),
            'timeWindow': window.name,
            if (rebook) ...{
              'status': (fresh.driverId == null
                      ? JobStatus.scheduled
                      : JobStatus.assigned)
                  .name,
              // A fresh visit: check-ins, scans and the contract start over.
              'departedAt': gone,
              'arrivedAt': gone,
              'contractSentAt': gone,
              'clientSignatureUrl': gone,
              'clientConfirmMethod': gone,
              'clientSignedAt': gone,
              'clientSignedOn': gone,
              'recipientName': gone,
              'driverSignatureUrl': gone,
              'driverSignedAt': gone,
              'driverSignerName': gone,
              'scannedUnitIds': const <String>[],
              'handedOverUnitIds': const <String>[],
            },
            'updatedAt': _now(),
          });
          // Nothing leaves the client without a signature: scanned boxes
          // are still theirs, awaiting the next visit.
          for (final unit in units) {
            if (_statusOf(unit) == StorageStatus.inTransit) {
              txn.update(unit.reference, {
                'status': StorageStatus.pendingPickup.name,
                'updatedAt': _now(),
              });
            }
          }
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              action: AuditAction.jobRescheduled,
              entityType: 'job',
              entityId: job.id,
              metadata: {
                'from': fresh.scheduledDate?.toIso8601String(),
                'to': date.toIso8601String(),
                'timeWindow': window.name,
                if (rebook) 'rebooked': true,
                if (reason != null && reason.isNotEmpty) 'reason': reason,
              },
            ),
          );
        });
      });

  @override
  Future<void> checkBackIn(String unitId, {required String actorId}) =>
      guardRepo(() async {
        await db.runTransaction((txn) async {
          final unitSnap = await txn.get(_unit(unitId));
          if (_statusOf(unitSnap) != StorageStatus.inTransit) return; // done
          final jobId = unitSnap.data()?['jobId'] as String?;
          final jobData = jobId == null
              ? null
              : (await txn.get(_jobs.doc(jobId))).data();
          final type = jobData?['type'];
          final status = jobData?['status'];
          if (type == JobType.pickup.name) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'Collected items are received from their pickup '
                    'job.');
          }
          if (type == JobType.delivery.name &&
              status == JobStatus.inProgress.name) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'This item is on a delivery that is under way.');
          }
          // Rebooked: it waits on the shelf for the next attempt.
          final waiting = type == JobType.delivery.name &&
              (status == JobStatus.scheduled.name ||
                  status == JobStatus.assigned.name);
          final to =
              waiting ? StorageStatus.pendingDelivery : StorageStatus.inStorage;
          txn.update(unitSnap.reference, {
            'status': to.name,
            if (!waiting) 'jobId': null,
            'updatedAt': _now(),
          });
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: unitSnap.data()?['tenantId'] as String? ??
                  AppConstants.defaultTenantId,
              actorId: actorId,
              action: AuditAction.unitStatusChanged,
              entityType: 'storageUnit',
              entityId: unitId,
              metadata: {
                'toStatus': to.name,
                'reason': 'backFromDelivery',
                if (jobId != null) 'jobId': jobId,
              },
            ),
          );
        });
      });

  // --------------------------------------------------------- driver

  @override
  Future<void> startJob(Job job, {required String actorId}) =>
      guardRepo(() async {
        if (!job.status.isDispatchable) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'This job is not confirmed for dispatch.');
        }
        // A pickup or supply run leaves for the client straight away; a
        // delivery loads at the facility first and departs after.
        final leaving = job.type != JobType.delivery;
        await db.runTransaction((txn) async {
          // Re-read: the client can cancel right up until this moment.
          final snap = await txn.get(_jobs.doc(job.id));
          final status = JobStatus.values.asNameMap()[snap.data()?['status']];
          if (status == JobStatus.cancelled) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'This job was cancelled — check your job list.');
          }
          if (status == null || !status.isDispatchable) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'This job is not confirmed for dispatch.');
          }
          txn.update(_jobs.doc(job.id), {
            'status': JobStatus.inProgress.name,
            if (leaving) 'departedAt': _now(),
            'updatedAt': _now(),
          });
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              actorRole: UserRole.driver,
              action: AuditAction.jobStarted,
              entityType: 'job',
              entityId: job.id,
              metadata: {'jobId': job.id},
            ),
          );
        });
      });

  @override
  Future<void> markDeparted(Job job, {required String actorId}) =>
      guardRepo(() async {
        if (job.type == JobType.delivery && !job.allUnitsScanned) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'Scan every unit onto the truck before leaving.');
        }
        await _update(
            job, actorId, AuditAction.driverEnRoute, {'departedAt': _now()});
      });

  @override
  Future<void> markArrived(Job job, {required String actorId}) => guardRepo(
      () => _update(
          job, actorId, AuditAction.driverArrived, {'arrivedAt': _now()}));

  @override
  Future<void> collectUnit(Job job, String unitId,
          {required String actorId, UnitCondition? condition}) =>
      _scan(job, unitId, actorId,
          to: StorageStatus.inTransit,
          jobList: 'scannedUnitIds',
          extra: {if (condition != null) 'condition': condition.name});

  @override
  Future<void> receiveUnit(Job job, String unitId,
          {required String actorId,
          String? bay,
          UserRole role = UserRole.driver}) =>
      guardRepo(() async {
        if (job.type != JobType.pickup ||
            (job.status != JobStatus.collected &&
                job.status != JobStatus.completed)) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'Units are received once the client has signed.');
        }
        await db.runTransaction((txn) async {
          final jobSnap = await txn.get(_jobs.doc(job.id));
          final unitSnap = await txn.get(_unit(unitId));
          _checkOnJob(job, unitId);
          final status = _statusOf(unitSnap);
          if (status == StorageStatus.inStorage) return; // already in
          _checkTransition(status, StorageStatus.inStorage);

          final received = {
            ...List<String>.from(jobSnap.data()?['receivedUnitIds'] ?? []),
            unitId,
          };
          // Complete once everything that was collected is in — units
          // marked not collected at the door never arrive.
          final collected =
              List<String>.from(jobSnap.data()?['scannedUnitIds'] ?? []);
          final done = collected.isNotEmpty && received.containsAll(collected);
          txn.update(unitSnap.reference, {
            'status': StorageStatus.inStorage.name,
            if (bay != null && bay.trim().isNotEmpty)
              'warehouseLocationId': bay.trim(),
            'receivedAt': _now(),
            'jobId': null,
            'updatedAt': _now(),
          });
          txn.update(_jobs.doc(job.id), {
            'receivedUnitIds': FieldValue.arrayUnion([unitId]),
            if (done) 'status': JobStatus.completed.name,
            if (done) 'completedAt': _now(),
            'updatedAt': _now(),
          });
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              actorRole: role,
              action: AuditAction.unitReceived,
              entityType: 'storageUnit',
              entityId: unitId,
              metadata: {'jobId': job.id, if (bay != null) 'bay': bay},
            ),
          );
        });
      });

  @override
  Future<void> markNotCollected(Job job, String unitId,
          {required String actorId}) =>
      guardRepo(() async {
        _checkOnJob(job, unitId);
        await db.runTransaction((txn) async {
          final jobSnap = await txn.get(_jobs.doc(job.id));
          final unitSnap = await txn.get(_unit(unitId));
          final fresh = jobSnap.data() ?? const {};
          if (fresh['type'] != JobType.pickup.name ||
              fresh['status'] != JobStatus.inProgress.name) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'Items are marked not collected at the pickup, '
                    'before the client signs.');
          }
          if (List<String>.from(fresh['scannedUnitIds'] ?? [])
              .contains(unitId)) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'That item is already scanned onto the truck.');
          }
          if (_statusOf(unitSnap) == StorageStatus.pendingPickup &&
              unitSnap.data()?['jobId'] == job.id) {
            txn.update(unitSnap.reference, {
              'status': StorageStatus.cancelled.name,
              'jobId': null,
              'updatedAt': _now(),
            });
          }
          txn.update(_jobs.doc(job.id), {
            'notCollectedUnitIds': FieldValue.arrayUnion([unitId]),
            'updatedAt': _now(),
          });
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              actorRole: UserRole.driver,
              action: AuditAction.unitStatusChanged,
              entityType: 'storageUnit',
              entityId: unitId,
              metadata: {
                'jobId': job.id,
                'toStatus': StorageStatus.cancelled.name,
                'reason': 'notCollected',
              },
            ),
          );
        });
      });

  @override
  Future<void> loadUnit(Job job, String unitId, {required String actorId}) =>
      _scan(job, unitId, actorId,
          to: StorageStatus.inTransit,
          jobList: 'scannedUnitIds');

  @override
  Future<void> handOverUnit(Job job, String unitId,
          {required String actorId}) =>
      guardRepo(() async {
        if (job.arrivedAt == null) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'Check in as arrived before handing over.');
        }
        _checkOnJob(job, unitId);
        await _update(job, actorId, AuditAction.qrScanned, {
          'handedOverUnitIds': FieldValue.arrayUnion([unitId]),
        }, entityType: 'storageUnit', entityId: unitId);
      });

  @override
  Future<void> setUnitCondition(String unitId, UnitCondition condition) =>
      guardRepo(() => _unit(unitId).update({
            'condition': condition.name,
            'updatedAt': _now(),
          }));

  @override
  Future<void> addDriverPhoto(String jobId, String photoUrl,
          {String? unitId}) =>
      guardRepo(() => _jobs.doc(jobId).update({
            'photoIds': FieldValue.arrayUnion([photoUrl]),
            if (unitId != null && unitId.isNotEmpty)
              'photographedUnitIds': FieldValue.arrayUnion([unitId]),
            'updatedAt': _now(),
          }));

  @override
  Future<void> sendContractToClient(Job job, {required String actorId}) =>
      guardRepo(() async {
        if (job.type != JobType.pickup ||
            job.status != JobStatus.inProgress ||
            job.arrivedAt == null ||
            !job.allUnitsScanned ||
            !job.allCollectedPhotographed) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'The contract is signed at the door, once every '
                  'box is scanned and photographed.');
        }
        await _update(job, actorId, AuditAction.contractSent,
            {'contractSentAt': _now()});
      });

  @override
  Future<void> signOff(Job job, String? signatureUrl,
          {required String actorId,
          String? recipientName,
          String? driverSignatureUrl,
          String? driverSignerName}) =>
      guardRepo(() async {
        final pickup = job.type == JobType.pickup;
        final ready = switch (job.type) {
          JobType.pickup => job.allUnitsScanned,
          JobType.delivery => job.allUnitsHandedOver,
          JobType.supplyDrop => true,
        };
        if (job.status != JobStatus.inProgress || !ready) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'Scan every unit before the client signs.');
        }
        if (pickup && !job.allCollectedPhotographed) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'Photograph every box before the client signs — '
                  'scan each one marked "Needs photo".');
        }
        if (pickup && (driverSignatureUrl == null || driverSignatureUrl.isEmpty)) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'Countersign the contract for StrongBox.');
        }
        await db.runTransaction((txn) async {
          // Re-read: ops may have cancelled it while the client was signing,
          // or the client may have signed on their own phone meanwhile.
          final snap = await txn.get(_jobs.doc(job.id));
          if (!snap.exists) {
            throw const AppException(
                code: 'not-found', message: 'That job no longer exists.');
          }
          final fresh = Job.fromFirestore(snap);
          if (fresh.status != JobStatus.inProgress) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'This job is no longer in progress — check your '
                    'job list.');
          }
          // The list may have changed at the door since this screen loaded.
          if (pickup &&
              (!fresh.allUnitsScanned || !fresh.allCollectedPhotographed)) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'The item list changed — scan and photograph every '
                    'box, then sign again.');
          }
          final onTheirPhone = pickup && fresh.clientSignedOnTheirPhone;
          if (!onTheirPhone && (signatureUrl == null || signatureUrl.isEmpty)) {
            throw const AppException(
                code: 'failed-precondition',
                message: 'The client needs to sign first.');
          }
          txn.update(_jobs.doc(job.id), {
            'status':
                (pickup ? JobStatus.collected : JobStatus.completed).name,
            if (!onTheirPhone) ...{
              'clientSignatureUrl': signatureUrl,
              'clientConfirmMethod': 'signature',
              'clientSignedAt': _now(),
              'clientSignedOn': SignedOn.driverPhone.name,
              if (recipientName != null && recipientName.trim().isNotEmpty)
                'recipientName': recipientName.trim(),
            },
            if (pickup) ...{
              'driverSignatureUrl': driverSignatureUrl,
              'driverSignedAt': _now(),
              if (driverSignerName != null && driverSignerName.trim().isNotEmpty)
                'driverSignerName': driverSignerName.trim(),
            },
            if (pickup) 'collectedAt': _now() else 'completedAt': _now(),
            'updatedAt': _now(),
          });
          if (job.type == JobType.delivery) {
            for (final unitId in job.storageUnitIds) {
              txn.update(_unit(unitId), {
                'status': StorageStatus.delivered.name,
                'jobId': null,
                'updatedAt': _now(),
              });
            }
          }
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              actorRole: UserRole.driver,
              action: pickup ? AuditAction.jobCollected : AuditAction.clientSignOff,
              entityType: 'job',
              entityId: job.id,
              metadata: {
                if (pickup) 'signedOn':
                    (onTheirPhone ? SignedOn.clientPhone : SignedOn.driverPhone)
                        .name,
              },
            ),
          );
        });
      });

  @override
  Future<void> addNote(String jobId, String note) =>
      guardRepo(() => _jobs.doc(jobId).update({
            'driverNotes': note,
            'updatedAt': _now(),
          }));

  // --------------------------------------------------------- helpers

  /// One update to a job under way (check-ins, handovers, sending the
  /// contract) plus its audit event. Re-reads the job first: ops may have
  /// cancelled or rebooked it since the driver's screen loaded, and the
  /// driver should hear that — not a permission error from the rules.
  Future<void> _update(
    Job job,
    String actorId,
    AuditAction action,
    Map<String, dynamic> fields, {
    String entityType = 'job',
    String? entityId,
  }) async {
    await db.runTransaction((txn) async {
      final status = await _freshStatus(txn, job);
      if (status != JobStatus.inProgress) {
        throw AppException(
            code: 'failed-precondition',
            message: status == JobStatus.cancelled
                ? 'This job was cancelled — check your job list.'
                : 'This job is no longer in progress — check your job '
                    'list.');
      }
      txn
        ..update(_jobs.doc(job.id), {...fields, 'updatedAt': _now()})
        ..set(
          auditDoc(),
          auditEventData(
            tenantId: job.tenantId,
            actorId: actorId,
            actorRole: UserRole.driver,
            action: action,
            entityType: entityType,
            entityId: entityId ?? job.id,
            metadata: {'jobId': job.id},
          ),
        );
    });
  }

  /// A scan that moves a unit to [to] (a permitted transition, or already
  /// there) and records it on the job.
  Future<void> _scan(
    Job job,
    String unitId,
    String actorId, {
    required StorageStatus to,
    required String jobList,
    Map<String, dynamic> extra = const {},
  }) =>
      guardRepo(() async {
        if (job.status != JobStatus.inProgress) {
          throw const AppException(
              code: 'failed-precondition',
              message: 'Start the job before scanning.');
        }
        _checkOnJob(job, unitId);
        await db.runTransaction((txn) async {
          final unitSnap = await txn.get(_unit(unitId));
          final status = _statusOf(unitSnap);
          if (status != to) {
            _checkTransition(status, to);
            txn.update(unitSnap.reference, {
              'status': to.name,
              ...extra,
              'updatedAt': _now(),
            });
          }
          txn.update(_jobs.doc(job.id), {
            jobList: FieldValue.arrayUnion([unitId]),
            'updatedAt': _now(),
          });
          txn.set(
            auditDoc(),
            auditEventData(
              tenantId: job.tenantId,
              actorId: actorId,
              actorRole: UserRole.driver,
              action: AuditAction.qrScanned,
              entityType: 'storageUnit',
              entityId: unitId,
              metadata: {'jobId': job.id, 'toStatus': to.name},
            ),
          );
        });
      });

  /// The job's status as stored now (inside [txn]), not as the screen
  /// last saw it.
  Future<JobStatus> _freshStatus(Transaction txn, Job job) async {
    final snap = await txn.get(_jobs.doc(job.id));
    final status = JobStatus.values.asNameMap()[snap.data()?['status']];
    if (!snap.exists || status == null) {
      throw const AppException(
          code: 'not-found', message: 'That job no longer exists.');
    }
    return status;
  }

  void _checkOnJob(Job job, String unitId) {
    if (!job.storageUnitIds.contains(unitId)) {
      throw const AppException(
          code: 'failed-precondition',
          message: "That unit isn't on this job's manifest.");
    }
  }

  StorageStatus _statusOf(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!snap.exists) {
      throw const AppException(
          code: 'not-found', message: 'That unit no longer exists.');
    }
    return StorageStatus.values.asNameMap()[snap.data()?['status']] ??
        StorageStatus.pendingPickup;
  }

  void _checkTransition(StorageStatus from, StorageStatus to) {
    if (!from.canTransitionTo(to)) {
      throw AppException(
          code: 'failed-precondition',
          message: "A unit that's ${from.label.toLowerCase()} can't move to "
              '${to.label.toLowerCase()}.');
    }
  }

  static final _awaitingConfirmation = {JobStatus.pendingConfirmation.name};
  static final _open = {
    JobStatus.pendingConfirmation.name,
    JobStatus.scheduled.name,
    JobStatus.assigned.name,
    JobStatus.inProgress.name,
  };

  /// Throws when moving [job] to [date] would put a Path A supply drop-off
  /// on or after its pickup ([linked] is the other half, while open).
  void _checkSupplyOrder(Job job, DateTime date,
      DocumentSnapshot<Map<String, dynamic>>? linked) {
    if (linked == null) return;
    final other = Job.fromFirestore(linked).scheduledDate;
    if (other == null) return;
    final (drop, pickup) =
        job.type == JobType.supplyDrop ? (date, other) : (other, date);
    if (!supplyDropFits(drop: drop, pickup: pickup)) {
      throw AppException(
          code: 'failed-precondition',
          message: job.type == JobType.supplyDrop
              ? 'The supply drop-off must be at least a day before its '
                  'pickup — move the pickup first.'
              : 'The pickup must be at least a day after its supply '
                  'drop-off — move the drop-off first.');
    }
  }
  static final _notStarted = {
    JobStatus.pendingConfirmation.name,
    JobStatus.scheduled.name,
    JobStatus.assigned.name,
  };

  /// The other half of a Path A pickup ↔ supply drop-off pair, while its
  /// status is one of [statuses].
  Future<DocumentSnapshot<Map<String, dynamic>>?> _linked(
      Transaction txn, Job job, Set<String> statuses) async {
    final id = job.linkedJobId;
    if (id == null || id.isEmpty) return null;
    final snap = await txn.get(_jobs.doc(id));
    final open = snap.exists && statuses.contains(snap.data()?['status']);
    return open ? snap : null;
  }

  /// The job's unit docs that still belong to it (all reads, before any
  /// transaction write).
  Future<List<DocumentSnapshot<Map<String, dynamic>>>> _ownUnits(
      Transaction txn, Job job) async {
    final snaps = [
      for (final id in job.storageUnitIds) await txn.get(_unit(id)),
    ];
    return snaps
        .where((s) => s.exists && s.data()?['jobId'] == job.id)
        .toList();
  }

  void _releaseUnits(Transaction txn, Job job,
      List<DocumentSnapshot<Map<String, dynamic>>> snaps) {
    for (final snap in snaps) {
      final status = snap.data()?['status'];
      // Under way when cancelled: units already scanned onto the truck
      // (inTransit) are released too, so none is left stranded and billed.
      final waiting = job.type == JobType.delivery
          ? StorageStatus.pendingDelivery.name
          : StorageStatus.pendingPickup.name;
      final held = status == waiting || status == StorageStatus.inTransit.name;
      // A delivery's items already on the truck are physically still on
      // it: they stay out for delivery until someone checks them back in
      // at the facility (checkBackIn) — never "in storage" unseen.
      final onTruck = job.type == JobType.delivery &&
          status == StorageStatus.inTransit.name;
      txn.update(snap.reference, {
        if (job.type == JobType.delivery && held && !onTruck)
          'status': StorageStatus.inStorage.name,
        if (job.type == JobType.pickup && held)
          'status': (job.source == 'quote'
                  ? StorageStatus.cancelled
                  : StorageStatus.pendingPickup)
              .name,
        'jobId': null,
        'updatedAt': _now(),
      });
    }
  }
}
