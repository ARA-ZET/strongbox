import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/app_enums.dart';
import '../utils/timestamp_converter.dart';

part 'storage_unit.freezed.dart';
part 'storage_unit.g.dart';

/// A physical container in the storage system (doc 03) — was `BoxModel`.
@freezed
class StorageUnit with _$StorageUnit {
  const factory StorageUnit({
    required String id,
    required String tenantId,
    required String clientId,
    @Default('') String qrCodeId,
    String? parentId,
    @Default(UnitType.closed) UnitType type,

    /// Box size or loose-item id from the shared price list
    /// (packages/pricing/pricing.json), e.g. `medium` or `dining-table`.
    String? priceKey,

    /// Monthly rate in Rand recorded when the unit was registered, so a
    /// later price-list change never re-prices goods already in storage.
    /// 0 when the unit predates pricing — see [StorageBill].
    @Default(0) int monthlyRateZar,
    @Default('') String label,
    String? description,
    @Default(StorageStatus.pendingPickup) StorageStatus status,
    @Default([]) List<String> photoIds,
    @Default([]) List<String> tags,
    String? category,
    double? weight,
    String? jobId,
    /// Bay / shelf at the facility, recorded when scanned in.
    String? warehouseLocationId,

    /// Condition the driver recorded at collection.
    UnitCondition? condition,

    /// Added by the driver at the door: it has a code but no printed label
    /// until the facility prints one, so it's photographed without a scan.
    @Default(false) bool labelPending,

    /// Size in cm (`length`, `width`, `height`) of an item priced by its
    /// volume — the client's own items and anything measured at the door.
    Map<String, int>? dimensionsCm,
    double? volumeM3,
    @NullableTimestampConverter() DateTime? receivedAt,
    @Default(false) bool isDeleted,
    @NullableTimestampConverter() DateTime? deletedAt,
    @NullableTimestampConverter() DateTime? createdAt,
    @NullableTimestampConverter() DateTime? updatedAt,
  }) = _StorageUnit;

  factory StorageUnit.fromJson(Map<String, dynamic> json) =>
      _$StorageUnitFromJson(json);

  factory StorageUnit.fromFirestore(DocumentSnapshot doc) =>
      StorageUnit.fromJson(
          {...doc.data()! as Map<String, dynamic>, 'id': doc.id});
}

extension StorageUnitLabelX on StorageUnit {
  /// Booked from a quote and not labelled yet — the driver links a QR
  /// label at collection.
  bool get isLabelled => qrCodeId.isNotEmpty;

  /// The QR code, or a placeholder until it has one.
  String get displayCode => isLabelled ? qrCodeId : 'Not labelled yet';

  /// Length, width and height in cm when it was priced by size, else null.
  (int, int, int)? get sides {
    final d = dimensionsCm;
    final l = d?['length'], w = d?['width'], h = d?['height'];
    if (l == null || w == null || h == null) return null;
    return (l, w, h);
  }

  /// "150 × 60 × 130 cm", or '' when it wasn't priced by size.
  String get sizeLabel {
    final s = sides;
    return s == null ? '' : '${s.$1} × ${s.$2} × ${s.$3} cm';
  }
}
