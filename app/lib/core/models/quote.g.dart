// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quote.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$CustomItemImpl _$$CustomItemImplFromJson(Map<String, dynamic> json) =>
    _$CustomItemImpl(
      label: json['label'] as String,
      lengthCm: (json['lengthCm'] as num).toInt(),
      widthCm: (json['widthCm'] as num).toInt(),
      heightCm: (json['heightCm'] as num).toInt(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    );

Map<String, dynamic> _$$CustomItemImplToJson(_$CustomItemImpl instance) =>
    <String, dynamic>{
      'label': instance.label,
      'lengthCm': instance.lengthCm,
      'widthCm': instance.widthCm,
      'heightCm': instance.heightCm,
      'quantity': instance.quantity,
    };

_$QuoteDraftImpl _$$QuoteDraftImplFromJson(Map<String, dynamic> json) =>
    _$QuoteDraftImpl(
      boxes: (json['boxes'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, (e as num).toInt()),
          ) ??
          const {},
      loose: (json['loose'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, (e as num).toInt()),
          ) ??
          const {},
      custom: (json['custom'] as List<dynamic>?)
              ?.map((e) => CustomItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      vehicleId: json['vehicleId'] as String?,
      supplies: (json['supplies'] as Map<String, dynamic>?)?.map(
            (k, e) => MapEntry(k, (e as num).toInt()),
          ) ??
          const {},
      helperHours: (json['helperHours'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$$QuoteDraftImplToJson(_$QuoteDraftImpl instance) =>
    <String, dynamic>{
      'boxes': instance.boxes,
      'loose': instance.loose,
      'custom': instance.custom.map((e) => e.toJson()).toList(),
      'vehicleId': instance.vehicleId,
      'supplies': instance.supplies,
      'helperHours': instance.helperHours,
    };
