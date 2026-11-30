// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'price_catalog.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$BoxPriceImpl _$$BoxPriceImplFromJson(Map<String, dynamic> json) =>
    _$BoxPriceImpl(
      id: json['id'] as String,
      label: json['label'] as String,
      description: json['desc'] as String? ?? '',
      litres: (json['litres'] as num?)?.toInt() ?? 0,
      monthlyZar: (json['price'] as num).toInt(),
      active: json['active'] as bool? ?? true,
    );

Map<String, dynamic> _$$BoxPriceImplToJson(_$BoxPriceImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'label': instance.label,
      'desc': instance.description,
      'litres': instance.litres,
      'price': instance.monthlyZar,
      'active': instance.active,
    };

_$LooseItemPriceImpl _$$LooseItemPriceImplFromJson(Map<String, dynamic> json) =>
    _$LooseItemPriceImpl(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      icon: json['icon'] as String? ?? 'inventory_2',
      lengthCm: (json['lengthCm'] as num?)?.toInt() ?? 0,
      widthCm: (json['widthCm'] as num?)?.toInt() ?? 0,
      heightCm: (json['heightCm'] as num?)?.toInt() ?? 0,
      monthlyZar: (json['price'] as num).toInt(),
      active: json['active'] as bool? ?? true,
    );

Map<String, dynamic> _$$LooseItemPriceImplToJson(
        _$LooseItemPriceImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'category': instance.category,
      'icon': instance.icon,
      'lengthCm': instance.lengthCm,
      'widthCm': instance.widthCm,
      'heightCm': instance.heightCm,
      'price': instance.monthlyZar,
      'active': instance.active,
    };

_$VehiclePriceImpl _$$VehiclePriceImplFromJson(Map<String, dynamic> json) =>
    _$VehiclePriceImpl(
      id: json['id'] as String,
      label: json['label'] as String,
      description: json['desc'] as String? ?? '',
      capacityM3: (json['capacityM3'] as num?)?.toDouble() ?? 0.0,
      onceOffZar: (json['price'] as num).toInt(),
      recommended: json['recommended'] as bool? ?? false,
      icon: json['icon'] as String? ?? 'local_shipping',
      active: json['active'] as bool? ?? true,
    );

Map<String, dynamic> _$$VehiclePriceImplToJson(_$VehiclePriceImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'label': instance.label,
      'desc': instance.description,
      'capacityM3': instance.capacityM3,
      'price': instance.onceOffZar,
      'recommended': instance.recommended,
      'icon': instance.icon,
      'active': instance.active,
    };

_$SupplyPriceImpl _$$SupplyPriceImplFromJson(Map<String, dynamic> json) =>
    _$SupplyPriceImpl(
      id: json['id'] as String,
      label: json['label'] as String,
      description: json['desc'] as String? ?? '',
      onceOffZar: (json['price'] as num).toInt(),
      active: json['active'] as bool? ?? true,
    );

Map<String, dynamic> _$$SupplyPriceImplToJson(_$SupplyPriceImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'label': instance.label,
      'desc': instance.description,
      'price': instance.onceOffZar,
      'active': instance.active,
    };

_$PackingHelperPriceImpl _$$PackingHelperPriceImplFromJson(
        Map<String, dynamic> json) =>
    _$PackingHelperPriceImpl(
      label: json['label'] as String? ?? 'Packing helper',
      description: json['desc'] as String? ?? '',
      hourlyZar: (json['price'] as num?)?.toInt() ?? 0,
      minHours: (json['minHours'] as num?)?.toInt() ?? 2,
      active: json['active'] as bool? ?? true,
    );

Map<String, dynamic> _$$PackingHelperPriceImplToJson(
        _$PackingHelperPriceImpl instance) =>
    <String, dynamic>{
      'label': instance.label,
      'desc': instance.description,
      'price': instance.hourlyZar,
      'minHours': instance.minHours,
      'active': instance.active,
    };

_$MeasuredItemPriceImpl _$$MeasuredItemPriceImplFromJson(
        Map<String, dynamic> json) =>
    _$MeasuredItemPriceImpl(
      label: json['label'] as String? ?? 'Your own item (by size)',
      description: json['desc'] as String? ?? '',
      perM3Zar: (json['price'] as num?)?.toInt() ?? 0,
      active: json['active'] as bool? ?? true,
    );

Map<String, dynamic> _$$MeasuredItemPriceImplToJson(
        _$MeasuredItemPriceImpl instance) =>
    <String, dynamic>{
      'label': instance.label,
      'desc': instance.description,
      'price': instance.perM3Zar,
      'active': instance.active,
    };

_$PriceCatalogImpl _$$PriceCatalogImplFromJson(Map<String, dynamic> json) =>
    _$PriceCatalogImpl(
      boxes: (json['boxes'] as List<dynamic>?)
              ?.map((e) => BoxPrice.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      looseItemCategories: (json['looseItemCategories'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      looseItems: (json['looseItems'] as List<dynamic>?)
              ?.map((e) => LooseItemPrice.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      itemIcons: (json['itemIcons'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      vehicles: (json['vehicles'] as List<dynamic>?)
              ?.map((e) => VehiclePrice.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      supplies: (json['supplies'] as List<dynamic>?)
              ?.map((e) => SupplyPrice.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      packingHelper: json['packingHelper'] == null
          ? const PackingHelperPrice()
          : PackingHelperPrice.fromJson(
              json['packingHelper'] as Map<String, dynamic>),
      measuredItem: json['measuredItem'] == null
          ? const MeasuredItemPrice()
          : MeasuredItemPrice.fromJson(
              json['measuredItem'] as Map<String, dynamic>),
      updatedAt: const NullableTimestampConverter().fromJson(json['updatedAt']),
      updatedBy: json['updatedBy'] as String?,
    );

Map<String, dynamic> _$$PriceCatalogImplToJson(_$PriceCatalogImpl instance) =>
    <String, dynamic>{
      'boxes': instance.boxes.map((e) => e.toJson()).toList(),
      'looseItemCategories': instance.looseItemCategories,
      'looseItems': instance.looseItems.map((e) => e.toJson()).toList(),
      'itemIcons': instance.itemIcons,
      'vehicles': instance.vehicles.map((e) => e.toJson()).toList(),
      'supplies': instance.supplies.map((e) => e.toJson()).toList(),
      'packingHelper': instance.packingHelper.toJson(),
      'measuredItem': instance.measuredItem.toJson(),
      'updatedAt':
          const NullableTimestampConverter().toJson(instance.updatedAt),
      'updatedBy': instance.updatedBy,
    };
