import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/constants/pricing.dart';
import 'package:strong_box/core/enums/app_enums.dart';
import 'package:strong_box/core/models/storage_unit.dart';
import 'package:strong_box/features/admin/providers/pricing_providers.dart';

/// Guards the default price list: fails if `price_list.g.dart` drifted from
/// `packages/pricing/pricing.json` (run `node packages/pricing/build.mjs`) —
/// the same defaults the website falls back to — and pins the billing
/// arithmetic and the admin editor's validation.
void main() {
  final json = jsonDecode(
    File('../packages/pricing/pricing.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  List<Map<String, dynamic>> list(String key) =>
      (json[key] as List).cast<Map<String, dynamic>>();

  const defaults = PriceList.catalog;

  test('generated price list matches pricing.json', () {
    // pricing.json holds sizes; every price is its volume × the rate.
    final rate = defaults.measuredItem;
    expect(
      defaults.boxes.map((b) => (b.id, b.litres, b.monthlyZar)),
      list('boxes').map((b) => (
        b['id'],
        b['litres'],
        rate.boxMonthly(b['litres'] as int),
      )),
    );
    expect(
      defaults.looseItems.map(
          (i) => (i.id, i.lengthCm, i.widthCm, i.heightCm, i.monthlyZar)),
      list('looseItems').map((i) => (
        i['id'],
        i['lengthCm'],
        i['widthCm'],
        i['heightCm'],
        rate.monthlyForSize(
            i['lengthCm'] as int, i['widthCm'] as int, i['heightCm'] as int),
      )),
    );
    // What the price list holds is exactly what repricing gives.
    expect(defaults.repriced(), defaults);
    expect(
      defaults.vehicles.map((v) => (v.id, v.onceOffZar)),
      list('vehicles').map((v) => (v['id'], v['price'])),
    );
    expect(
      defaults.supplies.map((s) => (s.id, s.onceOffZar)),
      list('supplies').map((s) => (s['id'], s['price'])),
    );
    final helper = json['packingHelper'] as Map<String, dynamic>;
    expect(defaults.packingHelper.hourlyZar, helper['price']);
    expect(defaults.packingHelper.minHours, helper['minHours']);
    final measured = json['measuredItem'] as Map<String, dynamic>;
    expect(defaults.measuredItem.perM3Zar, measured['price']);
    expect(measured.containsKey('minMonthly'), isFalse);
  });

  test('storage is priced by volume at R185 per m³, no minimum', () {
    expect(defaults.measuredItem.perM3Zar, 185);
    int price(String id) => defaults.monthlyFor(id)!;
    expect(price('queen-bed'), 317); // 188 × 152 × 60 cm = 1.71 m³
    expect(price('king-bed'), 382); // 2.06 m³
    expect(price('single-bed'), 193); // 1.04 m³
    expect(price('small'), 9); // 45 L
    expect(price('xl'), 30); // 160 L
    expect(price('mirror'), 15); // 0.08 m³ — no minimum

    // A new rate reprices every sized box and item.
    final dearer = defaults
        .copyWith(measuredItem: defaults.measuredItem.copyWith(perM3Zar: 200))
        .repriced();
    expect(dearer.monthlyFor('queen-bed'), 342);
    expect(dearer.monthlyFor('small'), 9);
    // An entry with no size (a list published before volume pricing)
    // keeps its price until it gets one.
    final legacy = defaults.copyWith(looseItems: [
      const LooseItemPrice(
          id: 'piano', name: 'Piano', category: 'Other', monthlyZar: 400),
    ]).repriced();
    expect(legacy.monthlyFor('piano'), 400);
  });

  test('a list published before sizes gets the default sizes', () {
    final legacy = defaults.copyWith(
      boxes: [defaults.boxes.first.copyWith(litres: 0, monthlyZar: 195)],
      looseItems: [
        defaults.looseItem('queen-bed')!.copyWith(
            lengthCm: 0, widthCm: 0, heightCm: 0, monthlyZar: 195),
        const LooseItemPrice(
            id: 'piano', name: 'Piano', category: 'Other', monthlyZar: 400),
      ],
    );
    expect(hasUnsizedPrices(legacy), isTrue);
    final sized = withDefaultSizes(legacy).repriced();
    expect(sized.monthlyFor('small'), 9);
    expect(sized.monthlyFor('queen-bed'), 317);
    expect(sized.monthlyFor('piano'), 400); // no default size: unchanged
    expect(hasUnsizedPrices(sized), isTrue);
  });

  test('pickup transport covers the collection and the return delivery', () {
    // One number for the app, the booking function and the website.
    final functions = jsonDecode(
      File('../functions/src/default-rates.g.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(PriceList.pickupTransportTrips, json['pickupTransportTrips']);
    expect(functions['pickupTransportTrips'], json['pickupTransportTrips']);
    expect(PriceList.pickupTransportTrips, 2);

    final van = defaults.vehicles.firstWhere((v) => v.id == 'small-van');
    expect(van.tripZar, van.onceOffZar);
    expect(van.transportZar, van.tripZar * 2);
    // "From R… a trip": shown per trip, never the two-trip total.
    expect(defaults.pickupFrom,
        defaults.activeVehicles.map((v) => v.tripZar).reduce(
            (a, b) => a < b ? a : b));
  });

  test('there are no term or prepay discounts in the price list', () {
    expect(json.containsKey('prepayTiers'), isFalse);
  });

  test('box and loose-item ids never collide', () {
    final ids = [
      ...defaults.boxes.map((b) => b.id),
      ...defaults.looseItems.map((i) => i.id),
    ];
    expect(ids.toSet().length, ids.length);
  });

  StorageUnit unit(StorageStatus status, {String? key, int rate = 0}) =>
      StorageUnit(
        id: 'u',
        tenantId: 't',
        clientId: 'c',
        status: status,
        priceKey: key,
        monthlyRateZar: rate,
      );

  group('StorageBill', () {
    test('bills only units we hold or are moving', () {
      final bill = StorageBill.fromUnits([
        unit(StorageStatus.inStorage, key: 'small', rate: 195),
        unit(StorageStatus.inTransit, key: 'medium', rate: 295),
        unit(StorageStatus.pendingDelivery, key: 'bicycle', rate: 110),
        unit(StorageStatus.pendingPickup, key: 'xl', rate: 595),
        unit(StorageStatus.delivered, key: 'xl', rate: 595),
        unit(StorageStatus.archived, key: 'xl', rate: 595),
      ], defaults);
      expect(bill.billableUnits, hasLength(3));
      expect(bill.monthlyZar, 195 + 295 + 110);
    });

    test('keeps the recorded rate over today\'s list price', () {
      final bill = StorageBill.fromUnits(
          [unit(StorageStatus.inStorage, key: 'small', rate: 150)], defaults);
      expect(bill.monthlyZar, 150);
    });

    test('falls back to the list price, and flags units with no size', () {
      final bill = StorageBill.fromUnits([
        unit(StorageStatus.inStorage, key: 'large'),
        unit(StorageStatus.inStorage),
      ], defaults);
      expect(bill.monthlyZar, defaults.monthlyFor('large'));
      expect(bill.unpricedUnits, 1);
    });
  });

  test('the Firestore document shape round-trips through the model', () {
    final json = defaults.toJson();
    expect((json['boxes'] as List).first, containsPair('price', 9));
    expect((json['boxes'] as List).first, containsPair('litres', 45));
    expect(PriceCatalog.fromJson(json), defaults);
  });

  test('every default loose item uses a bundled icon', () {
    for (final item in defaults.looseItems) {
      expect(defaults.itemIcons, contains(item.icon), reason: item.id);
    }
  });

  group('admin price editor', () {
    test('the defaults pass validation', () {
      expect(validatePriceCatalog(defaults), isEmpty);
    });

    test('rejects a zero price and a clashing id', () {
      final broken = defaults.copyWith(boxes: [
        defaults.boxes.first.copyWith(monthlyZar: 0),
        defaults.boxes[1].copyWith(id: 'bicycle'),
      ]);
      final problems = validatePriceCatalog(broken);
      expect(problems, contains(startsWith('Small Box (45L) needs a price')));
      expect(problems, contains('Two boxes or items share an id.'));
    });

    test('needs something on sale', () {
      final retired = defaults.copyWith(boxes: [
        for (final b in defaults.boxes) b.copyWith(active: false),
      ]);
      expect(validatePriceCatalog(retired),
          contains('Keep at least one box size on sale.'));
      expect(retired.boxFrom, 0);
      expect(retired.labelFor('small'), 'Small Box (45L)');
    });

    test('ids come from the name and never collide', () {
      expect(priceIdFor('Bunk Bed!', {}), 'bunk-bed');
      expect(priceIdFor('Desk', {'desk', 'desk-2'}), 'desk-3');
    });
  });
}
