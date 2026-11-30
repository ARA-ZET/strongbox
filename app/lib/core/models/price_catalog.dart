// ignore_for_file: invalid_annotation_target
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '../constants/price_list.g.dart';
import '../utils/timestamp_converter.dart';

part 'price_catalog.freezed.dart';
part 'price_catalog.g.dart';

/// A storage box size, charged per box per month by its volume: [litres]
/// / 1000 × [MeasuredItemPrice.perM3Zar] ([PriceCatalog.repriced]).
///
/// JSON keys (`desc`, `price`) match packages/pricing/pricing.json and the
/// Firestore `priceLists` document, which the website reads too.
@freezed
class BoxPrice with _$BoxPrice {
  const BoxPrice._();

  const factory BoxPrice({
    required String id,
    required String label,
    @JsonKey(name: 'desc') @Default('') String description,

    /// What the box holds. 0 on lists published before volume pricing.
    @Default(0) int litres,

    /// Worked out from [litres] whenever the list is saved, and stored so
    /// the website and the functions read it as is.
    @JsonKey(name: 'price') required int monthlyZar,

    /// False once retired: hidden from the website and from new units, but
    /// still names the units already stored under it.
    @Default(true) bool active,
  }) = _BoxPrice;

  factory BoxPrice.fromJson(Map<String, dynamic> json) =>
      _$BoxPriceFromJson(json);

  bool get hasSize => litres > 0;
}

/// A loose (unboxed) item at a standard size, charged per item per month by
/// its volume × [MeasuredItemPrice.perM3Zar] ([PriceCatalog.repriced]).
@freezed
class LooseItemPrice with _$LooseItemPrice {
  const LooseItemPrice._();

  const factory LooseItemPrice({
    required String id,
    required String name,
    required String category,

    /// Material Symbols name used by the website — one of
    /// [PriceCatalog.itemIcons].
    @Default('inventory_2') String icon,

    /// Standard size in cm. 0 on lists published before volume pricing.
    @Default(0) int lengthCm,
    @Default(0) int widthCm,
    @Default(0) int heightCm,

    /// Worked out from the size whenever the list is saved, and stored so
    /// the website and the functions read it as is.
    @JsonKey(name: 'price') required int monthlyZar,
    @Default(true) bool active,
  }) = _LooseItemPrice;

  factory LooseItemPrice.fromJson(Map<String, dynamic> json) =>
      _$LooseItemPriceFromJson(json);

  bool get hasSize => lengthCm > 0 && widthCm > 0 && heightCm > 0;

  double get volumeM3 =>
      MeasuredItemPrice.volumeM3(lengthCm, widthCm, heightCm);

  /// "188 × 152 × 60 cm", or '' with no size.
  String get sizeLabel =>
      hasSize ? '$lengthCm × $widthCm × $heightCm cm' : '';
}

/// A pickup vehicle. [VehiclePrice.onceOffZar] is the price per trip admins
/// set — shown everywhere as [VehicleTransport.tripZar] ("R650/trip"). A
/// pickup charges [VehicleTransport.transportZar]: the collection and the
/// client's return delivery, both paid at collection, listed as separate
/// lines.
@freezed
class VehiclePrice with _$VehiclePrice {
  const factory VehiclePrice({
    required String id,
    required String label,
    @JsonKey(name: 'desc') @Default('') String description,
    @Default(0.0) double capacityM3,
    @JsonKey(name: 'price') required int onceOffZar,
    @Default(false) bool recommended,

    /// Material Symbols name the website's calculator shows.
    @Default('local_shipping') String icon,
    @Default(true) bool active,
  }) = _VehiclePrice;

  factory VehiclePrice.fromJson(Map<String, dynamic> json) =>
      _$VehiclePriceFromJson(json);
}

/// A packing supply (wrapping, paper, tape), charged once per unit sold.
/// Delivered before the pickup (supply drop-off) or brought on the day.
@freezed
class SupplyPrice with _$SupplyPrice {
  const factory SupplyPrice({
    required String id,
    required String label,
    @JsonKey(name: 'desc') @Default('') String description,
    @JsonKey(name: 'price') required int onceOffZar,
    @Default(true) bool active,
  }) = _SupplyPrice;

  factory SupplyPrice.fromJson(Map<String, dynamic> json) =>
      _$SupplyPriceFromJson(json);
}

/// A professional packer on pickup day, charged per hour with a minimum.
@freezed
class PackingHelperPrice with _$PackingHelperPrice {
  const factory PackingHelperPrice({
    @Default('Packing helper') String label,
    @JsonKey(name: 'desc') @Default('') String description,
    @JsonKey(name: 'price') @Default(0) int hourlyZar,
    @Default(2) int minHours,
    @Default(true) bool active,
  }) = _PackingHelperPrice;

  factory PackingHelperPrice.fromJson(Map<String, dynamic> json) =>
      _$PackingHelperPriceFromJson(json);
}

/// The storage rate: Rand per cubic metre per month. Every box, listed item
/// and the client's own items (by the size they give, checked by the
/// driver at pickup) cost their volume × [perM3Zar], rounded up to the
/// Rand, with no minimum. Mirrors functions/src/volume.js, which does the
/// pricing for bookings; this is for previews. [active] says whether
/// clients may add their own items.
@freezed
class MeasuredItemPrice with _$MeasuredItemPrice {
  const MeasuredItemPrice._();

  const factory MeasuredItemPrice({
    @Default('Your own item (by size)') String label,
    @JsonKey(name: 'desc') @Default('') String description,
    @JsonKey(name: 'price') @Default(0) int perM3Zar,
    @Default(true) bool active,
  }) = _MeasuredItemPrice;

  factory MeasuredItemPrice.fromJson(Map<String, dynamic> json) =>
      _$MeasuredItemPriceFromJson(json);

  /// Volume in m³ (2 decimals, at least 0.01) of [lengthCm] × [widthCm] ×
  /// [heightCm].
  static double volumeM3(int lengthCm, int widthCm, int heightCm) {
    final hundredths = (lengthCm * widthCm * heightCm / 10000).round();
    return (hundredths < 1 ? 1 : hundredths) / 100;
  }

  /// Monthly price of an item of [volume] m³, rounded up to the Rand.
  int monthlyFor(double volume) {
    final byVolume = (volume * perM3Zar - 1e-9).ceil();
    return byVolume < 0 ? 0 : byVolume;
  }

  /// Monthly price of an item measuring [lengthCm] × [widthCm] ×
  /// [heightCm].
  int monthlyForSize(int lengthCm, int widthCm, int heightCm) =>
      monthlyFor(volumeM3(lengthCm, widthCm, heightCm));

  /// Monthly price of a box holding [litres] (exact, not rounded to a
  /// hundredth of a m³).
  int boxMonthly(int litres) => monthlyFor(litres / 1000);
}

/// The live price list — `priceLists/{tenantId}`, edited by admins and read
/// by the app and the website. Until an admin first saves, everyone uses
/// the defaults in packages/pricing/pricing.json (`PriceList.catalog`).
@freezed
class PriceCatalog with _$PriceCatalog {
  const PriceCatalog._();

  const factory PriceCatalog({
    @Default([]) List<BoxPrice> boxes,
    @Default([]) List<String> looseItemCategories,
    @Default([]) List<LooseItemPrice> looseItems,
    @Default([]) List<String> itemIcons,
    @Default([]) List<VehiclePrice> vehicles,
    @Default([]) List<SupplyPrice> supplies,
    @Default(PackingHelperPrice()) PackingHelperPrice packingHelper,
    @Default(MeasuredItemPrice()) MeasuredItemPrice measuredItem,
    @NullableTimestampConverter() DateTime? updatedAt,
    String? updatedBy,
  }) = _PriceCatalog;

  factory PriceCatalog.fromJson(Map<String, dynamic> json) =>
      _$PriceCatalogFromJson(json);

  factory PriceCatalog.fromFirestore(DocumentSnapshot doc) =>
      PriceCatalog.fromJson(doc.data()! as Map<String, dynamic>);

  /// Box size for [key], retired or not; null when [key] is not a box.
  BoxPrice? box(String? key) {
    for (final box in boxes) {
      if (box.id == key) return box;
    }
    return null;
  }

  /// Loose item for [key], retired or not; null when it is not one.
  LooseItemPrice? looseItem(String? key) {
    for (final item in looseItems) {
      if (item.id == key) return item;
    }
    return null;
  }

  /// Current list price per month for a box or loose-item [key].
  int? monthlyFor(String? key) =>
      box(key)?.monthlyZar ?? looseItem(key)?.monthlyZar;

  /// Display name for a box or loose-item [key].
  String? labelFor(String? key) => box(key)?.label ?? looseItem(key)?.name;

  List<BoxPrice> get activeBoxes => boxes.where((b) => b.active).toList();
  List<LooseItemPrice> get activeLooseItems =>
      looseItems.where((i) => i.active).toList();
  List<VehiclePrice> get activeVehicles =>
      vehicles.where((v) => v.active).toList();
  List<SupplyPrice> get activeSupplies =>
      supplies.where((s) => s.active).toList();

  /// Supply for [id], retired or not.
  SupplyPrice? supply(String? id) {
    for (final s in supplies) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Whether an item that is not on the list can be added by its size.
  bool get offersMeasured => measuredItem.active && measuredItem.perM3Zar > 0;

  /// Every sized box and loose item priced from [measuredItem]'s rate —
  /// what an admin publishes. Entries with no size yet (lists published
  /// before volume pricing) keep their price.
  PriceCatalog repriced() {
    final rate = measuredItem;
    if (rate.perM3Zar <= 0) return this;
    return copyWith(
      boxes: [
        for (final b in boxes)
          b.hasSize ? b.copyWith(monthlyZar: rate.boxMonthly(b.litres)) : b,
      ],
      looseItems: [
        for (final i in looseItems)
          i.hasSize
              ? i.copyWith(monthlyZar: rate.monthlyFor(i.volumeM3))
              : i,
      ],
    );
  }

  /// Whether a packing helper can be booked.
  bool get offersHelper => packingHelper.active && packingHelper.hourlyZar > 0;

  int get boxFrom => _min(activeBoxes.map((b) => b.monthlyZar));
  int get looseItemFrom => _min(activeLooseItems.map((i) => i.monthlyZar));
  /// Cheapest vehicle, per trip.
  int get pickupFrom => _min(activeVehicles.map((v) => v.tripZar));

  static int _min(Iterable<int> prices) =>
      prices.isEmpty ? 0 : prices.reduce((a, b) => a < b ? a : b);
}

/// What a pickup charges for transport.
extension VehicleTransport on VehiclePrice {
  /// The price of one trip — what admins enter and what clients see.
  int get tripZar => onceOffZar;

  /// The collection to the facility and the return delivery later, both
  /// charged when the pickup is booked: the one-way price ×
  /// [PriceList.pickupTransportTrips]. Deliveries charge no transport.
  /// Mirrors `transportZar()` in functions/src/booking.js.
  int get transportZar => onceOffZar * PriceList.pickupTransportTrips;
}
