import 'package:flutter_test/flutter_test.dart';
import 'package:strong_box/core/constants/price_list.g.dart';
import 'package:strong_box/core/models/quote.dart';

void main() {
  test('supplies and helper hours travel in the website URL form', () {
    final draft = QuoteDraft.fromQuery({
      'boxes': 'small:2',
      'supplies': 'bubble-wrap:3,tape:1',
      'helper': '3',
    });
    expect(draft.supplies, {'bubble-wrap': 3, 'tape': 1});
    expect(draft.helperHours, 3);
    expect(QuoteDraft.fromQuery(draft.toQuery()), draft);
    expect(QuoteDraft.inQuery({'helper': '2'}), isTrue);
  });

  test('once-off totals add transport, supplies and packing help', () {
    const catalog = PriceList.catalog;
    final draft = const QuoteDraft(boxes: {'small': 1}, vehicleId: 'small-van')
        .withSupply('bubble-wrap', 2)
        .withHelperHours(2);
    final totals = QuoteTotals(draft, catalog);
    // Supplies never touch the monthly bill: just the 45 L box, R9.
    expect(totals.monthlyZar, catalog.monthlyFor('small'));
    expect(totals.suppliesZar, 2 * 50);
    expect(totals.helperZar, 2 * catalog.packingHelper.hourlyZar);
    // Transport: the R250 van for the collection and the return delivery.
    expect(totals.pickupZar, 250 * 2);
    expect(totals.onceOffZar, 250 * 2 + 100 + 500);
    expect(QuoteTotals(draft.withHelperHours(1), catalog).helperTooShort,
        isTrue);
  });

  test("the client's own items travel in the URL form", () {
    final draft = QuoteDraft.fromQuery({
      'loose': 'queen-bed:1',
      'custom': 'Piano:150x60x130,Garden: chair:60x60x90:2,Bad:0x1x1,'
          'Huge:501x1x1,Nonsense',
    });
    // Names with a colon lose it; bad sizes are dropped.
    expect(draft.custom, const [
      CustomItem(label: 'Piano', lengthCm: 150, widthCm: 60, heightCm: 130),
    ]);
    expect(QuoteDraft.inQuery({'custom': 'Piano:150x60x130'}), isTrue);

    final two = draft.withCustom(const CustomItem(
        label: 'Garden, chair', lengthCm: 60, widthCm: 60, heightCm: 90,
        quantity: 2));
    expect(two.toQuery()['custom'],
        'Piano:150x60x130,Garden chair:60x60x90:2');
    expect(QuoteDraft.fromQuery(two.toQuery()).custom,
        [two.custom.first, two.custom.last.copyWith(label: 'Garden chair')]);
    expect(two.itemCount, 1 + 1 + 2);
    expect(two.withoutCustom(0).custom.single.label, 'Garden, chair');
  });

  test("own items are priced by volume, like the booking function", () {
    const catalog = PriceList.catalog;
    final totals = QuoteTotals(
      const QuoteDraft(custom: [
        CustomItem(label: 'Piano', lengthCm: 150, widthCm: 60, heightCm: 130),
        CustomItem(
            label: 'Chair', lengthCm: 60, widthCm: 60, heightCm: 90,
            quantity: 2),
      ]),
      catalog,
    );
    // 1.17 m³ → R217; 0.32 m³ → R60 each (functions/test/booking.test.js).
    expect(totals.customLines.map((l) => (l.name, l.quantity, l.unitZar)),
        [('Piano', 1, 217), ('Chair', 2, 60)]);
    expect(totals.monthlyZar, 217 + 2 * 60);
    expect(totals.itemCount, 3);

    // Switched off: own items aren't priced (the server would refuse them).
    final off = catalog.copyWith(
        measuredItem: catalog.measuredItem.copyWith(active: false));
    const piano = QuoteDraft(custom: [
      CustomItem(label: 'Piano', lengthCm: 150, widthCm: 60, heightCm: 130),
    ]);
    expect(QuoteTotals(piano, off).customLines, isEmpty);
  });
}
