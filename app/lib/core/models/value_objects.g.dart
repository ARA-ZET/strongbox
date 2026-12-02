// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'value_objects.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$AddressImpl _$$AddressImplFromJson(Map<String, dynamic> json) =>
    _$AddressImpl(
      line1: json['line1'] as String? ?? '',
      line2: json['line2'] as String?,
      city: json['city'] as String? ?? '',
      state: json['state'] as String?,
      postCode: json['postCode'] as String? ?? '',
      country: json['country'] as String? ?? 'ZA',
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
    );

Map<String, dynamic> _$$AddressImplToJson(_$AddressImpl instance) =>
    <String, dynamic>{
      'line1': instance.line1,
      'line2': instance.line2,
      'city': instance.city,
      'state': instance.state,
      'postCode': instance.postCode,
      'country': instance.country,
      'lat': instance.lat,
      'lng': instance.lng,
    };

_$SavedAddressImpl _$$SavedAddressImplFromJson(Map<String, dynamic> json) =>
    _$SavedAddressImpl(
      id: json['id'] as String,
      label: json['label'] as String? ?? '',
      address: json['address'] == null
          ? const Address()
          : Address.fromJson(json['address'] as Map<String, dynamic>),
    );

Map<String, dynamic> _$$SavedAddressImplToJson(_$SavedAddressImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'label': instance.label,
      'address': instance.address.toJson(),
    };

_$SupplyLineImpl _$$SupplyLineImplFromJson(Map<String, dynamic> json) =>
    _$SupplyLineImpl(
      id: json['id'] as String,
      label: json['label'] as String? ?? '',
      qty: (json['qty'] as num?)?.toInt() ?? 0,
      unitZar: (json['unitZar'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$$SupplyLineImplToJson(_$SupplyLineImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'label': instance.label,
      'qty': instance.qty,
      'unitZar': instance.unitZar,
    };

_$ChargeLineImpl _$$ChargeLineImplFromJson(Map<String, dynamic> json) =>
    _$ChargeLineImpl(
      label: json['label'] as String? ?? '',
      amountZar: (json['amountZar'] as num?)?.toInt() ?? 0,
    );

Map<String, dynamic> _$$ChargeLineImplToJson(_$ChargeLineImpl instance) =>
    <String, dynamic>{
      'label': instance.label,
      'amountZar': instance.amountZar,
    };

_$NotificationPrefsImpl _$$NotificationPrefsImplFromJson(
        Map<String, dynamic> json) =>
    _$NotificationPrefsImpl(
      bookingUpdatesEmail: json['bookingUpdatesEmail'] as bool? ?? true,
      pickupStartedEmail: json['pickupStartedEmail'] as bool? ?? true,
      pickupStartedSms: json['pickupStartedSms'] as bool? ?? false,
      deliveryCompletedEmail: json['deliveryCompletedEmail'] as bool? ?? true,
      deliveryCompletedSms: json['deliveryCompletedSms'] as bool? ?? true,
      invoiceReadyEmail: json['invoiceReadyEmail'] as bool? ?? true,
      invoiceReadySms: json['invoiceReadySms'] as bool? ?? false,
      storageThresholdEmail: json['storageThresholdEmail'] as bool? ?? true,
      storageThresholdSms: json['storageThresholdSms'] as bool? ?? false,
    );

Map<String, dynamic> _$$NotificationPrefsImplToJson(
        _$NotificationPrefsImpl instance) =>
    <String, dynamic>{
      'bookingUpdatesEmail': instance.bookingUpdatesEmail,
      'pickupStartedEmail': instance.pickupStartedEmail,
      'pickupStartedSms': instance.pickupStartedSms,
      'deliveryCompletedEmail': instance.deliveryCompletedEmail,
      'deliveryCompletedSms': instance.deliveryCompletedSms,
      'invoiceReadyEmail': instance.invoiceReadyEmail,
      'invoiceReadySms': instance.invoiceReadySms,
      'storageThresholdEmail': instance.storageThresholdEmail,
      'storageThresholdSms': instance.storageThresholdSms,
    };

_$BreakPeriodImpl _$$BreakPeriodImplFromJson(Map<String, dynamic> json) =>
    _$BreakPeriodImpl(
      startedAt: DateTime.parse(json['startedAt'] as String),
      endedAt: json['endedAt'] == null
          ? null
          : DateTime.parse(json['endedAt'] as String),
    );

Map<String, dynamic> _$$BreakPeriodImplToJson(_$BreakPeriodImpl instance) =>
    <String, dynamic>{
      'startedAt': instance.startedAt.toIso8601String(),
      'endedAt': instance.endedAt?.toIso8601String(),
    };
