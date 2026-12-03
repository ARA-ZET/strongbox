const test = require("node:test");
const assert = require("node:assert/strict");
const {
  planNotices,
  summarise,
  listRate,
  renewalOnOrAfter,
  effectiveFrom,
  noticeReference,
} = require("../src/repricing");
const { sastDayStart } = require("../src/billing");

// 10:00 SAST on Wed 2 Dec 2026: an admin sends the notice. Thirty days on
// is 1 Jan 2027.
const NOW = new Date("2026-12-02T08:00:00Z");
const day = (iso) => sastDayStart(new Date(`${iso}T10:00:00Z`));
const iso = (date) => new Date(date.getTime() + 2 * 3600e3)
    .toISOString().slice(0, 10); // the SAST calendar date

const CATALOG = {
  boxes: [{ id: "medium", monthlyZar: 220 }, { id: "small", monthlyZar: 90 }],
  looseItems: [{ id: "desk", monthlyZar: 150 }],
  measuredItem: { perM3Zar: 200, active: true },
};

function unit(id, fields) {
  return { id, clientId: "c1", qrCodeId: `SBX-000${id}-A1`, label: `Box ${id}`,
    status: "inStorage", isDeleted: false, priceKey: "medium",
    monthlyRateZar: 195, billingStart: day("2026-10-14"),
    billedThrough: day("2026-12-14"), ...fields };
}

test("the list prices a unit by its key, or by its size", () => {
  assert.equal(listRate(unit("1"), CATALOG), 220);
  assert.equal(listRate(unit("1", { priceKey: "desk" }), CATALOG), 150);
  // 0.5 m³ at R200/m³.
  assert.equal(listRate(unit("1", { priceKey: "measured", volumeM3: 0.5 }),
      CATALOG), 100);
  assert.equal(listRate(unit("1", { priceKey: "measured" }), CATALOG), null);
  assert.equal(listRate(unit("1", { priceKey: "retired" }), CATALOG), null);
});

test("renewals run monthly from the day the cycle began", () => {
  const u = unit("1");
  assert.equal(iso(renewalOnOrAfter(u, day("2026-12-02"))), "2026-12-14");
  assert.equal(iso(renewalOnOrAfter(u, day("2026-12-15"))), "2027-01-14");
  // A cycle that began on the 31st comes back to the 31st after February.
  const late = unit("1", { billingStart: day("2026-10-31"),
    billedThrough: day("2026-12-31") });
  assert.equal(iso(renewalOnOrAfter(late, day("2027-02-01"))), "2027-02-28");
  assert.equal(iso(renewalOnOrAfter(late, day("2027-03-01"))), "2027-03-31");
  assert.equal(renewalOnOrAfter(unit("1", { billedThrough: null }), NOW),
      null);
});

test("a higher price starts at the first payment at least 30 days away", () => {
  // Next payment 14 Dec is too soon: 14 Jan.
  assert.equal(iso(effectiveFrom(unit("1"), 220, NOW)), "2027-01-14");
  // A payment exactly 30 days away counts.
  const first = unit("1", { billingStart: day("2026-11-01"),
    billedThrough: day("2027-01-01") });
  assert.equal(iso(effectiveFrom(first, 220, NOW)), "2027-01-01");
  // A lower price starts at the next payment.
  assert.equal(iso(effectiveFrom(unit("1"), 150, NOW)), "2026-12-14");
});

test("a notice covers stored, billed units whose list price differs", () => {
  const plans = planNotices([
    unit("1"), // 195 → 220
    unit("2", { priceKey: "small" }), // 195 → 90
    unit("3", { monthlyRateZar: 220 }), // already on the list price
    unit("4", { status: "pendingPickup" }), // not stored yet
    unit("5", { status: "delivered" }),
    unit("6", { billedThrough: null }), // not billed yet
    unit("7", { monthlyRateZar: 0 }), // no recorded rate
    unit("8", { isDeleted: true }),
    unit("9", { clientId: "c2", status: "pendingDelivery" }),
  ], CATALOG, NOW);

  assert.deepEqual([...plans.keys()], ["c1", "c2"]);
  const lines = plans.get("c1").lines;
  assert.deepEqual(lines.map((l) => [l.unitId, l.oldRateZar, l.newRateZar,
    iso(l.effectiveFrom)]), [
    ["1", 195, 220, "2027-01-14"],
    ["2", 195, 90, "2026-12-14"],
  ]);
  assert.equal(plans.get("c2").lines[0].unitId, "9");
});

test("a change already announced isn't announced again; a reversed one is withdrawn", () => {
  const pending = { rateZar: 220, effectiveFrom: day("2027-01-14") };
  const same = planNotices([unit("1", { rateChange: pending })], CATALOG, NOW);
  assert.equal(same.size, 0);

  // The list went back to R195 before the R220 started.
  const back = { ...CATALOG, boxes: [{ id: "medium", monthlyZar: 195 }] };
  const [line] = planNotices([unit("1", { rateChange: pending })], back, NOW)
      .get("c1").lines;
  assert.equal(line.withdrawn, true);
  assert.equal(line.effectiveFrom, null);
  assert.equal(line.announcedRateZar, 220);

  // Raised again to R250: a new notice, from the payment 30 days away.
  const higher = { ...CATALOG, boxes: [{ id: "medium", monthlyZar: 250 }] };
  const [again] = planNotices([unit("1", { rateChange: pending })], higher,
      NOW).get("c1").lines;
  assert.deepEqual([again.oldRateZar, again.newRateZar,
    iso(again.effectiveFrom)], [195, 250, "2027-01-14"]);
});

test("a notice sums the monthly prices and says which way they go", () => {
  const plan = (units) => summarise(planNotices(units, CATALOG, NOW).get("c1"));
  const up = plan([unit("1"), unit("2", { priceKey: "desk",
    billedThrough: day("2026-12-20"), billingStart: day("2026-11-20") })]);
  assert.equal(up.direction, "mixed"); // 195 → 220 and 195 → 150
  assert.equal(up.currentMonthlyZar, 390);
  assert.equal(up.newMonthlyZar, 370);
  assert.equal(iso(up.effectiveFrom), "2026-12-20");

  assert.equal(plan([unit("1")]).direction, "increase");
  assert.equal(plan([unit("1", { priceKey: "small" })]).direction,
      "decrease");
  const back = summarise(planNotices([unit("1", {
    rateChange: { rateZar: 220, effectiveFrom: day("2027-01-14") },
    priceKey: "medium", monthlyRateZar: 220 + 5 })],
  { ...CATALOG, boxes: [{ id: "medium", monthlyZar: 225 }] }, NOW)
      .get("c1"));
  assert.equal(back.direction, "withdrawn");
  assert.equal(back.effectiveFrom, null);
});

test("notice references carry the day and the account number", () => {
  assert.match(noticeReference("abc123xyz", "notice-1", NOW),
      /^PN-20261202-C11PBY-[0-9A-Z]{2}$/);
});
