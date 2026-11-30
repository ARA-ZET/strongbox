// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'quote.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
    'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models');

CustomItem _$CustomItemFromJson(Map<String, dynamic> json) {
  return _CustomItem.fromJson(json);
}

/// @nodoc
mixin _$CustomItem {
  String get label => throw _privateConstructorUsedError;
  int get lengthCm => throw _privateConstructorUsedError;
  int get widthCm => throw _privateConstructorUsedError;
  int get heightCm => throw _privateConstructorUsedError;
  int get quantity => throw _privateConstructorUsedError;

  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;
  @JsonKey(ignore: true)
  $CustomItemCopyWith<CustomItem> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $CustomItemCopyWith<$Res> {
  factory $CustomItemCopyWith(
          CustomItem value, $Res Function(CustomItem) then) =
      _$CustomItemCopyWithImpl<$Res, CustomItem>;
  @useResult
  $Res call(
      {String label, int lengthCm, int widthCm, int heightCm, int quantity});
}

/// @nodoc
class _$CustomItemCopyWithImpl<$Res, $Val extends CustomItem>
    implements $CustomItemCopyWith<$Res> {
  _$CustomItemCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? label = null,
    Object? lengthCm = null,
    Object? widthCm = null,
    Object? heightCm = null,
    Object? quantity = null,
  }) {
    return _then(_value.copyWith(
      label: null == label
          ? _value.label
          : label // ignore: cast_nullable_to_non_nullable
              as String,
      lengthCm: null == lengthCm
          ? _value.lengthCm
          : lengthCm // ignore: cast_nullable_to_non_nullable
              as int,
      widthCm: null == widthCm
          ? _value.widthCm
          : widthCm // ignore: cast_nullable_to_non_nullable
              as int,
      heightCm: null == heightCm
          ? _value.heightCm
          : heightCm // ignore: cast_nullable_to_non_nullable
              as int,
      quantity: null == quantity
          ? _value.quantity
          : quantity // ignore: cast_nullable_to_non_nullable
              as int,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$CustomItemImplCopyWith<$Res>
    implements $CustomItemCopyWith<$Res> {
  factory _$$CustomItemImplCopyWith(
          _$CustomItemImpl value, $Res Function(_$CustomItemImpl) then) =
      __$$CustomItemImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {String label, int lengthCm, int widthCm, int heightCm, int quantity});
}

/// @nodoc
class __$$CustomItemImplCopyWithImpl<$Res>
    extends _$CustomItemCopyWithImpl<$Res, _$CustomItemImpl>
    implements _$$CustomItemImplCopyWith<$Res> {
  __$$CustomItemImplCopyWithImpl(
      _$CustomItemImpl _value, $Res Function(_$CustomItemImpl) _then)
      : super(_value, _then);

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? label = null,
    Object? lengthCm = null,
    Object? widthCm = null,
    Object? heightCm = null,
    Object? quantity = null,
  }) {
    return _then(_$CustomItemImpl(
      label: null == label
          ? _value.label
          : label // ignore: cast_nullable_to_non_nullable
              as String,
      lengthCm: null == lengthCm
          ? _value.lengthCm
          : lengthCm // ignore: cast_nullable_to_non_nullable
              as int,
      widthCm: null == widthCm
          ? _value.widthCm
          : widthCm // ignore: cast_nullable_to_non_nullable
              as int,
      heightCm: null == heightCm
          ? _value.heightCm
          : heightCm // ignore: cast_nullable_to_non_nullable
              as int,
      quantity: null == quantity
          ? _value.quantity
          : quantity // ignore: cast_nullable_to_non_nullable
              as int,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$CustomItemImpl extends _CustomItem {
  const _$CustomItemImpl(
      {required this.label,
      required this.lengthCm,
      required this.widthCm,
      required this.heightCm,
      this.quantity = 1})
      : super._();

  factory _$CustomItemImpl.fromJson(Map<String, dynamic> json) =>
      _$$CustomItemImplFromJson(json);

  @override
  final String label;
  @override
  final int lengthCm;
  @override
  final int widthCm;
  @override
  final int heightCm;
  @override
  @JsonKey()
  final int quantity;

  @override
  String toString() {
    return 'CustomItem(label: $label, lengthCm: $lengthCm, widthCm: $widthCm, heightCm: $heightCm, quantity: $quantity)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$CustomItemImpl &&
            (identical(other.label, label) || other.label == label) &&
            (identical(other.lengthCm, lengthCm) ||
                other.lengthCm == lengthCm) &&
            (identical(other.widthCm, widthCm) || other.widthCm == widthCm) &&
            (identical(other.heightCm, heightCm) ||
                other.heightCm == heightCm) &&
            (identical(other.quantity, quantity) ||
                other.quantity == quantity));
  }

  @JsonKey(ignore: true)
  @override
  int get hashCode =>
      Object.hash(runtimeType, label, lengthCm, widthCm, heightCm, quantity);

  @JsonKey(ignore: true)
  @override
  @pragma('vm:prefer-inline')
  _$$CustomItemImplCopyWith<_$CustomItemImpl> get copyWith =>
      __$$CustomItemImplCopyWithImpl<_$CustomItemImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$CustomItemImplToJson(
      this,
    );
  }
}

abstract class _CustomItem extends CustomItem {
  const factory _CustomItem(
      {required final String label,
      required final int lengthCm,
      required final int widthCm,
      required final int heightCm,
      final int quantity}) = _$CustomItemImpl;
  const _CustomItem._() : super._();

  factory _CustomItem.fromJson(Map<String, dynamic> json) =
      _$CustomItemImpl.fromJson;

  @override
  String get label;
  @override
  int get lengthCm;
  @override
  int get widthCm;
  @override
  int get heightCm;
  @override
  int get quantity;
  @override
  @JsonKey(ignore: true)
  _$$CustomItemImplCopyWith<_$CustomItemImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

QuoteDraft _$QuoteDraftFromJson(Map<String, dynamic> json) {
  return _QuoteDraft.fromJson(json);
}

/// @nodoc
mixin _$QuoteDraft {
  Map<String, int> get boxes => throw _privateConstructorUsedError;
  Map<String, int> get loose => throw _privateConstructorUsedError;

  /// The client's own items, priced by size.
  List<CustomItem> get custom => throw _privateConstructorUsedError;
  String? get vehicleId => throw _privateConstructorUsedError;

  /// Packing supplies by price-list id (once-off each).
  Map<String, int> get supplies => throw _privateConstructorUsedError;

  /// Packing-helper hours on pickup day (0 = none).
  int get helperHours => throw _privateConstructorUsedError;

  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;
  @JsonKey(ignore: true)
  $QuoteDraftCopyWith<QuoteDraft> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $QuoteDraftCopyWith<$Res> {
  factory $QuoteDraftCopyWith(
          QuoteDraft value, $Res Function(QuoteDraft) then) =
      _$QuoteDraftCopyWithImpl<$Res, QuoteDraft>;
  @useResult
  $Res call(
      {Map<String, int> boxes,
      Map<String, int> loose,
      List<CustomItem> custom,
      String? vehicleId,
      Map<String, int> supplies,
      int helperHours});
}

/// @nodoc
class _$QuoteDraftCopyWithImpl<$Res, $Val extends QuoteDraft>
    implements $QuoteDraftCopyWith<$Res> {
  _$QuoteDraftCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? boxes = null,
    Object? loose = null,
    Object? custom = null,
    Object? vehicleId = freezed,
    Object? supplies = null,
    Object? helperHours = null,
  }) {
    return _then(_value.copyWith(
      boxes: null == boxes
          ? _value.boxes
          : boxes // ignore: cast_nullable_to_non_nullable
              as Map<String, int>,
      loose: null == loose
          ? _value.loose
          : loose // ignore: cast_nullable_to_non_nullable
              as Map<String, int>,
      custom: null == custom
          ? _value.custom
          : custom // ignore: cast_nullable_to_non_nullable
              as List<CustomItem>,
      vehicleId: freezed == vehicleId
          ? _value.vehicleId
          : vehicleId // ignore: cast_nullable_to_non_nullable
              as String?,
      supplies: null == supplies
          ? _value.supplies
          : supplies // ignore: cast_nullable_to_non_nullable
              as Map<String, int>,
      helperHours: null == helperHours
          ? _value.helperHours
          : helperHours // ignore: cast_nullable_to_non_nullable
              as int,
    ) as $Val);
  }
}

/// @nodoc
abstract class _$$QuoteDraftImplCopyWith<$Res>
    implements $QuoteDraftCopyWith<$Res> {
  factory _$$QuoteDraftImplCopyWith(
          _$QuoteDraftImpl value, $Res Function(_$QuoteDraftImpl) then) =
      __$$QuoteDraftImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call(
      {Map<String, int> boxes,
      Map<String, int> loose,
      List<CustomItem> custom,
      String? vehicleId,
      Map<String, int> supplies,
      int helperHours});
}

/// @nodoc
class __$$QuoteDraftImplCopyWithImpl<$Res>
    extends _$QuoteDraftCopyWithImpl<$Res, _$QuoteDraftImpl>
    implements _$$QuoteDraftImplCopyWith<$Res> {
  __$$QuoteDraftImplCopyWithImpl(
      _$QuoteDraftImpl _value, $Res Function(_$QuoteDraftImpl) _then)
      : super(_value, _then);

  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? boxes = null,
    Object? loose = null,
    Object? custom = null,
    Object? vehicleId = freezed,
    Object? supplies = null,
    Object? helperHours = null,
  }) {
    return _then(_$QuoteDraftImpl(
      boxes: null == boxes
          ? _value._boxes
          : boxes // ignore: cast_nullable_to_non_nullable
              as Map<String, int>,
      loose: null == loose
          ? _value._loose
          : loose // ignore: cast_nullable_to_non_nullable
              as Map<String, int>,
      custom: null == custom
          ? _value._custom
          : custom // ignore: cast_nullable_to_non_nullable
              as List<CustomItem>,
      vehicleId: freezed == vehicleId
          ? _value.vehicleId
          : vehicleId // ignore: cast_nullable_to_non_nullable
              as String?,
      supplies: null == supplies
          ? _value._supplies
          : supplies // ignore: cast_nullable_to_non_nullable
              as Map<String, int>,
      helperHours: null == helperHours
          ? _value.helperHours
          : helperHours // ignore: cast_nullable_to_non_nullable
              as int,
    ));
  }
}

/// @nodoc
@JsonSerializable()
class _$QuoteDraftImpl extends _QuoteDraft {
  const _$QuoteDraftImpl(
      {final Map<String, int> boxes = const {},
      final Map<String, int> loose = const {},
      final List<CustomItem> custom = const [],
      this.vehicleId,
      final Map<String, int> supplies = const {},
      this.helperHours = 0})
      : _boxes = boxes,
        _loose = loose,
        _custom = custom,
        _supplies = supplies,
        super._();

  factory _$QuoteDraftImpl.fromJson(Map<String, dynamic> json) =>
      _$$QuoteDraftImplFromJson(json);

  final Map<String, int> _boxes;
  @override
  @JsonKey()
  Map<String, int> get boxes {
    if (_boxes is EqualUnmodifiableMapView) return _boxes;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_boxes);
  }

  final Map<String, int> _loose;
  @override
  @JsonKey()
  Map<String, int> get loose {
    if (_loose is EqualUnmodifiableMapView) return _loose;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_loose);
  }

  /// The client's own items, priced by size.
  final List<CustomItem> _custom;

  /// The client's own items, priced by size.
  @override
  @JsonKey()
  List<CustomItem> get custom {
    if (_custom is EqualUnmodifiableListView) return _custom;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_custom);
  }

  @override
  final String? vehicleId;

  /// Packing supplies by price-list id (once-off each).
  final Map<String, int> _supplies;

  /// Packing supplies by price-list id (once-off each).
  @override
  @JsonKey()
  Map<String, int> get supplies {
    if (_supplies is EqualUnmodifiableMapView) return _supplies;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_supplies);
  }

  /// Packing-helper hours on pickup day (0 = none).
  @override
  @JsonKey()
  final int helperHours;

  @override
  String toString() {
    return 'QuoteDraft(boxes: $boxes, loose: $loose, custom: $custom, vehicleId: $vehicleId, supplies: $supplies, helperHours: $helperHours)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$QuoteDraftImpl &&
            const DeepCollectionEquality().equals(other._boxes, _boxes) &&
            const DeepCollectionEquality().equals(other._loose, _loose) &&
            const DeepCollectionEquality().equals(other._custom, _custom) &&
            (identical(other.vehicleId, vehicleId) ||
                other.vehicleId == vehicleId) &&
            const DeepCollectionEquality().equals(other._supplies, _supplies) &&
            (identical(other.helperHours, helperHours) ||
                other.helperHours == helperHours));
  }

  @JsonKey(ignore: true)
  @override
  int get hashCode => Object.hash(
      runtimeType,
      const DeepCollectionEquality().hash(_boxes),
      const DeepCollectionEquality().hash(_loose),
      const DeepCollectionEquality().hash(_custom),
      vehicleId,
      const DeepCollectionEquality().hash(_supplies),
      helperHours);

  @JsonKey(ignore: true)
  @override
  @pragma('vm:prefer-inline')
  _$$QuoteDraftImplCopyWith<_$QuoteDraftImpl> get copyWith =>
      __$$QuoteDraftImplCopyWithImpl<_$QuoteDraftImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$QuoteDraftImplToJson(
      this,
    );
  }
}

abstract class _QuoteDraft extends QuoteDraft {
  const factory _QuoteDraft(
      {final Map<String, int> boxes,
      final Map<String, int> loose,
      final List<CustomItem> custom,
      final String? vehicleId,
      final Map<String, int> supplies,
      final int helperHours}) = _$QuoteDraftImpl;
  const _QuoteDraft._() : super._();

  factory _QuoteDraft.fromJson(Map<String, dynamic> json) =
      _$QuoteDraftImpl.fromJson;

  @override
  Map<String, int> get boxes;
  @override
  Map<String, int> get loose;
  @override

  /// The client's own items, priced by size.
  List<CustomItem> get custom;
  @override
  String? get vehicleId;
  @override

  /// Packing supplies by price-list id (once-off each).
  Map<String, int> get supplies;
  @override

  /// Packing-helper hours on pickup day (0 = none).
  int get helperHours;
  @override
  @JsonKey(ignore: true)
  _$$QuoteDraftImplCopyWith<_$QuoteDraftImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
