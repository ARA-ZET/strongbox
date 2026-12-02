// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'price_notice.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

PriceNotice _$PriceNoticeFromJson(Map<String, dynamic> json) {
  return _PriceNotice.fromJson(json);
}

/// @nodoc
mixin _$PriceNotice {
  String get id => throw _privateConstructorUsedError;
  String get tenantId => throw _privateConstructorUsedError;
  String get clientId => throw _privateConstructorUsedError;
  String get reference => throw _privateConstructorUsedError;

  /// `increase`, `decrease`, `mixed` or `withdrawn`.
  String get direction => throw _privateConstructorUsedError;
  int get noticeDays => throw _privateConstructorUsedError;
  List<PriceNoticeLine> get lines => throw _privateConstructorUsedError;

  /// What the listed items cost a month now, and once every change has
  /// started.
  int get currentMonthlyZar => throw _privateConstructorUsedError;
  int get newMonthlyZar => throw _privateConstructorUsedError;

  /// The earliest change; null when the notice only withdraws one.
  @NullableTimestampConverter()
  DateTime? get effectiveFrom => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get issuedAt => throw _privateConstructorUsedError;
  String? get pdfPath => throw _privateConstructorUsedError;

  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;
  @JsonKey(ignore: true)
  $PriceNoticeCopyWith<PriceNotice> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $PriceNoticeCopyWith<$Res> {
  factory $PriceNoticeCopyWith(
          PriceNotice value, $Res Function(PriceNotice) then) =
      _$PriceNoticeCopyWithImpl<$Res, PriceNotice>;
  @useResult
  $Res call(
      {String id,
      String tenantId,
      String clientId,
      String reference,
      String direction,
      int noticeDays,
      List<PriceNoticeLine> lines,
      int currentMonthlyZar,
      int newMonthlyZar,
      @NullableTimestampConverter() DateTime? effectiveFrom,
      @NullableTimestampConverter() DateTime? issuedAt,
      String? pdfPath});
}

/// @nodoc
class _$PriceNoticeCopyWithImpl<$Res, $Val extends PriceNotice>
    implements $PriceNoticeCopyWith<$Res> {
  _$PriceNoticeCopyWithImpl(this._value, this._then);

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
    Object? reference = null,
    Object? direction = null,
    Object? noticeDays = null,
    Object? lines = null,
    Object? currentMonthlyZar = null,
    Object? newMonthlyZar = null,
    Object? effectiveFrom = freezed,
    Object? issuedAt = freezed,
    Object? pdfPath = freezed,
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
      reference: null == reference
          ? _value.reference
          : reference // ignore: cast_nullable_to_non_nullable
              as String,
      direction: null == direction
          ? _value.direction
          : direction // ignore: cast_nullable_to_non_nullable
              as String,
      noticeDays: null == noticeDays
          ? _value.noticeDays
          : noticeDays // ignore: cast_nullable_to_non_nullable
              as int,
      lines: null == lines
          ? _value.lines
          : lines // ignore: cast_nullable_to_non_nullable
              as List<PriceNoticeLine>,
      currentMonthlyZar: null == currentMonthlyZar
          ? _value.currentMonthlyZar
          : currentMonthlyZar // ignore: cast_nullable_to_non_nullable
              as int,
      newMonthlyZar: null == newMonthlyZar
          ? _value.newMonthlyZar
          : newMonthlyZar // ignore: cast_nullable_to_non_nullable
              as int,
      effectiveFrom: freezed == effectiveFrom
          ? _value.effectiveFrom
          : effectiveFrom // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      issuedAt: freezed == issuedAt
          ? _value.issuedAt
          : issuedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      pdfPath: freezed == pdfPath
          ? _value.pdfPath
          : pdfPath // ignore: cast_nullable_to_non_nullable
              as String?,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$PriceNoticeImplCopyWith<$Res>
    implements $PriceNoticeCopyWith<$Res> {
  factory _$$PriceNoticeImplCopyWith(
          _$PriceNoticeImpl value, $Res Function(_$PriceNoticeImpl) then) =
      __$$PriceNoticeImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String id,
      String tenantId,
      String clientId,
      String reference,
      String direction,
      int noticeDays,
      List<PriceNoticeLine> lines,
      int currentMonthlyZar,
      int newMonthlyZar,
      @NullableTimestampConverter() DateTime? effectiveFrom,
      @NullableTimestampConverter() DateTime? issuedAt,
      String? pdfPath});
}

/// @nodoc
class __$$PriceNoticeImplCopyWithImpl<$Res>
    extends _$PriceNoticeCopyWithImpl<$Res, _$PriceNoticeImpl>
    implements _$$PriceNoticeImplCopyWith<$Res> {
  __$$PriceNoticeImplCopyWithImpl(
      _$PriceNoticeImpl _value, $Res Function(_$PriceNoticeImpl) _then)
      : super(_value, _then);

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? tenantId = null,
    Object? clientId = null,
    Object? reference = null,
    Object? direction = null,
    Object? noticeDays = null,
    Object? lines = null,
    Object? currentMonthlyZar = null,
    Object? newMonthlyZar = null,
    Object? effectiveFrom = freezed,
    Object? issuedAt = freezed,
    Object? pdfPath = freezed,
  }) {
    return _then(_$PriceNoticeImpl(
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
      reference: null == reference
          ? _value.reference
          : reference // ignore: cast_nullable_to_non_nullable
              as String,
      direction: null == direction
          ? _value.direction
          : direction // ignore: cast_nullable_to_non_nullable
              as String,
      noticeDays: null == noticeDays
          ? _value.noticeDays
          : noticeDays // ignore: cast_nullable_to_non_nullable
              as int,
      lines: null == lines
          ? _value._lines
          : lines // ignore: cast_nullable_to_non_nullable
              as List<PriceNoticeLine>,
      currentMonthlyZar: null == currentMonthlyZar
          ? _value.currentMonthlyZar
          : currentMonthlyZar // ignore: cast_nullable_to_non_nullable
              as int,
      newMonthlyZar: null == newMonthlyZar
          ? _value.newMonthlyZar
          : newMonthlyZar // ignore: cast_nullable_to_non_nullable
              as int,
      effectiveFrom: freezed == effectiveFrom
          ? _value.effectiveFrom
          : effectiveFrom // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      issuedAt: freezed == issuedAt
          ? _value.issuedAt
          : issuedAt // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      pdfPath: freezed == pdfPath
          ? _value.pdfPath
          : pdfPath // ignore: cast_nullable_to_non_nullable
              as String?,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$PriceNoticeImpl extends _PriceNotice {
  const _$PriceNoticeImpl(
      {required this.id,
      this.tenantId = '',
      this.clientId = '',
      this.reference = '',
      this.direction = 'increase',
      this.noticeDays = 30,
      final List<PriceNoticeLine> lines = const [],
      this.currentMonthlyZar = 0,
      this.newMonthlyZar = 0,
      @NullableTimestampConverter() this.effectiveFrom,
      @NullableTimestampConverter() this.issuedAt,
      this.pdfPath})
      : _lines = lines,
        super._();

  factory _$PriceNoticeImpl.fromJson(Map<String, dynamic> json) =>
      _$$PriceNoticeImplFromJson(json);

  @override
  final String id;
  @override
  @JsonKey()
  final String tenantId;
  @override
  @JsonKey()
  final String clientId;
  @override
  @JsonKey()
  final String reference;

  /// `increase`, `decrease`, `mixed` or `withdrawn`.
  @override
  @JsonKey()
  final String direction;
  @override
  @JsonKey()
  final int noticeDays;
  final List<PriceNoticeLine> _lines;
  @override
  @JsonKey()
  List<PriceNoticeLine> get lines {
    if (_lines is EqualUnmodifiableListView) return _lines;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_lines);
  }

  /// What the listed items cost a month now, and once every change has
  /// started.
  @override
  @JsonKey()
  final int currentMonthlyZar;
  @override
  @JsonKey()
  final int newMonthlyZar;

  /// The earliest change; null when the notice only withdraws one.
  @override
  @NullableTimestampConverter()
  final DateTime? effectiveFrom;
  @override
  @NullableTimestampConverter()
  final DateTime? issuedAt;
  @override
  final String? pdfPath;

  @override
  String toString() {
    return 'PriceNotice(id: $id, tenantId: $tenantId, clientId: $clientId, reference: $reference, direction: $direction, noticeDays: $noticeDays, lines: $lines, currentMonthlyZar: $currentMonthlyZar, newMonthlyZar: $newMonthlyZar, effectiveFrom: $effectiveFrom, issuedAt: $issuedAt, pdfPath: $pdfPath)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$PriceNoticeImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.tenantId, tenantId) ||
                other.tenantId == tenantId) &&
            (identical(other.clientId, clientId) ||
                other.clientId == clientId) &&
            (identical(other.reference, reference) ||
                other.reference == reference) &&
            (identical(other.direction, direction) ||
                other.direction == direction) &&
            (identical(other.noticeDays, noticeDays) ||
                other.noticeDays == noticeDays) &&
            const DeepCollectionEquality().equals(other._lines, _lines) &&
            (identical(other.currentMonthlyZar, currentMonthlyZar) ||
                other.currentMonthlyZar == currentMonthlyZar) &&
            (identical(other.newMonthlyZar, newMonthlyZar) ||
                other.newMonthlyZar == newMonthlyZar) &&
            (identical(other.effectiveFrom, effectiveFrom) ||
                other.effectiveFrom == effectiveFrom) &&
            (identical(other.issuedAt, issuedAt) ||
                other.issuedAt == issuedAt) &&
            (identical(other.pdfPath, pdfPath) || other.pdfPath == pdfPath));
  }

  @JsonKey(ignore: true)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      id,
      tenantId,
      clientId,
      reference,
      direction,
      noticeDays,
      const DeepCollectionEquality().hash(_lines),
      currentMonthlyZar,
      newMonthlyZar,
      effectiveFrom,
      issuedAt,
      pdfPath);

  @JsonKey(ignore: true)
  @override
  @pragma('vm:prefer-inline')
  _$$PriceNoticeImplCopyWith<_$PriceNoticeImpl> get copyWith =>
      __$$PriceNoticeImplCopyWithImpl<_$PriceNoticeImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$PriceNoticeImplToJson(
      this,
    );
  }
}

abstract class _PriceNotice extends PriceNotice {
  const factory _PriceNotice(
      {required final String id,
      final String tenantId,
      final String clientId,
      final String reference,
      final String direction,
      final int noticeDays,
      final List<PriceNoticeLine> lines,
      final int currentMonthlyZar,
      final int newMonthlyZar,
      @NullableTimestampConverter() final DateTime? effectiveFrom,
      @NullableTimestampConverter() final DateTime? issuedAt,
      final String? pdfPath}) = _$PriceNoticeImpl;
  const _PriceNotice._() : super._();

  factory _PriceNotice.fromJson(Map<String, dynamic> json) =
      _$PriceNoticeImpl.fromJson;

  @override
  String get id;
  @override
  String get tenantId;
  @override
  String get clientId;
  @override
  String get reference;
  @override

  /// `increase`, `decrease`, `mixed` or `withdrawn`.
  String get direction;
  @override
  int get noticeDays;
  @override
  List<PriceNoticeLine> get lines;
  @override

  /// What the listed items cost a month now, and once every change has
  /// started.
  int get currentMonthlyZar;
  @override
  int get newMonthlyZar;
  @override

  /// The earliest change; null when the notice only withdraws one.
  @NullableTimestampConverter()
  DateTime? get effectiveFrom;
  @override
  @NullableTimestampConverter()
  DateTime? get issuedAt;
  @override
  String? get pdfPath;
  @override
  @JsonKey(ignore: true)
  _$$PriceNoticeImplCopyWith<_$PriceNoticeImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

PriceNoticeLine _$PriceNoticeLineFromJson(Map<String, dynamic> json) {
  return _PriceNoticeLine.fromJson(json);
}

/// @nodoc
mixin _$PriceNoticeLine {
  String get unitId => throw _privateConstructorUsedError;
  String get qrCodeId => throw _privateConstructorUsedError;
  String get label => throw _privateConstructorUsedError;
  int get oldRateZar => throw _privateConstructorUsedError;
  int get newRateZar => throw _privateConstructorUsedError;
  @NullableTimestampConverter()
  DateTime? get effectiveFrom => throw _privateConstructorUsedError;
  bool get withdrawn => throw _privateConstructorUsedError;

  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;
  @JsonKey(ignore: true)
  $PriceNoticeLineCopyWith<PriceNoticeLine> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $PriceNoticeLineCopyWith<$Res> {
  factory $PriceNoticeLineCopyWith(
          PriceNoticeLine value, $Res Function(PriceNoticeLine) then) =
      _$PriceNoticeLineCopyWithImpl<$Res, PriceNoticeLine>;
  @useResult
  $Res call(
      {String unitId,
      String qrCodeId,
      String label,
      int oldRateZar,
      int newRateZar,
      @NullableTimestampConverter() DateTime? effectiveFrom,
      bool withdrawn});
}

/// @nodoc
class _$PriceNoticeLineCopyWithImpl<$Res, $Val extends PriceNoticeLine>
    implements $PriceNoticeLineCopyWith<$Res> {
  _$PriceNoticeLineCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? unitId = null,
    Object? qrCodeId = null,
    Object? label = null,
    Object? oldRateZar = null,
    Object? newRateZar = null,
    Object? effectiveFrom = freezed,
    Object? withdrawn = null,
  }) {
    return _then(_value.copyWith(
      unitId: null == unitId
          ? _value.unitId
          : unitId // ignore: cast_nullable_to_non_nullable
              as String,
      qrCodeId: null == qrCodeId
          ? _value.qrCodeId
          : qrCodeId // ignore: cast_nullable_to_non_nullable
              as String,
      label: null == label
          ? _value.label
          : label // ignore: cast_nullable_to_non_nullable
              as String,
      oldRateZar: null == oldRateZar
          ? _value.oldRateZar
          : oldRateZar // ignore: cast_nullable_to_non_nullable
              as int,
      newRateZar: null == newRateZar
          ? _value.newRateZar
          : newRateZar // ignore: cast_nullable_to_non_nullable
              as int,
      effectiveFrom: freezed == effectiveFrom
          ? _value.effectiveFrom
          : effectiveFrom // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      withdrawn: null == withdrawn
          ? _value.withdrawn
          : withdrawn // ignore: cast_nullable_to_non_nullable
              as bool,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$PriceNoticeLineImplCopyWith<$Res>
    implements $PriceNoticeLineCopyWith<$Res> {
  factory _$$PriceNoticeLineImplCopyWith(_$PriceNoticeLineImpl value,
          $Res Function(_$PriceNoticeLineImpl) then) =
      __$$PriceNoticeLineImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String unitId,
      String qrCodeId,
      String label,
      int oldRateZar,
      int newRateZar,
      @NullableTimestampConverter() DateTime? effectiveFrom,
      bool withdrawn});
}

/// @nodoc
class __$$PriceNoticeLineImplCopyWithImpl<$Res>
    extends _$PriceNoticeLineCopyWithImpl<$Res, _$PriceNoticeLineImpl>
    implements _$$PriceNoticeLineImplCopyWith<$Res> {
  __$$PriceNoticeLineImplCopyWithImpl(
      _$PriceNoticeLineImpl _value, $Res Function(_$PriceNoticeLineImpl) _then)
      : super(_value, _then);

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? unitId = null,
    Object? qrCodeId = null,
    Object? label = null,
    Object? oldRateZar = null,
    Object? newRateZar = null,
    Object? effectiveFrom = freezed,
    Object? withdrawn = null,
  }) {
    return _then(_$PriceNoticeLineImpl(
      unitId: null == unitId
          ? _value.unitId
          : unitId // ignore: cast_nullable_to_non_nullable
              as String,
      qrCodeId: null == qrCodeId
          ? _value.qrCodeId
          : qrCodeId // ignore: cast_nullable_to_non_nullable
              as String,
      label: null == label
          ? _value.label
          : label // ignore: cast_nullable_to_non_nullable
              as String,
      oldRateZar: null == oldRateZar
          ? _value.oldRateZar
          : oldRateZar // ignore: cast_nullable_to_non_nullable
              as int,
      newRateZar: null == newRateZar
          ? _value.newRateZar
          : newRateZar // ignore: cast_nullable_to_non_nullable
              as int,
      effectiveFrom: freezed == effectiveFrom
          ? _value.effectiveFrom
          : effectiveFrom // ignore: cast_nullable_to_non_nullable
              as DateTime?,
      withdrawn: null == withdrawn
          ? _value.withdrawn
          : withdrawn // ignore: cast_nullable_to_non_nullable
              as bool,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$PriceNoticeLineImpl implements _PriceNoticeLine {
  const _$PriceNoticeLineImpl(
      {this.unitId = '',
      this.qrCodeId = '',
      this.label = '',
      this.oldRateZar = 0,
      this.newRateZar = 0,
      @NullableTimestampConverter() this.effectiveFrom,
      this.withdrawn = false});

  factory _$PriceNoticeLineImpl.fromJson(Map<String, dynamic> json) =>
      _$$PriceNoticeLineImplFromJson(json);

  @override
  @JsonKey()
  final String unitId;
  @override
  @JsonKey()
  final String qrCodeId;
  @override
  @JsonKey()
  final String label;
  @override
  @JsonKey()
  final int oldRateZar;
  @override
  @JsonKey()
  final int newRateZar;
  @override
  @NullableTimestampConverter()
  final DateTime? effectiveFrom;
  @override
  @JsonKey()
  final bool withdrawn;

  @override
  String toString() {
    return 'PriceNoticeLine(unitId: $unitId, qrCodeId: $qrCodeId, label: $label, oldRateZar: $oldRateZar, newRateZar: $newRateZar, effectiveFrom: $effectiveFrom, withdrawn: $withdrawn)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$PriceNoticeLineImpl &&
            (identical(other.unitId, unitId) || other.unitId == unitId) &&
            (identical(other.qrCodeId, qrCodeId) ||
                other.qrCodeId == qrCodeId) &&
            (identical(other.label, label) || other.label == label) &&
            (identical(other.oldRateZar, oldRateZar) ||
                other.oldRateZar == oldRateZar) &&
            (identical(other.newRateZar, newRateZar) ||
                other.newRateZar == newRateZar) &&
            (identical(other.effectiveFrom, effectiveFrom) ||
                other.effectiveFrom == effectiveFrom) &&
            (identical(other.withdrawn, withdrawn) ||
                other.withdrawn == withdrawn));
  }

  @JsonKey(ignore: true)
  @override
  int get hashCode => Object.hash(runtimeType, unitId, qrCodeId, label,
      oldRateZar, newRateZar, effectiveFrom, withdrawn);

  @JsonKey(ignore: true)
  @override
  @pragma('vm:prefer-inline')
  _$$PriceNoticeLineImplCopyWith<_$PriceNoticeLineImpl> get copyWith =>
      __$$PriceNoticeLineImplCopyWithImpl<_$PriceNoticeLineImpl>(
          this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$PriceNoticeLineImplToJson(
      this,
    );
  }
}

abstract class _PriceNoticeLine implements PriceNoticeLine {
  const factory _PriceNoticeLine(
      {final String unitId,
      final String qrCodeId,
      final String label,
      final int oldRateZar,
      final int newRateZar,
      @NullableTimestampConverter() final DateTime? effectiveFrom,
      final bool withdrawn}) = _$PriceNoticeLineImpl;

  factory _PriceNoticeLine.fromJson(Map<String, dynamic> json) =
      _$PriceNoticeLineImpl.fromJson;

  @override
  String get unitId;
  @override
  String get qrCodeId;
  @override
  String get label;
  @override
  int get oldRateZar;
  @override
  int get newRateZar;
  @override
  @NullableTimestampConverter()
  DateTime? get effectiveFrom;
  @override
  bool get withdrawn;
  @override
  @JsonKey(ignore: true)
  _$$PriceNoticeLineImplCopyWith<_$PriceNoticeLineImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
