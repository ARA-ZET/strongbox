// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'job.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

Job _$JobFromJson(Map<String, dynamic> json) {
  return _Job.fromJson(json);
}

/// @nodoc
mixin _$Job {
  String get id => throw _privateConstructorUsedError;
  String get tenantId => throw _privateConstructorUsedError;
  JobType get type => throw _privateConstructorUsedError;
  String get clientId => throw _privateConstructorUsedError;
  String? get driverId => throw _privateConstructorUsedError;

  /// The driver's name, saved at dispatch so the client can see who is
  /// coming (clients can't read staff profiles).
  String? get driverName => throw _privateConstructorUsedError;

  /// The client's name and phone, saved when ops dispatches the job so the
  /// driver knows who to ask for and can call ahead (drivers can't read
  /// client records). Null on jobs dispatched before it existed.
  String? get clientName => throw _privateConstructorUsedError;
  String? get clientPhone => throw _privateConstructorUsedError;
  JobStatus get status => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get scheduledDate => throw _privateConstructorUsedError;
  TimeWindow get timeWindow => throw _privateConstructorUsedError;
  Address get address => throw _privateConstructorUsedError;
  List<String> get storageUnitIds => throw _privateConstructorUsedError;
  List<String> get scannedUnitIds => throw _privateConstructorUsedError;

  /// Pickup units the driver found weren't there to collect (the client
  /// packed fewer than they booked). They are cancelled, never billed,
  /// and no longer hold up the sign-off.
  List<String> get notCollectedUnitIds => throw _privateConstructorUsedError;
  List<String> get itemIds => throw _privateConstructorUsedError;
  String? get notes => throw _privateConstructorUsedError;
  String? get driverNotes => throw _privateConstructorUsedError;
  List<String> get photoIds => throw _privateConstructorUsedError;

  /// Pickup units the driver photographed on this job — each scanned
  /// first, so the photo is filed against the right box. Every collected
  /// unit needs one before the client signs.
  List<String> get photographedUnitIds => throw _privateConstructorUsedError;

  /// The client's signature: on a pickup, their acceptance of the storage
  /// contract (signed on the driver's phone, or on their own —
  /// [clientSignedOn]).
  String? get clientSignatureUrl => throw _privateConstructorUsedError;
  String? get clientConfirmMethod => throw _privateConstructorUsedError;

  /// When the client signed, and on whose phone.
  @NullableTimestampConverter()
  DateTime? get clientSignedAt => throw _privateConstructorUsedError;
  SignedOn? get clientSignedOn => throw _privateConstructorUsedError;

  /// The driver sent the contract to the client's phone to sign there
  /// (the client is notified; the order page asks them to sign).
  @NullableTimestampConverter()
  DateTime? get contractSentAt => throw _privateConstructorUsedError;

  /// The driver's countersignature for StrongBox on a pickup contract.
  String? get driverSignatureUrl => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get driverSignedAt => throw _privateConstructorUsedError;
  String? get driverSignerName => throw _privateConstructorUsedError;

  /// The signed contract PDF in Storage — written by the
  /// onJobUpdated Cloud Function once the pickup is signed for.
  String? get contractPath => throw _privateConstructorUsedError;

  /// Pickup fee (once-off, by vehicle) quoted when booked.
  double? get estimatedFee => throw _privateConstructorUsedError;

  /// Price-list vehicle chosen when a client booked from a quote.
  String? get pickupVehicleId => throw _privateConstructorUsedError;

  /// `quote` when a client booked it from the app, `request` for a
  /// client delivery request; null for ops-created.
  String? get source => throw _privateConstructorUsedError;

  /// Fleet vehicle (vehicles/{id}) dispatched for the job.
  String? get fleetVehicleId => throw _privateConstructorUsedError;

  /// Packing-helper hours booked for pickup day (0 = none).
  int get helperHours => throw _privateConstructorUsedError;

  /// Gate codes, parking, stairs — shown to the driver.
  String? get accessNotes => throw _privateConstructorUsedError;

  /// Packing supplies: what a supply drop-off delivers, or what the
  /// driver brings on a same-day pickup.
  List<SupplyLine> get supplies => throw _privateConstructorUsedError;

  /// Empty boxes per size a supply drop-off delivers (price-list box id
  /// → count). Free — the boxes are charged monthly once stored.
  Map<String, int> get emptyBoxes => throw _privateConstructorUsedError;

  /// Pickup booked with supplies delivered first (journey Path A).
  bool get suppliesFirst => throw _privateConstructorUsedError;

  /// The pickup ↔ supply drop-off pair of a Path A booking.
  String? get linkedJobId => throw _privateConstructorUsedError;

  /// Once-off charges for the job (vehicle + supplies + helper), billed
  /// on the client's next monthly invoice.
  int get onceOffZar => throw _privateConstructorUsedError;

  /// [onceOffZar] line by line — each transport trip at the per-trip
  /// price, each supply, the helper — as the invoice shows it. Empty on
  /// jobs booked before it existed; see [itemisedCharges].
  List<ChargeLine> get onceOffLines => throw _privateConstructorUsedError;

  /// Invoice id that billed [onceOffZar] — on a pickup, the invoice its
  /// sign-off raised (see `invoiceForOrder`).
  String? get invoicedIn => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get confirmedAt => throw _privateConstructorUsedError;
  String? get confirmedBy => throw _privateConstructorUsedError;

  /// Driver checked in "on my way" / "arrived".
  @NullableTimestampConverter()
  DateTime? get departedAt => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get arrivedAt => throw _privateConstructorUsedError;

  /// Pickup signed for at the client's door.
  @NullableTimestampConverter()
  DateTime? get collectedAt => throw _privateConstructorUsedError;

  /// Units scanned in at the facility (pickup) or handed over at the
  /// door (delivery).
  List<String> get receivedUnitIds => throw _privateConstructorUsedError;
  List<String> get handedOverUnitIds => throw _privateConstructorUsedError;

  /// Who signed for the job.
  String? get recipientName => throw _privateConstructorUsedError;
  bool get isRushJob => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get completedAt => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get cancelledAt => throw _privateConstructorUsedError;
  String? get cancelReason => throw _privateConstructorUsedError;

  /// `client` when the client cancelled it themselves (the cancelOrder
  /// function); null when ops cancelled or declined it.
  String? get cancelledBy => throw _privateConstructorUsedError;
  bool get isDeleted => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get createdAt => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get updatedAt => throw _privateConstructorUsedError;

  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;
  @JsonKey(ignore: true)
  $JobCopyWith<Job> get copyWith => throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $JobCopyWith<$Res> {
  factory $JobCopyWith(Job value, $Res Function(Job) then) =
      _$JobCopyWithImpl<$Res, Job>;
  @useResult
  $Res call(
      {String id,
      String tenantId,
      JobType type,
      String clientId,
      String? driverId,
      String? driverName,
      String? clientName,
      String? clientPhone,
      JobStatus status,
      @NullableTimestampConverter() DateTime? scheduledDate,
      TimeWindow timeWindow,
      Address address,
      List<String> storageUnitIds,
      List<String> scannedUnitIds,
      List<String> notCollectedUnitIds,
      List<String> itemIds,
      String? notes,
      String? driverNotes,
      List<String> photoIds,
      List<String> photographedUnitIds,
      String? clientSignatureUrl,
      String? clientConfirmMethod,
      @NullableTimestampConverter() DateTime? clientSignedAt,
      SignedOn? clientSignedOn,
      @NullableTimestampConverter() DateTime? contractSentAt,
      String? driverSignatureUrl,
      @NullableTimestampConverter() DateTime? driverSignedAt,
      String? driverSignerName,
      String? contractPath,
      double? estimatedFee,
      String? pickupVehicleId,
      String? source,
      String? fleetVehicleId,
      int helperHours,
      String? accessNotes,
      List<SupplyLine> supplies,
      Map<String, int> emptyBoxes,
      bool suppliesFirst,
      String? linkedJobId,
      int onceOffZar,
      List<ChargeLine> onceOffLines,
      String? invoicedIn,
      @NullableTimestampConverter() DateTime? confirmedAt,
      String? confirmedBy,
      @NullableTimestampConverter() DateTime? departedAt,
      @NullableTimestampConverter() DateTime? arrivedAt,
      @NullableTimestampConverter() DateTime? collectedAt,
      List<String> receivedUnitIds,
      List<String> handedOverUnitIds,
      String? recipientName,
      bool isRushJob,
      @NullableTimestampConverter() DateTime? completedAt,
      @NullableTimestampConverter() DateTime? cancelledAt,
      String? cancelReason,
      String? cancelledBy,
      bool isDeleted,
      @NullableTimestampConverter() DateTime? createdAt,
      @NullableTimestampConverter() DateTime? updatedAt});

  $AddressCopyWith<$Res> get address;
}

/// @nodoc
class _$JobCopyWithImpl<$Res, $Val extends Job> implements $JobCopyWith<$Res> {
  _$JobCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? tenantId = null,
    Object? type = null,
    Object? clientId = null,
    Object? driverId = freezed,
    Object? driverName = freezed,
    Object? clientName = freezed,
    Object? clientPhone = freezed,
    Object? status = null,
    Object? scheduledDate = freezed,
    Object? timeWindow = null,
    Object? address = null,
    Object? storageUnitIds = null,
    Object? scannedUnitIds = null,
    Object? notCollectedUnitIds = null,
    Object? itemIds = null,
    Object? notes = freezed,
    Object? driverNotes = freezed,
    Object? photoIds = null,
    Object? photographedUnitIds = null,
    Object? clientSignatureUrl = freezed,
    Object? clientConfirmMethod = freezed,
    Object? clientSignedAt = freezed,
    Object? clientSignedOn = freezed,
    Object? contractSentAt = freezed,
    Object? driverSignatureUrl = freezed,
    Object? driverSignedAt = freezed,
    Object? driverSignerName = freezed,
    Object? contractPath = freezed,
    Object? estimatedFee = freezed,
    Object? pickupVehicleId = freezed,
    Object? source = freezed,
    Object? fleetVehicleId = freezed,
    Object? helperHours = null,
    Object? accessNotes = freezed,
    Object? supplies = null,
    Object? emptyBoxes = null,
    Object? suppliesFirst = null,
    Object? linkedJobId = freezed,
    Object? onceOffZar = null,
    Object? onceOffLines = null,
    Object? invoicedIn = freezed,
    Object? confirmedAt = freezed,
    Object? confirmedBy = freezed,
    Object? departedAt = freezed,
    Object? arrivedAt = freezed,
    Object? collectedAt = freezed,
    Object? receivedUnitIds = null,
    Object? handedOverUnitIds = null,
    Object? recipientName = freezed,
    Object? isRushJob = null,
    Object? completedAt = freezed,
    Object? cancelledAt = freezed,
    Object? cancelReason = freezed,
    Object? cancelledBy = freezed,
    Object? isDeleted = null,
    Object? createdAt = freezed,
    Object? updatedAt = freezed,
  }) {
    return _then(_value.copyWith(
      id: null == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
      tenantId: null == tenantId
          ? _value.tenantId
          : tenantId // ignore: cast_nullable_to_non_nullable
              as String,
      type: null == type
          ? _value.type
          : type // ignore: cast_nullable_to_non_nullable
              as JobType,
      clientId: null == clientId
          ? _value.clientId
          : clientId // ignore: cast_nullable_to_non_nullable
              as String,
      driverId: freezed == driverId
          ? _value.driverId
          : driverId // ignore: cast_nullable_to_non_nullable
              as String?,
      driverName: freezed == driverName
          ? _value.driverName
          : driverName // ignore: cast_nullable_to_non_nullable
              as String?,
      clientName: freezed == clientName
          ? _value.clientName
          : clientName // ignore: cast_nullable_to_non_nullable
              as String?,
      clientPhone: freezed == clientPhone
          ? _value.clientPhone
          : clientPhone // ignore: cast_nullable_to_non_nullable
              as String?,
      status: null == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as JobStatus,
      scheduledDate: freezed == scheduledDate
          ? _value.scheduledDate
          : scheduledDate // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      timeWindow: null == timeWindow
          ? _value.timeWindow
          : timeWindow // ignore: cast_nullable_to_non_nullable
              as TimeWindow,
      address: null == address
          ? _value.address
          : address // ignore: cast_nullable_to_non_nullable
              as Address,
      storageUnitIds: null == storageUnitIds
          ? _value.storageUnitIds
          : storageUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      scannedUnitIds: null == scannedUnitIds
          ? _value.scannedUnitIds
          : scannedUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      notCollectedUnitIds: null == notCollectedUnitIds
          ? _value.notCollectedUnitIds
          : notCollectedUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      itemIds: null == itemIds
          ? _value.itemIds
          : itemIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      notes: freezed == notes
          ? _value.notes
          : notes // ignore: cast_nullable_to_non_nullable
              as String?,
      driverNotes: freezed == driverNotes
          ? _value.driverNotes
          : driverNotes // ignore: cast_nullable_to_non_nullable
              as String?,
      photoIds: null == photoIds
          ? _value.photoIds
          : photoIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      photographedUnitIds: null == photographedUnitIds
          ? _value.photographedUnitIds
          : photographedUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      clientSignatureUrl: freezed == clientSignatureUrl
          ? _value.clientSignatureUrl
          : clientSignatureUrl // ignore: cast_nullable_to_non_nullable
              as String?,
      clientConfirmMethod: freezed == clientConfirmMethod
          ? _value.clientConfirmMethod
          : clientConfirmMethod // ignore: cast_nullable_to_non_nullable
              as String?,
      clientSignedAt: freezed == clientSignedAt
          ? _value.clientSignedAt
          : clientSignedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      clientSignedOn: freezed == clientSignedOn
          ? _value.clientSignedOn
          : clientSignedOn // ignore: cast_nullable_to_non_nullable
              as SignedOn?,
      contractSentAt: freezed == contractSentAt
          ? _value.contractSentAt
          : contractSentAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      driverSignatureUrl: freezed == driverSignatureUrl
          ? _value.driverSignatureUrl
          : driverSignatureUrl // ignore: cast_nullable_to_non_nullable
              as String?,
      driverSignedAt: freezed == driverSignedAt
          ? _value.driverSignedAt
          : driverSignedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      driverSignerName: freezed == driverSignerName
          ? _value.driverSignerName
          : driverSignerName // ignore: cast_nullable_to_non_nullable
              as String?,
      contractPath: freezed == contractPath
          ? _value.contractPath
          : contractPath // ignore: cast_nullable_to_non_nullable
              as String?,
      estimatedFee: freezed == estimatedFee
          ? _value.estimatedFee
          : estimatedFee // ignore: cast_nullable_to_non_nullable
              as double?,
      pickupVehicleId: freezed == pickupVehicleId
          ? _value.pickupVehicleId
          : pickupVehicleId // ignore: cast_nullable_to_non_nullable
              as String?,
      source: freezed == source
          ? _value.source
          : source // ignore: cast_nullable_to_non_nullable
              as String?,
      fleetVehicleId: freezed == fleetVehicleId
          ? _value.fleetVehicleId
          : fleetVehicleId // ignore: cast_nullable_to_non_nullable
              as String?,
      helperHours: null == helperHours
          ? _value.helperHours
          : helperHours // ignore: cast_nullable_to_non_nullable
              as int,
      accessNotes: freezed == accessNotes
          ? _value.accessNotes
          : accessNotes // ignore: cast_nullable_to_non_nullable
              as String?,
      supplies: null == supplies
          ? _value.supplies
          : supplies // ignore: cast_nullable_to_non_nullable
              as List<SupplyLine>,
      emptyBoxes: null == emptyBoxes
          ? _value.emptyBoxes
          : emptyBoxes // ignore: cast_nullable_to_non_nullable
              as Map<String, int>,
      suppliesFirst: null == suppliesFirst
          ? _value.suppliesFirst
          : suppliesFirst // ignore: cast_nullable_to_non_nullable
              as bool,
      linkedJobId: freezed == linkedJobId
          ? _value.linkedJobId
          : linkedJobId // ignore: cast_nullable_to_non_nullable
              as String?,
      onceOffZar: null == onceOffZar
          ? _value.onceOffZar
          : onceOffZar // ignore: cast_nullable_to_non_nullable
              as int,
      onceOffLines: null == onceOffLines
          ? _value.onceOffLines
          : onceOffLines // ignore: cast_nullable_to_non_nullable
              as List<ChargeLine>,
      invoicedIn: freezed == invoicedIn
          ? _value.invoicedIn
          : invoicedIn // ignore: cast_nullable_to_non_nullable
              as String?,
      confirmedAt: freezed == confirmedAt
          ? _value.confirmedAt
          : confirmedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      confirmedBy: freezed == confirmedBy
          ? _value.confirmedBy
          : confirmedBy // ignore: cast_nullable_to_non_nullable
              as String?,
      departedAt: freezed == departedAt
          ? _value.departedAt
          : departedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      arrivedAt: freezed == arrivedAt
          ? _value.arrivedAt
          : arrivedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      collectedAt: freezed == collectedAt
          ? _value.collectedAt
          : collectedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      receivedUnitIds: null == receivedUnitIds
          ? _value.receivedUnitIds
          : receivedUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      handedOverUnitIds: null == handedOverUnitIds
          ? _value.handedOverUnitIds
          : handedOverUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      recipientName: freezed == recipientName
          ? _value.recipientName
          : recipientName // ignore: cast_nullable_to_non_nullable
              as String?,
      isRushJob: null == isRushJob
          ? _value.isRushJob
          : isRushJob // ignore: cast_nullable_to_non_nullable
              as bool,
      completedAt: freezed == completedAt
          ? _value.completedAt
          : completedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      cancelledAt: freezed == cancelledAt
          ? _value.cancelledAt
          : cancelledAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      cancelReason: freezed == cancelReason
          ? _value.cancelReason
          : cancelReason // ignore: cast_nullable_to_non_nullable
              as String?,
      cancelledBy: freezed == cancelledBy
          ? _value.cancelledBy
          : cancelledBy // ignore: cast_nullable_to_non_nullable
              as String?,
      isDeleted: null == isDeleted
          ? _value.isDeleted
          : isDeleted // ignore: cast_nullable_to_non_nullable
              as bool,
      createdAt: freezed == createdAt
          ? _value.createdAt
          : createdAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      updatedAt: freezed == updatedAt
          ? _value.updatedAt
          : updatedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
    ) as $Val);
  }

  @override
  @pragma('vm:prefer-inline')
  $AddressCopyWith<$Res> get address {
    return $AddressCopyWith<$Res>(_value.address, (value) {
      return _then(_value.copyWith(address: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$JobImplCopyWith<$Res> implements $JobCopyWith<$Res> {
  factory _$$JobImplCopyWith(_$JobImpl value, $Res Function(_$JobImpl) then) =
      __$$JobImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String id,
      String tenantId,
      JobType type,
      String clientId,
      String? driverId,
      String? driverName,
      String? clientName,
      String? clientPhone,
      JobStatus status,
      @NullableTimestampConverter() DateTime? scheduledDate,
      TimeWindow timeWindow,
      Address address,
      List<String> storageUnitIds,
      List<String> scannedUnitIds,
      List<String> notCollectedUnitIds,
      List<String> itemIds,
      String? notes,
      String? driverNotes,
      List<String> photoIds,
      List<String> photographedUnitIds,
      String? clientSignatureUrl,
      String? clientConfirmMethod,
      @NullableTimestampConverter() DateTime? clientSignedAt,
      SignedOn? clientSignedOn,
      @NullableTimestampConverter() DateTime? contractSentAt,
      String? driverSignatureUrl,
      @NullableTimestampConverter() DateTime? driverSignedAt,
      String? driverSignerName,
      String? contractPath,
      double? estimatedFee,
      String? pickupVehicleId,
      String? source,
      String? fleetVehicleId,
      int helperHours,
      String? accessNotes,
      List<SupplyLine> supplies,
      Map<String, int> emptyBoxes,
      bool suppliesFirst,
      String? linkedJobId,
      int onceOffZar,
      List<ChargeLine> onceOffLines,
      String? invoicedIn,
      @NullableTimestampConverter() DateTime? confirmedAt,
      String? confirmedBy,
      @NullableTimestampConverter() DateTime? departedAt,
      @NullableTimestampConverter() DateTime? arrivedAt,
      @NullableTimestampConverter() DateTime? collectedAt,
      List<String> receivedUnitIds,
      List<String> handedOverUnitIds,
      String? recipientName,
      bool isRushJob,
      @NullableTimestampConverter() DateTime? completedAt,
      @NullableTimestampConverter() DateTime? cancelledAt,
      String? cancelReason,
      String? cancelledBy,
      bool isDeleted,
      @NullableTimestampConverter() DateTime? createdAt,
      @NullableTimestampConverter() DateTime? updatedAt});

  @override
  $AddressCopyWith<$Res> get address;
}

/// @nodoc
class __$$JobImplCopyWithImpl<$Res> extends _$JobCopyWithImpl<$Res, _$JobImpl>
    implements _$$JobImplCopyWith<$Res> {
  __$$JobImplCopyWithImpl(_$JobImpl _value, $Res Function(_$JobImpl) _then)
      : super(_value, _then);

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? tenantId = null,
    Object? type = null,
    Object? clientId = null,
    Object? driverId = freezed,
    Object? driverName = freezed,
    Object? clientName = freezed,
    Object? clientPhone = freezed,
    Object? status = null,
    Object? scheduledDate = freezed,
    Object? timeWindow = null,
    Object? address = null,
    Object? storageUnitIds = null,
    Object? scannedUnitIds = null,
    Object? notCollectedUnitIds = null,
    Object? itemIds = null,
    Object? notes = freezed,
    Object? driverNotes = freezed,
    Object? photoIds = null,
    Object? photographedUnitIds = null,
    Object? clientSignatureUrl = freezed,
    Object? clientConfirmMethod = freezed,
    Object? clientSignedAt = freezed,
    Object? clientSignedOn = freezed,
    Object? contractSentAt = freezed,
    Object? driverSignatureUrl = freezed,
    Object? driverSignedAt = freezed,
    Object? driverSignerName = freezed,
    Object? contractPath = freezed,
    Object? estimatedFee = freezed,
    Object? pickupVehicleId = freezed,
    Object? source = freezed,
    Object? fleetVehicleId = freezed,
    Object? helperHours = null,
    Object? accessNotes = freezed,
    Object? supplies = null,
    Object? emptyBoxes = null,
    Object? suppliesFirst = null,
    Object? linkedJobId = freezed,
    Object? onceOffZar = null,
    Object? onceOffLines = null,
    Object? invoicedIn = freezed,
    Object? confirmedAt = freezed,
    Object? confirmedBy = freezed,
    Object? departedAt = freezed,
    Object? arrivedAt = freezed,
    Object? collectedAt = freezed,
    Object? receivedUnitIds = null,
    Object? handedOverUnitIds = null,
    Object? recipientName = freezed,
    Object? isRushJob = null,
    Object? completedAt = freezed,
    Object? cancelledAt = freezed,
    Object? cancelReason = freezed,
    Object? cancelledBy = freezed,
    Object? isDeleted = null,
    Object? createdAt = freezed,
    Object? updatedAt = freezed,
  }) {
    return _then(_$JobImpl(
      id: null == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
      tenantId: null == tenantId
          ? _value.tenantId
          : tenantId // ignore: cast_nullable_to_non_nullable
              as String,
      type: null == type
          ? _value.type
          : type // ignore: cast_nullable_to_non_nullable
              as JobType,
      clientId: null == clientId
          ? _value.clientId
          : clientId // ignore: cast_nullable_to_non_nullable
              as String,
      driverId: freezed == driverId
          ? _value.driverId
          : driverId // ignore: cast_nullable_to_non_nullable
              as String?,
      driverName: freezed == driverName
          ? _value.driverName
          : driverName // ignore: cast_nullable_to_non_nullable
              as String?,
      clientName: freezed == clientName
          ? _value.clientName
          : clientName // ignore: cast_nullable_to_non_nullable
              as String?,
      clientPhone: freezed == clientPhone
          ? _value.clientPhone
          : clientPhone // ignore: cast_nullable_to_non_nullable
              as String?,
      status: null == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as JobStatus,
      scheduledDate: freezed == scheduledDate
          ? _value.scheduledDate
          : scheduledDate // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      timeWindow: null == timeWindow
          ? _value.timeWindow
          : timeWindow // ignore: cast_nullable_to_non_nullable
              as TimeWindow,
      address: null == address
          ? _value.address
          : address // ignore: cast_nullable_to_non_nullable
              as Address,
      storageUnitIds: null == storageUnitIds
          ? _value._storageUnitIds
          : storageUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      scannedUnitIds: null == scannedUnitIds
          ? _value._scannedUnitIds
          : scannedUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      notCollectedUnitIds: null == notCollectedUnitIds
          ? _value._notCollectedUnitIds
          : notCollectedUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      itemIds: null == itemIds
          ? _value._itemIds
          : itemIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      notes: freezed == notes
          ? _value.notes
          : notes // ignore: cast_nullable_to_non_nullable
              as String?,
      driverNotes: freezed == driverNotes
          ? _value.driverNotes
          : driverNotes // ignore: cast_nullable_to_non_nullable
              as String?,
      photoIds: null == photoIds
          ? _value._photoIds
          : photoIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      photographedUnitIds: null == photographedUnitIds
          ? _value._photographedUnitIds
          : photographedUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      clientSignatureUrl: freezed == clientSignatureUrl
          ? _value.clientSignatureUrl
          : clientSignatureUrl // ignore: cast_nullable_to_non_nullable
              as String?,
      clientConfirmMethod: freezed == clientConfirmMethod
          ? _value.clientConfirmMethod
          : clientConfirmMethod // ignore: cast_nullable_to_non_nullable
              as String?,
      clientSignedAt: freezed == clientSignedAt
          ? _value.clientSignedAt
          : clientSignedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      clientSignedOn: freezed == clientSignedOn
          ? _value.clientSignedOn
          : clientSignedOn // ignore: cast_nullable_to_non_nullable
              as SignedOn?,
      contractSentAt: freezed == contractSentAt
          ? _value.contractSentAt
          : contractSentAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      driverSignatureUrl: freezed == driverSignatureUrl
          ? _value.driverSignatureUrl
          : driverSignatureUrl // ignore: cast_nullable_to_non_nullable
              as String?,
      driverSignedAt: freezed == driverSignedAt
          ? _value.driverSignedAt
          : driverSignedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      driverSignerName: freezed == driverSignerName
          ? _value.driverSignerName
          : driverSignerName // ignore: cast_nullable_to_non_nullable
              as String?,
      contractPath: freezed == contractPath
          ? _value.contractPath
          : contractPath // ignore: cast_nullable_to_non_nullable
              as String?,
      estimatedFee: freezed == estimatedFee
          ? _value.estimatedFee
          : estimatedFee // ignore: cast_nullable_to_non_nullable
              as double?,
      pickupVehicleId: freezed == pickupVehicleId
          ? _value.pickupVehicleId
          : pickupVehicleId // ignore: cast_nullable_to_non_nullable
              as String?,
      source: freezed == source
          ? _value.source
          : source // ignore: cast_nullable_to_non_nullable
              as String?,
      fleetVehicleId: freezed == fleetVehicleId
          ? _value.fleetVehicleId
          : fleetVehicleId // ignore: cast_nullable_to_non_nullable
              as String?,
      helperHours: null == helperHours
          ? _value.helperHours
          : helperHours // ignore: cast_nullable_to_non_nullable
              as int,
      accessNotes: freezed == accessNotes
          ? _value.accessNotes
          : accessNotes // ignore: cast_nullable_to_non_nullable
              as String?,
      supplies: null == supplies
          ? _value._supplies
          : supplies // ignore: cast_nullable_to_non_nullable
              as List<SupplyLine>,
      emptyBoxes: null == emptyBoxes
          ? _value._emptyBoxes
          : emptyBoxes // ignore: cast_nullable_to_non_nullable
              as Map<String, int>,
      suppliesFirst: null == suppliesFirst
          ? _value.suppliesFirst
          : suppliesFirst // ignore: cast_nullable_to_non_nullable
              as bool,
      linkedJobId: freezed == linkedJobId
          ? _value.linkedJobId
          : linkedJobId // ignore: cast_nullable_to_non_nullable
              as String?,
      onceOffZar: null == onceOffZar
          ? _value.onceOffZar
          : onceOffZar // ignore: cast_nullable_to_non_nullable
              as int,
      onceOffLines: null == onceOffLines
          ? _value._onceOffLines
          : onceOffLines // ignore: cast_nullable_to_non_nullable
              as List<ChargeLine>,
      invoicedIn: freezed == invoicedIn
          ? _value.invoicedIn
          : invoicedIn // ignore: cast_nullable_to_non_nullable
              as String?,
      confirmedAt: freezed == confirmedAt
          ? _value.confirmedAt
          : confirmedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      confirmedBy: freezed == confirmedBy
          ? _value.confirmedBy
          : confirmedBy // ignore: cast_nullable_to_non_nullable
              as String?,
      departedAt: freezed == departedAt
          ? _value.departedAt
          : departedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      arrivedAt: freezed == arrivedAt
          ? _value.arrivedAt
          : arrivedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      collectedAt: freezed == collectedAt
          ? _value.collectedAt
          : collectedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      receivedUnitIds: null == receivedUnitIds
          ? _value._receivedUnitIds
          : receivedUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      handedOverUnitIds: null == handedOverUnitIds
          ? _value._handedOverUnitIds
          : handedOverUnitIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      recipientName: freezed == recipientName
          ? _value.recipientName
          : recipientName // ignore: cast_nullable_to_non_nullable
              as String?,
      isRushJob: null == isRushJob
          ? _value.isRushJob
          : isRushJob // ignore: cast_nullable_to_non_nullable
              as bool,
      completedAt: freezed == completedAt
          ? _value.completedAt
          : completedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      cancelledAt: freezed == cancelledAt
          ? _value.cancelledAt
          : cancelledAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      cancelReason: freezed == cancelReason
          ? _value.cancelReason
          : cancelReason // ignore: cast_nullable_to_non_nullable
              as String?,
      cancelledBy: freezed == cancelledBy
          ? _value.cancelledBy
          : cancelledBy // ignore: cast_nullable_to_non_nullable
              as String?,
      isDeleted: null == isDeleted
          ? _value.isDeleted
          : isDeleted // ignore: cast_nullable_to_non_nullable
              as bool,
      createdAt: freezed == createdAt
          ? _value.createdAt
          : createdAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      updatedAt: freezed == updatedAt
          ? _value.updatedAt
          : updatedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$JobImpl extends _Job {
  const _$JobImpl(
      {required this.id,
      required this.tenantId,
      this.type = JobType.pickup,
      required this.clientId,
      this.driverId,
      this.driverName,
      this.clientName,
      this.clientPhone,
      this.status = JobStatus.scheduled,
      @NullableTimestampConverter() this.scheduledDate,
      this.timeWindow = TimeWindow.morning,
      this.address = const Address(),
      final List<String> storageUnitIds = const [],
      final List<String> scannedUnitIds = const [],
      final List<String> notCollectedUnitIds = const [],
      final List<String> itemIds = const [],
      this.notes,
      this.driverNotes,
      final List<String> photoIds = const [],
      final List<String> photographedUnitIds = const [],
      this.clientSignatureUrl,
      this.clientConfirmMethod,
      @NullableTimestampConverter() this.clientSignedAt,
      this.clientSignedOn,
      @NullableTimestampConverter() this.contractSentAt,
      this.driverSignatureUrl,
      @NullableTimestampConverter() this.driverSignedAt,
      this.driverSignerName,
      this.contractPath,
      this.estimatedFee,
      this.pickupVehicleId,
      this.source,
      this.fleetVehicleId,
      this.helperHours = 0,
      this.accessNotes,
      final List<SupplyLine> supplies = const [],
      final Map<String, int> emptyBoxes = const {},
      this.suppliesFirst = false,
      this.linkedJobId,
      this.onceOffZar = 0,
      final List<ChargeLine> onceOffLines = const [],
      this.invoicedIn,
      @NullableTimestampConverter() this.confirmedAt,
      this.confirmedBy,
      @NullableTimestampConverter() this.departedAt,
      @NullableTimestampConverter() this.arrivedAt,
      @NullableTimestampConverter() this.collectedAt,
      final List<String> receivedUnitIds = const [],
      final List<String> handedOverUnitIds = const [],
      this.recipientName,
      this.isRushJob = false,
      @NullableTimestampConverter() this.completedAt,
      @NullableTimestampConverter() this.cancelledAt,
      this.cancelReason,
      this.cancelledBy,
      this.isDeleted = false,
      @NullableTimestampConverter() this.createdAt,
      @NullableTimestampConverter() this.updatedAt})
      : _storageUnitIds = storageUnitIds,
        _scannedUnitIds = scannedUnitIds,
        _notCollectedUnitIds = notCollectedUnitIds,
        _itemIds = itemIds,
        _photoIds = photoIds,
        _photographedUnitIds = photographedUnitIds,
        _supplies = supplies,
        _emptyBoxes = emptyBoxes,
        _onceOffLines = onceOffLines,
        _receivedUnitIds = receivedUnitIds,
        _handedOverUnitIds = handedOverUnitIds,
        super._();

  factory _$JobImpl.fromJson(Map<String, dynamic> json) =>
      _$$JobImplFromJson(json);

  @override
  final String id;
  @override
  final String tenantId;
  @override
  @JsonKey()
  final JobType type;
  @override
  final String clientId;
  @override
  final String? driverId;

  /// The driver's name, saved at dispatch so the client can see who is
  /// coming (clients can't read staff profiles).
  @override
  final String? driverName;

  /// The client's name and phone, saved when ops dispatches the job so the
  /// driver knows who to ask for and can call ahead (drivers can't read
  /// client records). Null on jobs dispatched before it existed.
  @override
  final String? clientName;
  @override
  final String? clientPhone;
  @override
  @JsonKey()
  final JobStatus status;
  @override
  @NullableTimestampConverter()
  final DateTime? scheduledDate;
  @override
  @JsonKey()
  final TimeWindow timeWindow;
  @override
  @JsonKey()
  final Address address;
  final List<String> _storageUnitIds;
  @override
  @JsonKey()
  List<String> get storageUnitIds {
    if (_storageUnitIds is EqualUnmodifiableListView) return _storageUnitIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_storageUnitIds);
  }

  final List<String> _scannedUnitIds;
  @override
  @JsonKey()
  List<String> get scannedUnitIds {
    if (_scannedUnitIds is EqualUnmodifiableListView) return _scannedUnitIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_scannedUnitIds);
  }

  /// Pickup units the driver found weren't there to collect (the client
  /// packed fewer than they booked). They are cancelled, never billed,
  /// and no longer hold up the sign-off.
  final List<String> _notCollectedUnitIds;

  /// Pickup units the driver found weren't there to collect (the client
  /// packed fewer than they booked). They are cancelled, never billed,
  /// and no longer hold up the sign-off.
  @override
  @JsonKey()
  List<String> get notCollectedUnitIds {
    if (_notCollectedUnitIds is EqualUnmodifiableListView)
      return _notCollectedUnitIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_notCollectedUnitIds);
  }

  final List<String> _itemIds;
  @override
  @JsonKey()
  List<String> get itemIds {
    if (_itemIds is EqualUnmodifiableListView) return _itemIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_itemIds);
  }

  @override
  final String? notes;
  @override
  final String? driverNotes;
  final List<String> _photoIds;
  @override
  @JsonKey()
  List<String> get photoIds {
    if (_photoIds is EqualUnmodifiableListView) return _photoIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_photoIds);
  }

  /// Pickup units the driver photographed on this job — each scanned
  /// first, so the photo is filed against the right box. Every collected
  /// unit needs one before the client signs.
  final List<String> _photographedUnitIds;

  /// Pickup units the driver photographed on this job — each scanned
  /// first, so the photo is filed against the right box. Every collected
  /// unit needs one before the client signs.
  @override
  @JsonKey()
  List<String> get photographedUnitIds {
    if (_photographedUnitIds is EqualUnmodifiableListView)
      return _photographedUnitIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_photographedUnitIds);
  }

  /// The client's signature: on a pickup, their acceptance of the storage
  /// contract (signed on the driver's phone, or on their own —
  /// [clientSignedOn]).
  @override
  final String? clientSignatureUrl;
  @override
  final String? clientConfirmMethod;

  /// When the client signed, and on whose phone.
  @override
  @NullableTimestampConverter()
  final DateTime? clientSignedAt;
  @override
  final SignedOn? clientSignedOn;

  /// The driver sent the contract to the client's phone to sign there
  /// (the client is notified; the order page asks them to sign).
  @override
  @NullableTimestampConverter()
  final DateTime? contractSentAt;

  /// The driver's countersignature for StrongBox on a pickup contract.
  @override
  final String? driverSignatureUrl;
  @override
  @NullableTimestampConverter()
  final DateTime? driverSignedAt;
  @override
  final String? driverSignerName;

  /// The signed contract PDF in Storage — written by the
  /// onJobUpdated Cloud Function once the pickup is signed for.
  @override
  final String? contractPath;

  /// Pickup fee (once-off, by vehicle) quoted when booked.
  @override
  final double? estimatedFee;

  /// Price-list vehicle chosen when a client booked from a quote.
  @override
  final String? pickupVehicleId;

  /// `quote` when a client booked it from the app, `request` for a
  /// client delivery request; null for ops-created.
  @override
  final String? source;

  /// Fleet vehicle (vehicles/{id}) dispatched for the job.
  @override
  final String? fleetVehicleId;

  /// Packing-helper hours booked for pickup day (0 = none).
  @override
  @JsonKey()
  final int helperHours;

  /// Gate codes, parking, stairs — shown to the driver.
  @override
  final String? accessNotes;

  /// Packing supplies: what a supply drop-off delivers, or what the
  /// driver brings on a same-day pickup.
  final List<SupplyLine> _supplies;

  /// Packing supplies: what a supply drop-off delivers, or what the
  /// driver brings on a same-day pickup.
  @override
  @JsonKey()
  List<SupplyLine> get supplies {
    if (_supplies is EqualUnmodifiableListView) return _supplies;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_supplies);
  }

  /// Empty boxes per size a supply drop-off delivers (price-list box id
  /// → count). Free — the boxes are charged monthly once stored.
  final Map<String, int> _emptyBoxes;

  /// Empty boxes per size a supply drop-off delivers (price-list box id
  /// → count). Free — the boxes are charged monthly once stored.
  @override
  @JsonKey()
  Map<String, int> get emptyBoxes {
    if (_emptyBoxes is EqualUnmodifiableMapView) return _emptyBoxes;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_emptyBoxes);
  }

  /// Pickup booked with supplies delivered first (journey Path A).
  @override
  @JsonKey()
  final bool suppliesFirst;

  /// The pickup ↔ supply drop-off pair of a Path A booking.
  @override
  final String? linkedJobId;

  /// Once-off charges for the job (vehicle + supplies + helper), billed
  /// on the client's next monthly invoice.
  @override
  @JsonKey()
  final int onceOffZar;

  /// [onceOffZar] line by line — each transport trip at the per-trip
  /// price, each supply, the helper — as the invoice shows it. Empty on
  /// jobs booked before it existed; see [itemisedCharges].
  final List<ChargeLine> _onceOffLines;

  /// [onceOffZar] line by line — each transport trip at the per-trip
  /// price, each supply, the helper — as the invoice shows it. Empty on
  /// jobs booked before it existed; see [itemisedCharges].
  @override
  @JsonKey()
  List<ChargeLine> get onceOffLines {
    if (_onceOffLines is EqualUnmodifiableListView) return _onceOffLines;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_onceOffLines);
  }

  /// Invoice id that billed [onceOffZar] — on a pickup, the invoice its
  /// sign-off raised (see `invoiceForOrder`).
  @override
  final String? invoicedIn;
  @override
  @NullableTimestampConverter()
  final DateTime? confirmedAt;
  @override
  final String? confirmedBy;

  /// Driver checked in "on my way" / "arrived".
  @override
  @NullableTimestampConverter()
  final DateTime? departedAt;
  @override
  @NullableTimestampConverter()
  final DateTime? arrivedAt;

  /// Pickup signed for at the client's door.
  @override
  @NullableTimestampConverter()
  final DateTime? collectedAt;

  /// Units scanned in at the facility (pickup) or handed over at the
  /// door (delivery).
  final List<String> _receivedUnitIds;

  /// Units scanned in at the facility (pickup) or handed over at the
  /// door (delivery).
  @override
  @JsonKey()
  List<String> get receivedUnitIds {
    if (_receivedUnitIds is EqualUnmodifiableListView) return _receivedUnitIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_receivedUnitIds);
  }

  final List<String> _handedOverUnitIds;
  @override
  @JsonKey()
  List<String> get handedOverUnitIds {
    if (_handedOverUnitIds is EqualUnmodifiableListView)
      return _handedOverUnitIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_handedOverUnitIds);
  }

  /// Who signed for the job.
  @override
  final String? recipientName;
  @override
  @JsonKey()
  final bool isRushJob;
  @override
  @NullableTimestampConverter()
  final DateTime? completedAt;
  @override
  @NullableTimestampConverter()
  final DateTime? cancelledAt;
  @override
  final String? cancelReason;

  /// `client` when the client cancelled it themselves (the cancelOrder
  /// function); null when ops cancelled or declined it.
  @override
  final String? cancelledBy;
  @override
  @JsonKey()
  final bool isDeleted;
  @override
  @NullableTimestampConverter()
  final DateTime? createdAt;
  @override
  @NullableTimestampConverter()
  final DateTime? updatedAt;

  @override
  String toString() {
    return 'Job(id: $id, tenantId: $tenantId, type: $type, clientId: $clientId, driverId: $driverId, driverName: $driverName, clientName: $clientName, clientPhone: $clientPhone, status: $status, scheduledDate: $scheduledDate, timeWindow: $timeWindow, address: $address, storageUnitIds: $storageUnitIds, scannedUnitIds: $scannedUnitIds, notCollectedUnitIds: $notCollectedUnitIds, itemIds: $itemIds, notes: $notes, driverNotes: $driverNotes, photoIds: $photoIds, photographedUnitIds: $photographedUnitIds, clientSignatureUrl: $clientSignatureUrl, clientConfirmMethod: $clientConfirmMethod, clientSignedAt: $clientSignedAt, clientSignedOn: $clientSignedOn, contractSentAt: $contractSentAt, driverSignatureUrl: $driverSignatureUrl, driverSignedAt: $driverSignedAt, driverSignerName: $driverSignerName, contractPath: $contractPath, estimatedFee: $estimatedFee, pickupVehicleId: $pickupVehicleId, source: $source, fleetVehicleId: $fleetVehicleId, helperHours: $helperHours, accessNotes: $accessNotes, supplies: $supplies, emptyBoxes: $emptyBoxes, suppliesFirst: $suppliesFirst, linkedJobId: $linkedJobId, onceOffZar: $onceOffZar, onceOffLines: $onceOffLines, invoicedIn: $invoicedIn, confirmedAt: $confirmedAt, confirmedBy: $confirmedBy, departedAt: $departedAt, arrivedAt: $arrivedAt, collectedAt: $collectedAt, receivedUnitIds: $receivedUnitIds, handedOverUnitIds: $handedOverUnitIds, recipientName: $recipientName, isRushJob: $isRushJob, completedAt: $completedAt, cancelledAt: $cancelledAt, cancelReason: $cancelReason, cancelledBy: $cancelledBy, isDeleted: $isDeleted, createdAt: $createdAt, updatedAt: $updatedAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$JobImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.tenantId, tenantId) ||
                other.tenantId == tenantId) &&
            (identical(other.type, type) || other.type == type) &&
            (identical(other.clientId, clientId) ||
                other.clientId == clientId) &&
            (identical(other.driverId, driverId) ||
                other.driverId == driverId) &&
            (identical(other.driverName, driverName) ||
                other.driverName == driverName) &&
            (identical(other.clientName, clientName) ||
                other.clientName == clientName) &&
            (identical(other.clientPhone, clientPhone) ||
                other.clientPhone == clientPhone) &&
            (identical(other.status, status) || other.status == status) &&
            (identical(other.scheduledDate, scheduledDate) ||
                other.scheduledDate == scheduledDate) &&
            (identical(other.timeWindow, timeWindow) ||
                other.timeWindow == timeWindow) &&
            (identical(other.address, address) || other.address == address) &&
            const DeepCollectionEquality()
                .equals(other._storageUnitIds, _storageUnitIds) &&
            const DeepCollectionEquality()
                .equals(other._scannedUnitIds, _scannedUnitIds) &&
            const DeepCollectionEquality()
                .equals(other._notCollectedUnitIds, _notCollectedUnitIds) &&
            const DeepCollectionEquality().equals(other._itemIds, _itemIds) &&
            (identical(other.notes, notes) || other.notes == notes) &&
            (identical(other.driverNotes, driverNotes) ||
                other.driverNotes == driverNotes) &&
            const DeepCollectionEquality().equals(other._photoIds, _photoIds) &&
            const DeepCollectionEquality()
                .equals(other._photographedUnitIds, _photographedUnitIds) &&
            (identical(other.clientSignatureUrl, clientSignatureUrl) ||
                other.clientSignatureUrl == clientSignatureUrl) &&
            (identical(other.clientConfirmMethod, clientConfirmMethod) ||
                other.clientConfirmMethod == clientConfirmMethod) &&
            (identical(other.clientSignedAt, clientSignedAt) ||
                other.clientSignedAt == clientSignedAt) &&
            (identical(other.clientSignedOn, clientSignedOn) ||
                other.clientSignedOn == clientSignedOn) &&
            (identical(other.contractSentAt, contractSentAt) ||
                other.contractSentAt == contractSentAt) &&
            (identical(other.driverSignatureUrl, driverSignatureUrl) ||
                other.driverSignatureUrl == driverSignatureUrl) &&
            (identical(other.driverSignedAt, driverSignedAt) ||
                other.driverSignedAt == driverSignedAt) &&
            (identical(other.driverSignerName, driverSignerName) ||
                other.driverSignerName == driverSignerName) &&
            (identical(other.contractPath, contractPath) ||
                other.contractPath == contractPath) &&
            (identical(other.estimatedFee, estimatedFee) ||
                other.estimatedFee == estimatedFee) &&
            (identical(other.pickupVehicleId, pickupVehicleId) ||
                other.pickupVehicleId == pickupVehicleId) &&
            (identical(other.source, source) || other.source == source) &&
            (identical(other.fleetVehicleId, fleetVehicleId) ||
                other.fleetVehicleId == fleetVehicleId) &&
            (identical(other.helperHours, helperHours) ||
                other.helperHours == helperHours) &&
            (identical(other.accessNotes, accessNotes) ||
                other.accessNotes == accessNotes) &&
            const DeepCollectionEquality().equals(other._supplies, _supplies) &&
            const DeepCollectionEquality()
                .equals(other._emptyBoxes, _emptyBoxes) &&
            (identical(other.suppliesFirst, suppliesFirst) ||
                other.suppliesFirst == suppliesFirst) &&
            (identical(other.linkedJobId, linkedJobId) ||
                other.linkedJobId == linkedJobId) &&
            (identical(other.onceOffZar, onceOffZar) ||
                other.onceOffZar == onceOffZar) &&
            const DeepCollectionEquality()
                .equals(other._onceOffLines, _onceOffLines) &&
            (identical(other.invoicedIn, invoicedIn) ||
                other.invoicedIn == invoicedIn) &&
            (identical(other.confirmedAt, confirmedAt) ||
                other.confirmedAt == confirmedAt) &&
            (identical(other.confirmedBy, confirmedBy) ||
                other.confirmedBy == confirmedBy) &&
            (identical(other.departedAt, departedAt) ||
                other.departedAt == departedAt) &&
            (identical(other.arrivedAt, arrivedAt) ||
                other.arrivedAt == arrivedAt) &&
            (identical(other.collectedAt, collectedAt) ||
                other.collectedAt == collectedAt) &&
            const DeepCollectionEquality()
                .equals(other._receivedUnitIds, _receivedUnitIds) &&
            const DeepCollectionEquality()
                .equals(other._handedOverUnitIds, _handedOverUnitIds) &&
            (identical(other.recipientName, recipientName) ||
                other.recipientName == recipientName) &&
            (identical(other.isRushJob, isRushJob) ||
                other.isRushJob == isRushJob) &&
            (identical(other.completedAt, completedAt) || other.completedAt == completedAt) &&
            (identical(other.cancelledAt, cancelledAt) || other.cancelledAt == cancelledAt) &&
            (identical(other.cancelReason, cancelReason) || other.cancelReason == cancelReason) &&
            (identical(other.cancelledBy, cancelledBy) || other.cancelledBy == cancelledBy) &&
            (identical(other.isDeleted, isDeleted) || other.isDeleted == isDeleted) &&
            (identical(other.createdAt, createdAt) || other.createdAt == createdAt) &&
            (identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt));
  }

  @JsonKey(ignore: true)
  @override
  int get hashCode => Object.hashAll([
        runtimeType,
        id,
        tenantId,
        type,
        clientId,
        driverId,
        driverName,
        clientName,
        clientPhone,
        status,
        scheduledDate,
        timeWindow,
        address,
        const DeepCollectionEquality().hash(_storageUnitIds),
        const DeepCollectionEquality().hash(_scannedUnitIds),
        const DeepCollectionEquality().hash(_notCollectedUnitIds),
        const DeepCollectionEquality().hash(_itemIds),
        notes,
        driverNotes,
        const DeepCollectionEquality().hash(_photoIds),
        const DeepCollectionEquality().hash(_photographedUnitIds),
        clientSignatureUrl,
        clientConfirmMethod,
        clientSignedAt,
        clientSignedOn,
        contractSentAt,
        driverSignatureUrl,
        driverSignedAt,
        driverSignerName,
        contractPath,
        estimatedFee,
        pickupVehicleId,
        source,
        fleetVehicleId,
        helperHours,
        accessNotes,
        const DeepCollectionEquality().hash(_supplies),
        const DeepCollectionEquality().hash(_emptyBoxes),
        suppliesFirst,
        linkedJobId,
        onceOffZar,
        const DeepCollectionEquality().hash(_onceOffLines),
        invoicedIn,
        confirmedAt,
        confirmedBy,
        departedAt,
        arrivedAt,
        collectedAt,
        const DeepCollectionEquality().hash(_receivedUnitIds),
        const DeepCollectionEquality().hash(_handedOverUnitIds),
        recipientName,
        isRushJob,
        completedAt,
        cancelledAt,
        cancelReason,
        cancelledBy,
        isDeleted,
        createdAt,
        updatedAt
      ]);

  @JsonKey(ignore: true)
  @override
  @pragma('vm:prefer-inline')
  _$$JobImplCopyWith<_$JobImpl> get copyWith =>
      __$$JobImplCopyWithImpl<_$JobImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$JobImplToJson(
      this,
    );
  }
}

abstract class _Job extends Job {
  const factory _Job(
      {required final String id,
      required final String tenantId,
      final JobType type,
      required final String clientId,
      final String? driverId,
      final String? driverName,
      final String? clientName,
      final String? clientPhone,
      final JobStatus status,
      @NullableTimestampConverter() final DateTime? scheduledDate,
      final TimeWindow timeWindow,
      final Address address,
      final List<String> storageUnitIds,
      final List<String> scannedUnitIds,
      final List<String> notCollectedUnitIds,
      final List<String> itemIds,
      final String? notes,
      final String? driverNotes,
      final List<String> photoIds,
      final List<String> photographedUnitIds,
      final String? clientSignatureUrl,
      final String? clientConfirmMethod,
      @NullableTimestampConverter() final DateTime? clientSignedAt,
      final SignedOn? clientSignedOn,
      @NullableTimestampConverter() final DateTime? contractSentAt,
      final String? driverSignatureUrl,
      @NullableTimestampConverter() final DateTime? driverSignedAt,
      final String? driverSignerName,
      final String? contractPath,
      final double? estimatedFee,
      final String? pickupVehicleId,
      final String? source,
      final String? fleetVehicleId,
      final int helperHours,
      final String? accessNotes,
      final List<SupplyLine> supplies,
      final Map<String, int> emptyBoxes,
      final bool suppliesFirst,
      final String? linkedJobId,
      final int onceOffZar,
      final List<ChargeLine> onceOffLines,
      final String? invoicedIn,
      @NullableTimestampConverter() final DateTime? confirmedAt,
      final String? confirmedBy,
      @NullableTimestampConverter() final DateTime? departedAt,
      @NullableTimestampConverter() final DateTime? arrivedAt,
      @NullableTimestampConverter() final DateTime? collectedAt,
      final List<String> receivedUnitIds,
      final List<String> handedOverUnitIds,
      final String? recipientName,
      final bool isRushJob,
      @NullableTimestampConverter() final DateTime? completedAt,
      @NullableTimestampConverter() final DateTime? cancelledAt,
      final String? cancelReason,
      final String? cancelledBy,
      final bool isDeleted,
      @NullableTimestampConverter() final DateTime? createdAt,
      @NullableTimestampConverter() final DateTime? updatedAt}) = _$JobImpl;
  const _Job._() : super._();

  factory _Job.fromJson(Map<String, dynamic> json) = _$JobImpl.fromJson;

  @override
  String get id;
  @override
  String get tenantId;
  @override
  JobType get type;
  @override
  String get clientId;
  @override
  String? get driverId;
  @override

  /// The driver's name, saved at dispatch so the client can see who is
  /// coming (clients can't read staff profiles).
  String? get driverName;
  @override

  /// The client's name and phone, saved when ops dispatches the job so the
  /// driver knows who to ask for and can call ahead (drivers can't read
  /// client records). Null on jobs dispatched before it existed.
  String? get clientName;
  @override
  String? get clientPhone;
  @override
  JobStatus get status;
  @override
  @NullableTimestampConverter()
  DateTime? get scheduledDate;
  @override
  TimeWindow get timeWindow;
  @override
  Address get address;
  @override
  List<String> get storageUnitIds;
  @override
  List<String> get scannedUnitIds;
  @override

  /// Pickup units the driver found weren't there to collect (the client
  /// packed fewer than they booked). They are cancelled, never billed,
  /// and no longer hold up the sign-off.
  List<String> get notCollectedUnitIds;
  @override
  List<String> get itemIds;
  @override
  String? get notes;
  @override
  String? get driverNotes;
  @override
  List<String> get photoIds;
  @override

  /// Pickup units the driver photographed on this job — each scanned
  /// first, so the photo is filed against the right box. Every collected
  /// unit needs one before the client signs.
  List<String> get photographedUnitIds;
  @override

  /// The client's signature: on a pickup, their acceptance of the storage
  /// contract (signed on the driver's phone, or on their own —
  /// [clientSignedOn]).
  String? get clientSignatureUrl;
  @override
  String? get clientConfirmMethod;
  @override

  /// When the client signed, and on whose phone.
  @NullableTimestampConverter()
  DateTime? get clientSignedAt;
  @override
  SignedOn? get clientSignedOn;
  @override

  /// The driver sent the contract to the client's phone to sign there
  /// (the client is notified; the order page asks them to sign).
  @NullableTimestampConverter()
  DateTime? get contractSentAt;
  @override

  /// The driver's countersignature for StrongBox on a pickup contract.
  String? get driverSignatureUrl;
  @override
  @NullableTimestampConverter()
  DateTime? get driverSignedAt;
  @override
  String? get driverSignerName;
  @override

  /// The signed contract PDF in Storage — written by the
  /// onJobUpdated Cloud Function once the pickup is signed for.
  String? get contractPath;
  @override

  /// Pickup fee (once-off, by vehicle) quoted when booked.
  double? get estimatedFee;
  @override

  /// Price-list vehicle chosen when a client booked from a quote.
  String? get pickupVehicleId;
  @override

  /// `quote` when a client booked it from the app, `request` for a
  /// client delivery request; null for ops-created.
  String? get source;
  @override

  /// Fleet vehicle (vehicles/{id}) dispatched for the job.
  String? get fleetVehicleId;
  @override

  /// Packing-helper hours booked for pickup day (0 = none).
  int get helperHours;
  @override

  /// Gate codes, parking, stairs — shown to the driver.
  String? get accessNotes;
  @override

  /// Packing supplies: what a supply drop-off delivers, or what the
  /// driver brings on a same-day pickup.
  List<SupplyLine> get supplies;
  @override

  /// Empty boxes per size a supply drop-off delivers (price-list box id
  /// → count). Free — the boxes are charged monthly once stored.
  Map<String, int> get emptyBoxes;
  @override

  /// Pickup booked with supplies delivered first (journey Path A).
  bool get suppliesFirst;
  @override

  /// The pickup ↔ supply drop-off pair of a Path A booking.
  String? get linkedJobId;
  @override

  /// Once-off charges for the job (vehicle + supplies + helper), billed
  /// on the client's next monthly invoice.
  int get onceOffZar;
  @override

  /// [onceOffZar] line by line — each transport trip at the per-trip
  /// price, each supply, the helper — as the invoice shows it. Empty on
  /// jobs booked before it existed; see [itemisedCharges].
  List<ChargeLine> get onceOffLines;
  @override

  /// Invoice id that billed [onceOffZar] — on a pickup, the invoice its
  /// sign-off raised (see `invoiceForOrder`).
  String? get invoicedIn;
  @override
  @NullableTimestampConverter()
  DateTime? get confirmedAt;
  @override
  String? get confirmedBy;
  @override

  /// Driver checked in "on my way" / "arrived".
  @NullableTimestampConverter()
  DateTime? get departedAt;
  @override
  @NullableTimestampConverter()
  DateTime? get arrivedAt;
  @override

  /// Pickup signed for at the client's door.
  @NullableTimestampConverter()
  DateTime? get collectedAt;
  @override

  /// Units scanned in at the facility (pickup) or handed over at the
  /// door (delivery).
  List<String> get receivedUnitIds;
  @override
  List<String> get handedOverUnitIds;
  @override

  /// Who signed for the job.
  String? get recipientName;
  @override
  bool get isRushJob;
  @override
  @NullableTimestampConverter()
  DateTime? get completedAt;
  @override
  @NullableTimestampConverter()
  DateTime? get cancelledAt;
  @override
  String? get cancelReason;
  @override

  /// `client` when the client cancelled it themselves (the cancelOrder
  /// function); null when ops cancelled or declined it.
  String? get cancelledBy;
  @override
  bool get isDeleted;
  @override
  @NullableTimestampConverter()
  DateTime? get createdAt;
  @override
  @NullableTimestampConverter()
  DateTime? get updatedAt;
  @override
  @JsonKey(ignore: true)
  _$$JobImplCopyWith<_$JobImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

JobEvent _$JobEventFromJson(Map<String, dynamic> json) {
  return _JobEvent.fromJson(json);
}

/// @nodoc
mixin _$JobEvent {
  String get id => throw _privateConstructorUsedError;
  String get type => throw _privateConstructorUsedError;
  String get description => throw _privateConstructorUsedError;
  String get actorId => throw _privateConstructorUsedError;
  String get actorName => throw _privateConstructorUsedError;
  Map<String, dynamic> get metadata => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get timestamp => throw _privateConstructorUsedError;

  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;
  @JsonKey(ignore: true)
  $JobEventCopyWith<JobEvent> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $JobEventCopyWith<$Res> {
  factory $JobEventCopyWith(JobEvent value, $Res Function(JobEvent) then) =
      _$JobEventCopyWithImpl<$Res, JobEvent>;
  @useResult
  $Res call(
      {String id,
      String type,
      String description,
      String actorId,
      String actorName,
      Map<String, dynamic> metadata,
      @NullableTimestampConverter() DateTime? timestamp});
}

/// @nodoc
class _$JobEventCopyWithImpl<$Res, $Val extends JobEvent>
    implements $JobEventCopyWith<$Res> {
  _$JobEventCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? type = null,
    Object? description = null,
    Object? actorId = null,
    Object? actorName = null,
    Object? metadata = null,
    Object? timestamp = freezed,
  }) {
    return _then(_value.copyWith(
      id: null == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
      type: null == type
          ? _value.type
          : type // ignore: cast_nullable_to_non_nullable
              as String,
      description: null == description
          ? _value.description
          : description // ignore: cast_nullable_to_non_nullable
              as String,
      actorId: null == actorId
          ? _value.actorId
          : actorId // ignore: cast_nullable_to_non_nullable
              as String,
      actorName: null == actorName
          ? _value.actorName
          : actorName // ignore: cast_nullable_to_non_nullable
              as String,
      metadata: null == metadata
          ? _value.metadata
          : metadata // ignore: cast_nullable_to_non_nullable
              as Map<String, dynamic>,
      timestamp: freezed == timestamp
          ? _value.timestamp
          : timestamp // ignore: cast_nullable_to_non_nullable
              as DateTime?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$JobEventImplCopyWith<$Res>
    implements $JobEventCopyWith<$Res> {
  factory _$$JobEventImplCopyWith(
          _$JobEventImpl value, $Res Function(_$JobEventImpl) then) =
      __$$JobEventImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String id,
      String type,
      String description,
      String actorId,
      String actorName,
      Map<String, dynamic> metadata,
      @NullableTimestampConverter() DateTime? timestamp});
}

/// @nodoc
class __$$JobEventImplCopyWithImpl<$Res>
    extends _$JobEventCopyWithImpl<$Res, _$JobEventImpl>
    implements _$$JobEventImplCopyWith<$Res> {
  __$$JobEventImplCopyWithImpl(
      _$JobEventImpl _value, $Res Function(_$JobEventImpl) _then)
      : super(_value, _then);

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? type = null,
    Object? description = null,
    Object? actorId = null,
    Object? actorName = null,
    Object? metadata = null,
    Object? timestamp = freezed,
  }) {
    return _then(_$JobEventImpl(
      id: null == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
      type: null == type
          ? _value.type
          : type // ignore: cast_nullable_to_non_nullable
              as String,
      description: null == description
          ? _value.description
          : description // ignore: cast_nullable_to_non_nullable
              as String,
      actorId: null == actorId
          ? _value.actorId
          : actorId // ignore: cast_nullable_to_non_nullable
              as String,
      actorName: null == actorName
          ? _value.actorName
          : actorName // ignore: cast_nullable_to_non_nullable
              as String,
      metadata: null == metadata
          ? _value._metadata
          : metadata // ignore: cast_nullable_to_non_nullable
              as Map<String, dynamic>,
      timestamp: freezed == timestamp
          ? _value.timestamp
          : timestamp // ignore: cast_nullable_to_non_nullable
              as DateTime?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$JobEventImpl implements _JobEvent {
  const _$JobEventImpl(
      {required this.id,
      this.type = '',
      this.description = '',
      this.actorId = '',
      this.actorName = '',
      final Map<String, dynamic> metadata = const {},
      @NullableTimestampConverter() this.timestamp})
      : _metadata = metadata;

  factory _$JobEventImpl.fromJson(Map<String, dynamic> json) =>
      _$$JobEventImplFromJson(json);

  @override
  final String id;
  @override
  @JsonKey()
  final String type;
  @override
  @JsonKey()
  final String description;
  @override
  @JsonKey()
  final String actorId;
  @override
  @JsonKey()
  final String actorName;
  final Map<String, dynamic> _metadata;
  @override
  @JsonKey()
  Map<String, dynamic> get metadata {
    if (_metadata is EqualUnmodifiableMapView) return _metadata;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_metadata);
  }

  @override
  @NullableTimestampConverter()
  final DateTime? timestamp;

  @override
  String toString() {
    return 'JobEvent(id: $id, type: $type, description: $description, actorId: $actorId, actorName: $actorName, metadata: $metadata, timestamp: $timestamp)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$JobEventImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.type, type) || other.type == type) &&
            (identical(other.description, description) ||
                other.description == description) &&
            (identical(other.actorId, actorId) || other.actorId == actorId) &&
            (identical(other.actorName, actorName) ||
                other.actorName == actorName) &&
            const DeepCollectionEquality().equals(other._metadata, _metadata) &&
            (identical(other.timestamp, timestamp) ||
                other.timestamp == timestamp));
  }

  @JsonKey(ignore: true)
  @override
  int get hashCode => Object.hash(runtimeType, id, type, description, actorId,
      actorName, const DeepCollectionEquality().hash(_metadata), timestamp);

  @JsonKey(ignore: true)
  @override
  @pragma('vm:prefer-inline')
  _$$JobEventImplCopyWith<_$JobEventImpl> get copyWith =>
      __$$JobEventImplCopyWithImpl<_$JobEventImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$JobEventImplToJson(
      this,
    );
  }
}

abstract class _JobEvent implements JobEvent {
  const factory _JobEvent(
          {required final String id,
          final String type,
          final String description,
          final String actorId,
          final String actorName,
          final Map<String, dynamic> metadata,
          @NullableTimestampConverter() final DateTime? timestamp}) =
      _$JobEventImpl;

  factory _JobEvent.fromJson(Map<String, dynamic> json) =
      _$JobEventImpl.fromJson;

  @override
  String get id;
  @override
  String get type;
  @override
  String get description;
  @override
  String get actorId;
  @override
  String get actorName;
  @override
  Map<String, dynamic> get metadata;
  @override
  @NullableTimestampConverter()
  DateTime? get timestamp;
  @override
  @JsonKey(ignore: true)
  _$$JobEventImplCopyWith<_$JobEventImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
