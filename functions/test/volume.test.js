const test = require("node:test");
const assert = require("node:assert/strict");
const { volumeM3, monthlyFor, measuredPrice, baseLabel } =
  require("../src/volume");
const rates = require("../src/default-rates.g.json");
const pricing = require("../../packages/pricing/pricing.json");

test("volume is to 2 decimals of a m³, never below 0.01", () => {
  assert.equal(volumeM3(188, 152, 60), 1.71);
  assert.equal(volumeM3(180, 90, 75), 1.22); // 1.215 rounds up
  assert.equal(volumeM3(1, 1, 1), 0.01);
});

test("price is volume × rate, rounded up to the Rand, no minimum", () => {
  assert.equal(monthlyFor(1.71, 185), 317); // 316.35
  assert.equal(monthlyFor(1.08, 185), 200); // 199.8
  assert.equal(monthlyFor(1.1, 185), 204); // 203.5 (float noise ignored)
  assert.equal(monthlyFor(0.045, 185), 9); // a 45 L box
  assert.equal(monthlyFor(0.01, 185), 2);
  assert.equal(monthlyFor(1, 0), 0);
  assert.deepEqual(measuredPrice(150, 60, 130, { perM3Zar: 185 }),
      { volumeM3: 1.17, monthlyZar: 217 });
});

test("the generated defaults are the same sum (packages/pricing)", () => {
  const rate = pricing.measuredItem.price;
  for (const box of pricing.boxes) {
    assert.equal(rates.monthlyZar[box.id], monthlyFor(box.litres / 1000, rate),
        box.id);
  }
  for (const item of pricing.looseItems) {
    assert.equal(rates.monthlyZar[item.id],
        monthlyFor(volumeM3(item.lengthCm, item.widthCm, item.heightCm), rate),
        item.id);
  }
});

test("a sized label loses its volume when measured again", () => {
  assert.equal(baseLabel({ label: "Piano (1.17 m³)" }), "Piano");
  assert.equal(baseLabel({ label: "Queen Bed" }), "Queen Bed");
  assert.equal(baseLabel({}), "Item");
});
