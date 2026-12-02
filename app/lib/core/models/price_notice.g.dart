// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'price_notice.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$PriceNoticeImpl _$$PriceNoticeImplFromJson(Map<String, dynamic> json) =>
    _$PriceNoticeImpl(
      id: json['id'] as String,
      tenantId: json['tenantId'] as String? ?? '',
      clientId: json['clientId'] as String? ?? '',
      reference: json['reference'] as String? ?? '',
      direction: json['direction'] as String? ?? 'increase',
      noticeDays: (json['noticeDays'] as num?)?.toInt() ?? 30,
      lines: (json['lines'] as List<dynamic>?)
              ?.map((e) => PriceNoticeLine.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      currentMonthlyZar: (json['currentMonthlyZar'] as num?)?.toInt() ?? 0,
      newMonthlyZar: (json['newMonthlyZar'] as num?)?.toInt() ?? 0,
      effectiveFrom:
          const NullableTimestampConverter().fromJson(json['effectiveFrom']),
      issuedAt: const NullableTimestampConverter().fromJson(json['issuedAt']),
      pdfPath: json['pdfPath'] as String?,
    );

Map<String, dynamic> _$$PriceNoticeImplToJson(_$PriceNoticeImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'tenantId': instance.tenantId,
      'clientId': instance.clientId,
      'reference': instance.reference,
      'direction': instance.direction,
      'noticeDays': instance.noticeDays,
      'lines': instance.lines.map((e) => e.toJson()).toList(),
      'currentMonthlyZar': instance.currentMonthlyZar,
      'newMonthlyZar': instance.newMonthlyZar,
      'effectiveFrom':
          const NullableTimestampConverter().toJson(instance.effectiveFrom),
      'issuedAt': const NullableTimestampConverter().toJson(instance.issuedAt),
      'pdfPath': instance.pdfPath,
    };

_$PriceNoticeLineImpl _$$PriceNoticeLineImplFromJson(
        Map<String, dynamic> json) =>
    _$PriceNoticeLineImpl(
      unitId: json['unitId'] as String? ?? '',
      qrCodeId: json['qrCodeId'] as String? ?? '',
      label: json['label'] as String? ?? '',
      oldRateZar: (json['oldRateZar'] as num?)?.toInt() ?? 0,
      newRateZar: (json['newRateZar'] as num?)?.toInt() ?? 0,
      effectiveFrom:
          const NullableTimestampConverter().fromJson(json['effectiveFrom']),
      withdrawn: json['withdrawn'] as bool? ?? false,
    );

Map<String, dynamic> _$$PriceNoticeLineImplToJson(
        _$PriceNoticeLineImpl instance) =>
    <String, dynamic>{
      'unitId': instance.unitId,
      'qrCodeId': instance.qrCodeId,
      'label': instance.label,
      'oldRateZar': instance.oldRateZar,
      'newRateZar': instance.newRateZar,
      'effectiveFrom':
          const NullableTimestampConverter().toJson(instance.effectiveFrom),
      'withdrawn': instance.withdrawn,
    };
