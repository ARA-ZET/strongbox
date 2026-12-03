// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'storage_unit.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

StorageUnit _$StorageUnitFromJson(Map<String, dynamic> json) {
  return _StorageUnit.fromJson(json);
}

/// @nodoc
mixin _$StorageUnit {
  String get id => throw _privateConstructorUsedError;
  String get tenantId => throw _privateConstructorUsedError;
  String get clientId => throw _privateConstructorUsedError;
  String get qrCodeId => throw _privateConstructorUsedError;
  String? get parentId => throw _privateConstructorUsedError;
  UnitType get type => throw _privateConstructorUsedError;

  /// Box size or loose-item id from the shared price list
  /// (packages/pricing/pricing.json), e.g. `medium` or `dining-table`.
  String? get priceKey => throw _privateConstructorUsedError;

  /// Monthly rate in Rand recorded when the unit was registered. A later
  /// price-list change reaches it only through a price notice
  /// ([rateChange]). 0 when the unit predates pricing — see [StorageBill].
  int get monthlyRateZar => throw _privateConstructorUsedError;
  String get label => throw _privateConstructorUsedError;
  String? get description => throw _privateConstructorUsedError;
  StorageStatus get status => throw _privateConstructorUsedError;
  List<String> get photoIds => throw _privateConstructorUsedError;
  List<String> get tags => throw _privateConstructorUsedError;
  String? get category => throw _privateConstructorUsedError;
  double? get weight => throw _privateConstructorUsedError;
  String? get jobId => throw _privateConstructorUsedError;

  /// Bay / shelf at the facility, recorded when scanned in.
  String? get warehouseLocationId => throw _privateConstructorUsedError;

  /// Condition the driver recorded at collection.
  UnitCondition? get condition => throw _privateConstructorUsedError;

  /// Added by the driver at the door: it has a code but no printed label
  /// until the facility prints one, so it's photographed without a scan.
  bool get labelPending => throw _privateConstructorUsedError;

  /// Size in cm (`length`, `width`, `height`) of an item priced by its
  /// volume — the client's own items and anything measured at the door.
  Map<String, int>? get dimensionsCm => throw _privateConstructorUsedError;
  double? get volumeM3 => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get receivedAt => throw _privateConstructorUsedError;

  /// The day its monthly cycle began and the day its paid month runs out
  /// — its next renewal. Written by the billing functions; null until it
  /// is first billed.
  @NullableTimestampConverter()
  DateTime? get billingStart => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get billedThrough => throw _privateConstructorUsedError;

  /// A new monthly rate the client has been given notice of, and the
  /// renewal it starts on (functions/src/repricing.js). Billing makes it
  /// [monthlyRateZar] on that day.
  RateChange? get rateChange => throw _privateConstructorUsedError;
  bool get isDeleted => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get deletedAt => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get createdAt => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get updatedAt => throw _privateConstructorUsedError;

  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;
  @JsonKey(ignore: true)
  $StorageUnitCopyWith<StorageUnit> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $StorageUnitCopyWith<$Res> {
  factory $StorageUnitCopyWith(
          StorageUnit value, $Res Function(StorageUnit) then) =
      _$StorageUnitCopyWithImpl<$Res, StorageUnit>;
  @useResult
  $Res call(
      {String id,
      String tenantId,
      String clientId,
      String qrCodeId,
      String? parentId,
      UnitType type,
      String? priceKey,
      int monthlyRateZar,
      String label,
      String? description,
      StorageStatus status,
      List<String> photoIds,
      List<String> tags,
      String? category,
      double? weight,
      String? jobId,
      String? warehouseLocationId,
      UnitCondition? condition,
      bool labelPending,
      Map<String, int>? dimensionsCm,
      double? volumeM3,
      @NullableTimestampConverter() DateTime? receivedAt,
      @NullableTimestampConverter() DateTime? billingStart,
      @NullableTimestampConverter() DateTime? billedThrough,
      RateChange? rateChange,
      bool isDeleted,
      @NullableTimestampConverter() DateTime? deletedAt,
      @NullableTimestampConverter() DateTime? createdAt,
      @NullableTimestampConverter() DateTime? updatedAt});

  $RateChangeCopyWith<$Res>? get rateChange;
}

/// @nodoc
class _$StorageUnitCopyWithImpl<$Res, $Val extends StorageUnit>
    implements $StorageUnitCopyWith<$Res> {
  _$StorageUnitCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? tenantId = null,
    Object? clientId = null,
    Object? qrCodeId = null,
    Object? parentId = freezed,
    Object? type = null,
    Object? priceKey = freezed,
    Object? monthlyRateZar = null,
    Object? label = null,
    Object? description = freezed,
    Object? status = null,
    Object? photoIds = null,
    Object? tags = null,
    Object? category = freezed,
    Object? weight = freezed,
    Object? jobId = freezed,
    Object? warehouseLocationId = freezed,
    Object? condition = freezed,
    Object? labelPending = null,
    Object? dimensionsCm = freezed,
    Object? volumeM3 = freezed,
    Object? receivedAt = freezed,
    Object? billingStart = freezed,
    Object? billedThrough = freezed,
    Object? rateChange = freezed,
    Object? isDeleted = null,
    Object? deletedAt = freezed,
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
      clientId: null == clientId
          ? _value.clientId
          : clientId // ignore: cast_nullable_to_non_nullable
              as String,
      qrCodeId: null == qrCodeId
          ? _value.qrCodeId
          : qrCodeId // ignore: cast_nullable_to_non_nullable
              as String,
      parentId: freezed == parentId
          ? _value.parentId
          : parentId // ignore: cast_nullable_to_non_nullable
              as String?,
      type: null == type
          ? _value.type
          : type // ignore: cast_nullable_to_non_nullable
              as UnitType,
      priceKey: freezed == priceKey
          ? _value.priceKey
          : priceKey // ignore: cast_nullable_to_non_nullable
              as String?,
      monthlyRateZar: null == monthlyRateZar
          ? _value.monthlyRateZar
          : monthlyRateZar // ignore: cast_nullable_to_non_nullable
              as int,
      label: null == label
          ? _value.label
          : label // ignore: cast_nullable_to_non_nullable
              as String,
      description: freezed == description
          ? _value.description
          : description // ignore: cast_nullable_to_non_nullable
              as String?,
      status: null == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as StorageStatus,
      photoIds: null == photoIds
          ? _value.photoIds
          : photoIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      tags: null == tags
          ? _value.tags
          : tags // ignore: cast_nullable_to_non_nullable
              as List<String>,
      category: freezed == category
          ? _value.category
          : category // ignore: cast_nullable_to_non_nullable
              as String?,
      weight: freezed == weight
          ? _value.weight
          : weight // ignore: cast_nullable_to_non_nullable
              as double?,
      jobId: freezed == jobId
          ? _value.jobId
          : jobId // ignore: cast_nullable_to_non_nullable
              as String?,
      warehouseLocationId: freezed == warehouseLocationId
          ? _value.warehouseLocationId
          : warehouseLocationId // ignore: cast_nullable_to_non_nullable
              as String?,
      condition: freezed == condition
          ? _value.condition
          : condition // ignore: cast_nullable_to_non_nullable
              as UnitCondition?,
      labelPending: null == labelPending
          ? _value.labelPending
          : labelPending // ignore: cast_nullable_to_non_nullable
              as bool,
      dimensionsCm: freezed == dimensionsCm
          ? _value.dimensionsCm
          : dimensionsCm // ignore: cast_nullable_to_non_nullable
              as Map<String, int>?,
      volumeM3: freezed == volumeM3
          ? _value.volumeM3
          : volumeM3 // ignore: cast_nullable_to_non_nullable
              as double?,
      receivedAt: freezed == receivedAt
          ? _value.receivedAt
          : receivedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      billingStart: freezed == billingStart
          ? _value.billingStart
          : billingStart // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      billedThrough: freezed == billedThrough
          ? _value.billedThrough
          : billedThrough // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      rateChange: freezed == rateChange
          ? _value.rateChange
          : rateChange // ignore: cast_nullable_to_non_nullable
              as RateChange?,
      isDeleted: null == isDeleted
          ? _value.isDeleted
          : isDeleted // ignore: cast_nullable_to_non_nullable
              as bool,
      deletedAt: freezed == deletedAt
          ? _value.deletedAt
          : deletedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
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
  $RateChangeCopyWith<$Res>? get rateChange {
    if (_value.rateChange == null) {
      return null;
    }

    return $RateChangeCopyWith<$Res>(_value.rateChange!, (value) {
      return _then(_value.copyWith(rateChange: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$StorageUnitImplCopyWith<$Res>
    implements $StorageUnitCopyWith<$Res> {
  factory _$$StorageUnitImplCopyWith(
          _$StorageUnitImpl value, $Res Function(_$StorageUnitImpl) then) =
      __$$StorageUnitImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String id,
      String tenantId,
      String clientId,
      String qrCodeId,
      String? parentId,
      UnitType type,
      String? priceKey,
      int monthlyRateZar,
      String label,
      String? description,
      StorageStatus status,
      List<String> photoIds,
      List<String> tags,
      String? category,
      double? weight,
      String? jobId,
      String? warehouseLocationId,
      UnitCondition? condition,
      bool labelPending,
      Map<String, int>? dimensionsCm,
      double? volumeM3,
      @NullableTimestampConverter() DateTime? receivedAt,
      @NullableTimestampConverter() DateTime? billingStart,
      @NullableTimestampConverter() DateTime? billedThrough,
      RateChange? rateChange,
      bool isDeleted,
      @NullableTimestampConverter() DateTime? deletedAt,
      @NullableTimestampConverter() DateTime? createdAt,
      @NullableTimestampConverter() DateTime? updatedAt});

  @override
  $RateChangeCopyWith<$Res>? get rateChange;
}

/// @nodoc
class __$$StorageUnitImplCopyWithImpl<$Res>
    extends _$StorageUnitCopyWithImpl<$Res, _$StorageUnitImpl>
    implements _$$StorageUnitImplCopyWith<$Res> {
  __$$StorageUnitImplCopyWithImpl(
      _$StorageUnitImpl _value, $Res Function(_$StorageUnitImpl) _then)
      : super(_value, _then);

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? tenantId = null,
    Object? clientId = null,
    Object? qrCodeId = null,
    Object? parentId = freezed,
    Object? type = null,
    Object? priceKey = freezed,
    Object? monthlyRateZar = null,
    Object? label = null,
    Object? description = freezed,
    Object? status = null,
    Object? photoIds = null,
    Object? tags = null,
    Object? category = freezed,
    Object? weight = freezed,
    Object? jobId = freezed,
    Object? warehouseLocationId = freezed,
    Object? condition = freezed,
    Object? labelPending = null,
    Object? dimensionsCm = freezed,
    Object? volumeM3 = freezed,
    Object? receivedAt = freezed,
    Object? billingStart = freezed,
    Object? billedThrough = freezed,
    Object? rateChange = freezed,
    Object? isDeleted = null,
    Object? deletedAt = freezed,
    Object? createdAt = freezed,
    Object? updatedAt = freezed,
  }) {
    return _then(_$StorageUnitImpl(
      id: null == id
          ? _value.id
          : id // ignore: cast_nullable_to_non_nullable
              as String,
      tenantId: null == tenantId
          ? _value.tenantId
          : tenantId // ignore: cast_nullable_to_non_nullable
              as String,
      clientId: null == clientId
          ? _value.clientId
          : clientId // ignore: cast_nullable_to_non_nullable
              as String,
      qrCodeId: null == qrCodeId
          ? _value.qrCodeId
          : qrCodeId // ignore: cast_nullable_to_non_nullable
              as String,
      parentId: freezed == parentId
          ? _value.parentId
          : parentId // ignore: cast_nullable_to_non_nullable
              as String?,
      type: null == type
          ? _value.type
          : type // ignore: cast_nullable_to_non_nullable
              as UnitType,
      priceKey: freezed == priceKey
          ? _value.priceKey
          : priceKey // ignore: cast_nullable_to_non_nullable
              as String?,
      monthlyRateZar: null == monthlyRateZar
          ? _value.monthlyRateZar
          : monthlyRateZar // ignore: cast_nullable_to_non_nullable
              as int,
      label: null == label
          ? _value.label
          : label // ignore: cast_nullable_to_non_nullable
              as String,
      description: freezed == description
          ? _value.description
          : description // ignore: cast_nullable_to_non_nullable
              as String?,
      status: null == status
          ? _value.status
          : status // ignore: cast_nullable_to_non_nullable
              as StorageStatus,
      photoIds: null == photoIds
          ? _value._photoIds
          : photoIds // ignore: cast_nullable_to_non_nullable
              as List<String>,
      tags: null == tags
          ? _value._tags
          : tags // ignore: cast_nullable_to_non_nullable
              as List<String>,
      category: freezed == category
          ? _value.category
          : category // ignore: cast_nullable_to_non_nullable
              as String?,
      weight: freezed == weight
          ? _value.weight
          : weight // ignore: cast_nullable_to_non_nullable
              as double?,
      jobId: freezed == jobId
          ? _value.jobId
          : jobId // ignore: cast_nullable_to_non_nullable
              as String?,
      warehouseLocationId: freezed == warehouseLocationId
          ? _value.warehouseLocationId
          : warehouseLocationId // ignore: cast_nullable_to_non_nullable
              as String?,
      condition: freezed == condition
          ? _value.condition
          : condition // ignore: cast_nullable_to_non_nullable
              as UnitCondition?,
      labelPending: null == labelPending
          ? _value.labelPending
          : labelPending // ignore: cast_nullable_to_non_nullable
              as bool,
      dimensionsCm: freezed == dimensionsCm
          ? _value._dimensionsCm
          : dimensionsCm // ignore: cast_nullable_to_non_nullable
              as Map<String, int>?,
      volumeM3: freezed == volumeM3
          ? _value.volumeM3
          : volumeM3 // ignore: cast_nullable_to_non_nullable
              as double?,
      receivedAt: freezed == receivedAt
          ? _value.receivedAt
          : receivedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      billingStart: freezed == billingStart
          ? _value.billingStart
          : billingStart // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      billedThrough: freezed == billedThrough
          ? _value.billedThrough
          : billedThrough // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      rateChange: freezed == rateChange
          ? _value.rateChange
          : rateChange // ignore: cast_nullable_to_non_nullable
              as RateChange?,
      isDeleted: null == isDeleted
          ? _value.isDeleted
          : isDeleted // ignore: cast_nullable_to_non_nullable
              as bool,
      deletedAt: freezed == deletedAt
          ? _value.deletedAt
          : deletedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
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
class _$StorageUnitImpl implements _StorageUnit {
  const _$StorageUnitImpl(
      {required this.id,
      required this.tenantId,
      required this.clientId,
      this.qrCodeId = '',
      this.parentId,
      this.type = UnitType.closed,
      this.priceKey,
      this.monthlyRateZar = 0,
      this.label = '',
      this.description,
      this.status = StorageStatus.pendingPickup,
      final List<String> photoIds = const [],
      final List<String> tags = const [],
      this.category,
      this.weight,
      this.jobId,
      this.warehouseLocationId,
      this.condition,
      this.labelPending = false,
      final Map<String, int>? dimensionsCm,
      this.volumeM3,
      @NullableTimestampConverter() this.receivedAt,
      @NullableTimestampConverter() this.billingStart,
      @NullableTimestampConverter() this.billedThrough,
      this.rateChange,
      this.isDeleted = false,
      @NullableTimestampConverter() this.deletedAt,
      @NullableTimestampConverter() this.createdAt,
      @NullableTimestampConverter() this.updatedAt})
      : _photoIds = photoIds,
        _tags = tags,
        _dimensionsCm = dimensionsCm;

  factory _$StorageUnitImpl.fromJson(Map<String, dynamic> json) =>
      _$$StorageUnitImplFromJson(json);

  @override
  final String id;
  @override
  final String tenantId;
  @override
  final String clientId;
  @override
  @JsonKey()
  final String qrCodeId;
  @override
  final String? parentId;
  @override
  @JsonKey()
  final UnitType type;

  /// Box size or loose-item id from the shared price list
  /// (packages/pricing/pricing.json), e.g. `medium` or `dining-table`.
  @override
  final String? priceKey;

  /// Monthly rate in Rand recorded when the unit was registered. A later
  /// price-list change reaches it only through a price notice
  /// ([rateChange]). 0 when the unit predates pricing — see [StorageBill].
  @override
  @JsonKey()
  final int monthlyRateZar;
  @override
  @JsonKey()
  final String label;
  @override
  final String? description;
  @override
  @JsonKey()
  final StorageStatus status;
  final List<String> _photoIds;
  @override
  @JsonKey()
  List<String> get photoIds {
    if (_photoIds is EqualUnmodifiableListView) return _photoIds;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_photoIds);
  }

  final List<String> _tags;
  @override
  @JsonKey()
  List<String> get tags {
    if (_tags is EqualUnmodifiableListView) return _tags;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_tags);
  }

  @override
  final String? category;
  @override
  final double? weight;
  @override
  final String? jobId;

  /// Bay / shelf at the facility, recorded when scanned in.
  @override
  final String? warehouseLocationId;

  /// Condition the driver recorded at collection.
  @override
  final UnitCondition? condition;

  /// Added by the driver at the door: it has a code but no printed label
  /// until the facility prints one, so it's photographed without a scan.
  @override
  @JsonKey()
  final bool labelPending;

  /// Size in cm (`length`, `width`, `height`) of an item priced by its
  /// volume — the client's own items and anything measured at the door.
  final Map<String, int>? _dimensionsCm;

  /// Size in cm (`length`, `width`, `height`) of an item priced by its
  /// volume — the client's own items and anything measured at the door.
  @override
  Map<String, int>? get dimensionsCm {
    final value = _dimensionsCm;
    if (value == null) return null;
    if (_dimensionsCm is EqualUnmodifiableMapView) return _dimensionsCm;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(value);
  }

  @override
  final double? volumeM3;
  @override
  @NullableTimestampConverter()
  final DateTime? receivedAt;

  /// The day its monthly cycle began and the day its paid month runs out
  /// — its next renewal. Written by the billing functions; null until it
  /// is first billed.
  @override
  @NullableTimestampConverter()
  final DateTime? billingStart;
  @override
  @NullableTimestampConverter()
  final DateTime? billedThrough;

  /// A new monthly rate the client has been given notice of, and the
  /// renewal it starts on (functions/src/repricing.js). Billing makes it
  /// [monthlyRateZar] on that day.
  @override
  final RateChange? rateChange;
  @override
  @JsonKey()
  final bool isDeleted;
  @override
  @NullableTimestampConverter()
  final DateTime? deletedAt;
  @override
  @NullableTimestampConverter()
  final DateTime? createdAt;
  @override
  @NullableTimestampConverter()
  final DateTime? updatedAt;

  @override
  String toString() {
    return 'StorageUnit(id: $id, tenantId: $tenantId, clientId: $clientId, qrCodeId: $qrCodeId, parentId: $parentId, type: $type, priceKey: $priceKey, monthlyRateZar: $monthlyRateZar, label: $label, description: $description, status: $status, photoIds: $photoIds, tags: $tags, category: $category, weight: $weight, jobId: $jobId, warehouseLocationId: $warehouseLocationId, condition: $condition, labelPending: $labelPending, dimensionsCm: $dimensionsCm, volumeM3: $volumeM3, receivedAt: $receivedAt, billingStart: $billingStart, billedThrough: $billedThrough, rateChange: $rateChange, isDeleted: $isDeleted, deletedAt: $deletedAt, createdAt: $createdAt, updatedAt: $updatedAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$StorageUnitImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.tenantId, tenantId) ||
                other.tenantId == tenantId) &&
            (identical(other.clientId, clientId) ||
                other.clientId == clientId) &&
            (identical(other.qrCodeId, qrCodeId) ||
                other.qrCodeId == qrCodeId) &&
            (identical(other.parentId, parentId) ||
                other.parentId == parentId) &&
            (identical(other.type, type) || other.type == type) &&
            (identical(other.priceKey, priceKey) ||
                other.priceKey == priceKey) &&
            (identical(other.monthlyRateZar, monthlyRateZar) ||
                other.monthlyRateZar == monthlyRateZar) &&
            (identical(other.label, label) || other.label == label) &&
            (identical(other.description, description) ||
                other.description == description) &&
            (identical(other.status, status) || other.status == status) &&
            const DeepCollectionEquality().equals(other._photoIds, _photoIds) &&
            const DeepCollectionEquality().equals(other._tags, _tags) &&
            (identical(other.category, category) ||
                other.category == category) &&
            (identical(other.weight, weight) || other.weight == weight) &&
            (identical(other.jobId, jobId) || other.jobId == jobId) &&
            (identical(other.warehouseLocationId, warehouseLocationId) ||
                other.warehouseLocationId == warehouseLocationId) &&
            (identical(other.condition, condition) ||
                other.condition == condition) &&
            (identical(other.labelPending, labelPending) ||
                other.labelPending == labelPending) &&
            const DeepCollectionEquality()
                .equals(other._dimensionsCm, _dimensionsCm) &&
            (identical(other.volumeM3, volumeM3) ||
                other.volumeM3 == volumeM3) &&
            (identical(other.receivedAt, receivedAt) ||
                other.receivedAt == receivedAt) &&
            (identical(other.billingStart, billingStart) ||
                other.billingStart == billingStart) &&
            (identical(other.billedThrough, billedThrough) ||
                other.billedThrough == billedThrough) &&
            (identical(other.rateChange, rateChange) ||
                other.rateChange == rateChange) &&
            (identical(other.isDeleted, isDeleted) ||
                other.isDeleted == isDeleted) &&
            (identical(other.deletedAt, deletedAt) ||
                other.deletedAt == deletedAt) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt) &&
            (identical(other.updatedAt, updatedAt) ||
                other.updatedAt == updatedAt));
  }

  @JsonKey(ignore: true)
  @override
  int get hashCode => Object.hashAll([
        runtimeType,
        id,
        tenantId,
        clientId,
        qrCodeId,
        parentId,
        type,
        priceKey,
        monthlyRateZar,
        label,
        description,
        status,
        const DeepCollectionEquality().hash(_photoIds),
        const DeepCollectionEquality().hash(_tags),
        category,
        weight,
        jobId,
        warehouseLocationId,
        condition,
        labelPending,
        const DeepCollectionEquality().hash(_dimensionsCm),
        volumeM3,
        receivedAt,
        billingStart,
        billedThrough,
        rateChange,
        isDeleted,
        deletedAt,
        createdAt,
        updatedAt
      ]);

  @JsonKey(ignore: true)
  @override
  @pragma('vm:prefer-inline')
  _$$StorageUnitImplCopyWith<_$StorageUnitImpl> get copyWith =>
      __$$StorageUnitImplCopyWithImpl<_$StorageUnitImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$StorageUnitImplToJson(
      this,
    );
  }
}

abstract class _StorageUnit implements StorageUnit {
  const factory _StorageUnit(
          {required final String id,
          required final String tenantId,
          required final String clientId,
          final String qrCodeId,
          final String? parentId,
          final UnitType type,
          final String? priceKey,
          final int monthlyRateZar,
          final String label,
          final String? description,
          final StorageStatus status,
          final List<String> photoIds,
          final List<String> tags,
          final String? category,
          final double? weight,
          final String? jobId,
          final String? warehouseLocationId,
          final UnitCondition? condition,
          final bool labelPending,
          final Map<String, int>? dimensionsCm,
          final double? volumeM3,
          @NullableTimestampConverter() final DateTime? receivedAt,
          @NullableTimestampConverter() final DateTime? billingStart,
          @NullableTimestampConverter() final DateTime? billedThrough,
          final RateChange? rateChange,
          final bool isDeleted,
          @NullableTimestampConverter() final DateTime? deletedAt,
          @NullableTimestampConverter() final DateTime? createdAt,
          @NullableTimestampConverter() final DateTime? updatedAt}) =
      _$StorageUnitImpl;

  factory _StorageUnit.fromJson(Map<String, dynamic> json) =
      _$StorageUnitImpl.fromJson;

  @override
  String get id;
  @override
  String get tenantId;
  @override
  String get clientId;
  @override
  String get qrCodeId;
  @override
  String? get parentId;
  @override
  UnitType get type;
  @override

  /// Box size or loose-item id from the shared price list
  /// (packages/pricing/pricing.json), e.g. `medium` or `dining-table`.
  String? get priceKey;
  @override

  /// Monthly rate in Rand recorded when the unit was registered. A later
  /// price-list change reaches it only through a price notice
  /// ([rateChange]). 0 when the unit predates pricing — see [StorageBill].
  int get monthlyRateZar;
  @override
  String get label;
  @override
  String? get description;
  @override
  StorageStatus get status;
  @override
  List<String> get photoIds;
  @override
  List<String> get tags;
  @override
  String? get category;
  @override
  double? get weight;
  @override
  String? get jobId;
  @override

  /// Bay / shelf at the facility, recorded when scanned in.
  String? get warehouseLocationId;
  @override

  /// Condition the driver recorded at collection.
  UnitCondition? get condition;
  @override

  /// Added by the driver at the door: it has a code but no printed label
  /// until the facility prints one, so it's photographed without a scan.
  bool get labelPending;
  @override

  /// Size in cm (`length`, `width`, `height`) of an item priced by its
  /// volume — the client's own items and anything measured at the door.
  Map<String, int>? get dimensionsCm;
  @override
  double? get volumeM3;
  @override
  @NullableTimestampConverter()
  DateTime? get receivedAt;
  @override

  /// The day its monthly cycle began and the day its paid month runs out
  /// — its next renewal. Written by the billing functions; null until it
  /// is first billed.
  @NullableTimestampConverter()
  DateTime? get billingStart;
  @override
  @NullableTimestampConverter()
  DateTime? get billedThrough;
  @override

  /// A new monthly rate the client has been given notice of, and the
  /// renewal it starts on (functions/src/repricing.js). Billing makes it
  /// [monthlyRateZar] on that day.
  RateChange? get rateChange;
  @override
  bool get isDeleted;
  @override
  @NullableTimestampConverter()
  DateTime? get deletedAt;
  @override
  @NullableTimestampConverter()
  DateTime? get createdAt;
  @override
  @NullableTimestampConverter()
  DateTime? get updatedAt;
  @override
  @JsonKey(ignore: true)
  _$$StorageUnitImplCopyWith<_$StorageUnitImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

RateChange _$RateChangeFromJson(Map<String, dynamic> json) {
  return _RateChange.fromJson(json);
}

/// @nodoc
mixin _$RateChange {
  int get rateZar => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get effectiveFrom => throw _privateConstructorUsedError;
  String? get noticeId => throw _privateConstructorUsedError;

  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;
  @JsonKey(ignore: true)
  $RateChangeCopyWith<RateChange> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $RateChangeCopyWith<$Res> {
  factory $RateChangeCopyWith(
          RateChange value, $Res Function(RateChange) then) =
      _$RateChangeCopyWithImpl<$Res, RateChange>;
  @useResult
  $Res call(
      {int rateZar,
      @NullableTimestampConverter() DateTime? effectiveFrom,
      String? noticeId});
}

/// @nodoc
class _$RateChangeCopyWithImpl<$Res, $Val extends RateChange>
    implements $RateChangeCopyWith<$Res> {
  _$RateChangeCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? rateZar = null,
    Object? effectiveFrom = freezed,
    Object? noticeId = freezed,
  }) {
    return _then(_value.copyWith(
      rateZar: null == rateZar
          ? _value.rateZar
          : rateZar // ignore: cast_nullable_to_non_nullable
              as int,
      effectiveFrom: freezed == effectiveFrom
          ? _value.effectiveFrom
          : effectiveFrom // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      noticeId: freezed == noticeId
          ? _value.noticeId
          : noticeId // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$RateChangeImplCopyWith<$Res>
    implements $RateChangeCopyWith<$Res> {
  factory _$$RateChangeImplCopyWith(
          _$RateChangeImpl value, $Res Function(_$RateChangeImpl) then) =
      __$$RateChangeImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {int rateZar,
      @NullableTimestampConverter() DateTime? effectiveFrom,
      String? noticeId});
}

/// @nodoc
class __$$RateChangeImplCopyWithImpl<$Res>
    extends _$RateChangeCopyWithImpl<$Res, _$RateChangeImpl>
    implements _$$RateChangeImplCopyWith<$Res> {
  __$$RateChangeImplCopyWithImpl(
      _$RateChangeImpl _value, $Res Function(_$RateChangeImpl) _then)
      : super(_value, _then);

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? rateZar = null,
    Object? effectiveFrom = freezed,
    Object? noticeId = freezed,
  }) {
    return _then(_$RateChangeImpl(
      rateZar: null == rateZar
          ? _value.rateZar
          : rateZar // ignore: cast_nullable_to_non_nullable
              as int,
      effectiveFrom: freezed == effectiveFrom
          ? _value.effectiveFrom
          : effectiveFrom // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      noticeId: freezed == noticeId
          ? _value.noticeId
          : noticeId // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$RateChangeImpl implements _RateChange {
  const _$RateChangeImpl(
      {this.rateZar = 0,
      @NullableTimestampConverter() this.effectiveFrom,
      this.noticeId});

  factory _$RateChangeImpl.fromJson(Map<String, dynamic> json) =>
      _$$RateChangeImplFromJson(json);

  @override
  @JsonKey()
  final int rateZar;
  @override
  @NullableTimestampConverter()
  final DateTime? effectiveFrom;
  @override
  final String? noticeId;

  @override
  String toString() {
    return 'RateChange(rateZar: $rateZar, effectiveFrom: $effectiveFrom, noticeId: $noticeId)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$RateChangeImpl &&
            (identical(other.rateZar, rateZar) || other.rateZar == rateZar) &&
            (identical(other.effectiveFrom, effectiveFrom) ||
                other.effectiveFrom == effectiveFrom) &&
            (identical(other.noticeId, noticeId) ||
                other.noticeId == noticeId));
  }

  @JsonKey(ignore: true)
  @override
  int get hashCode =>
      Object.hash(runtimeType, rateZar, effectiveFrom, noticeId);

  @JsonKey(ignore: true)
  @override
  @pragma('vm:prefer-inline')
  _$$RateChangeImplCopyWith<_$RateChangeImpl> get copyWith =>
      __$$RateChangeImplCopyWithImpl<_$RateChangeImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$RateChangeImplToJson(
      this,
    );
  }
}

abstract class _RateChange implements RateChange {
  const factory _RateChange(
      {final int rateZar,
      @NullableTimestampConverter() final DateTime? effectiveFrom,
      final String? noticeId}) = _$RateChangeImpl;

  factory _RateChange.fromJson(Map<String, dynamic> json) =
      _$RateChangeImpl.fromJson;

  @override
  int get rateZar;
  @override
  @NullableTimestampConverter()
  DateTime? get effectiveFrom;
  @override
  String? get noticeId;
  @override
  @JsonKey(ignore: true)
  _$$RateChangeImplCopyWith<_$RateChangeImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
