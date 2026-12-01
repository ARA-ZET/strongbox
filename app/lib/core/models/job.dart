import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/app_enums.dart';
import '../utils/timestamp_converter.dart';
import 'value_objects.dart';

part 'job.freezed.dart';
part 'job.g.dart';

/// A scheduled pickup or delivery task (doc 03).
@freezed
class Job with _$Job {
  const Job._();

  const factory Job({
    required String id,
    required String tenantId,
    @Default(JobType.pickup) JobType type,
    required String clientId,
    String? driverId,

    /// The driver's name, saved at dispatch so the client can see who is
    /// coming (clients can't read staff profiles).
    String? driverName,

    /// The client's name and phone, saved when ops dispatches the job so the
    /// driver knows who to ask for and can call ahead (drivers can't read
    /// client records). Null on jobs dispatched before it existed.
    String? clientName,
    String? clientPhone,
    @Default(JobStatus.scheduled) JobStatus status,
    @NullableTimestampConverter() DateTime? scheduledDate,
    @Default(TimeWindow.morning) TimeWindow timeWindow,
    @Default(Address()) Address address,
    @Default([]) List<String> storageUnitIds,
    @Default([]) List<String> scannedUnitIds,

    /// Pickup units the driver found weren't there to collect (the client
    /// packed fewer than they booked). They are cancelled, never billed,
    /// and no longer hold up the sign-off.
    @Default([]) List<String> notCollectedUnitIds,
    @Default([]) List<String> itemIds,
    String? notes,
    String? driverNotes,
    @Default([]) List<String> photoIds,

    /// Pickup units the driver photographed on this job — each scanned
    /// first, so the photo is filed against the right box. Every collected
    /// unit needs one before the client signs.
    @Default([]) List<String> photographedUnitIds,

    /// The client's signature: on a pickup, their acceptance of the storage
    /// contract (signed on the driver's phone, or on their own —
    /// [clientSignedOn]).
    String? clientSignatureUrl,
    String? clientConfirmMethod,

    /// When the client signed, and on whose phone.
    @NullableTimestampConverter() DateTime? clientSignedAt,
    SignedOn? clientSignedOn,

    /// The driver sent the contract to the client's phone to sign there
    /// (the client is notified; the order page asks them to sign).
    @NullableTimestampConverter() DateTime? contractSentAt,

    /// The driver's countersignature for StrongBox on a pickup contract.
    String? driverSignatureUrl,
    @NullableTimestampConverter() DateTime? driverSignedAt,
    String? driverSignerName,

    /// The signed contract PDF in Storage — written by the
    /// onJobUpdated Cloud Function once the pickup is signed for.
    String? contractPath,
    /// Pickup fee (once-off, by vehicle) quoted when booked.
    double? estimatedFee,

    /// Price-list vehicle chosen when a client booked from a quote.
    String? pickupVehicleId,

    /// `quote` when a client booked it from the app, `request` for a
    /// client delivery request; null for ops-created.
    String? source,

    /// Fleet vehicle (vehicles/{id}) dispatched for the job.
    String? fleetVehicleId,

    /// Packing-helper hours booked for pickup day (0 = none).
    @Default(0) int helperHours,

    /// Gate codes, parking, stairs — shown to the driver.
    String? accessNotes,

    /// Packing supplies: what a supply drop-off delivers, or what the
    /// driver brings on a same-day pickup.
    @Default([]) List<SupplyLine> supplies,

    /// Empty boxes per size a supply drop-off delivers (price-list box id
    /// → count). Free — the boxes are charged monthly once stored.
    @Default({}) Map<String, int> emptyBoxes,

    /// Pickup booked with supplies delivered first (journey Path A).
    @Default(false) bool suppliesFirst,

    /// The pickup ↔ supply drop-off pair of a Path A booking.
    String? linkedJobId,

    /// Once-off charges for the job (vehicle + supplies + helper), billed
    /// on the client's next monthly invoice.
    @Default(0) int onceOffZar,

    /// [onceOffZar] line by line — each transport trip at the per-trip
    /// price, each supply, the helper — as the invoice shows it. Empty on
    /// jobs booked before it existed; see [itemisedCharges].
    @Default([]) List<ChargeLine> onceOffLines,

    /// Invoice id that billed [onceOffZar] — on a pickup, the invoice its
    /// sign-off raised (see `invoiceForOrder`).
    String? invoicedIn,
    @NullableTimestampConverter() DateTime? confirmedAt,
    String? confirmedBy,

    /// Driver checked in "on my way" / "arrived".
    @NullableTimestampConverter() DateTime? departedAt,
    @NullableTimestampConverter() DateTime? arrivedAt,

    /// Pickup signed for at the client's door.
    @NullableTimestampConverter() DateTime? collectedAt,

    /// Units scanned in at the facility (pickup) or handed over at the
    /// door (delivery).
    @Default([]) List<String> receivedUnitIds,
    @Default([]) List<String> handedOverUnitIds,

    /// Who signed for the job.
    String? recipientName,
    @Default(false) bool isRushJob,
    @NullableTimestampConverter() DateTime? completedAt,
    @NullableTimestampConverter() DateTime? cancelledAt,
    String? cancelReason,

    /// `client` when the client cancelled it themselves (the cancelOrder
    /// function); null when ops cancelled or declined it.
    String? cancelledBy,
    @Default(false) bool isDeleted,
    @NullableTimestampConverter() DateTime? createdAt,
    @NullableTimestampConverter() DateTime? updatedAt,
  }) = _Job;

  factory Job.fromJson(Map<String, dynamic> json) => _$JobFromJson(json);

  factory Job.fromFirestore(DocumentSnapshot doc) =>
      Job.fromJson({...doc.data()! as Map<String, dynamic>, 'id': doc.id});

  /// The units this job actually moves: its manifest less anything marked
  /// not collected.
  List<String> get expectedUnitIds => notCollectedUnitIds.isEmpty
      ? storageUnitIds
      : [
          for (final id in storageUnitIds)
            if (!notCollectedUnitIds.contains(id)) id,
        ];

  bool get allUnitsScanned =>
      expectedUnitIds.isNotEmpty &&
      scannedUnitIds.toSet().containsAll(expectedUnitIds);

  /// Collected units still without a photo, in manifest order.
  List<String> get unphotographedUnitIds => [
        for (final id in storageUnitIds)
          if (scannedUnitIds.contains(id) &&
              !photographedUnitIds.contains(id))
            id,
      ];

  /// Every unit collected so far has its photo.
  bool get allCollectedPhotographed => unphotographedUnitIds.isEmpty;

  /// A pickup at the door whose contract was sent to the client's phone and
  /// isn't signed yet.
  bool get contractAwaitingClient =>
      type == JobType.pickup &&
      status == JobStatus.inProgress &&
      contractSentAt != null &&
      clientSignedAt == null;

  /// The client has signed the contract on their own phone.
  bool get clientSignedOnTheirPhone =>
      clientSignedAt != null && clientSignedOn == SignedOn.clientPhone;

  bool get allUnitsReceived =>
      expectedUnitIds.isNotEmpty &&
      receivedUnitIds.toSet().containsAll(expectedUnitIds);

  bool get allUnitsHandedOver =>
      storageUnitIds.isNotEmpty &&
      handedOverUnitIds.toSet().containsAll(storageUnitIds);

  /// Empty boxes plus supply units a supply drop-off carries.
  int get supplyItemCount =>
      supplies.fold(0, (total, s) => total + s.qty) +
      emptyBoxes.values.fold(0, (total, n) => total + n);

  /// [onceOffLines] when they add up to [onceOffZar] (what the invoice
  /// lists), else empty — the same check billing makes
  /// (`itemisedLines` in functions/src/billing.js).
  List<ChargeLine> get itemisedCharges {
    if (onceOffLines.isEmpty ||
        onceOffLines.any((l) => l.label.trim().isEmpty || l.amountZar < 0)) {
      return const [];
    }
    final sum = onceOffLines.fold(0, (total, l) => total + l.amountZar);
    return sum == onceOffZar ? onceOffLines : const [];
  }
}

/// A timeline event on a job (jobs/{id}/events subcollection, doc 05).
@freezed
class JobEvent with _$JobEvent {
  const factory JobEvent({
    required String id,
    @Default('') String type,
    @Default('') String description,
    @Default('') String actorId,
    @Default('') String actorName,
    @Default({}) Map<String, dynamic> metadata,
    @NullableTimestampConverter() DateTime? timestamp,
  }) = _JobEvent;

  factory JobEvent.fromJson(Map<String, dynamic> json) =>
      _$JobEventFromJson(json);
}
