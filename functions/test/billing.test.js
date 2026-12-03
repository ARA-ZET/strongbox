const test = require("node:test");
const assert = require("node:assert/strict");
const {
  billingPeriod,
  sastDayStart,
  addMonths,
  nextPeriod,
  rateChangeFor,
  dueUnits,
  ratesFrom,
  buildInvoice,
  onceOffCharges,
  billingStatusFor,
  invoiceId,
  invoiceReference,
  formatZar,
} = require("../src/billing");
const defaults = require("../src/default-rates.g.json").monthlyZar;

const client = { id: "abc123xyz", tenantId: "strongbox-default" };
// 10:00 SAST on 14 December 2026 — a client signs for their pickup.
const NOW = new Date("2026-12-14T08:00:00Z");
const day = (iso) => sastDayStart(new Date(`${iso}T10:00:00Z`));
const iso = (date) => new Date(date.getTime() + 2 * 3600e3)
    .toISOString().slice(0, 10); // the SAST calendar date

function unit(id, fields) {
  return { id, qrCodeId: `SBX-000${id}-A1`, label: "", isDeleted: false,
    status: "inStorage", monthlyRateZar: 0, ...fields };
}

test("billing period is the SAST calendar month", () => {
  const period = billingPeriod(new Date("2026-11-01T04:00:00Z"));
  assert.equal(period.key, "2026-11");
  assert.equal(period.label, "November 2026");
  assert.equal(period.start.toISOString(), "2026-10-31T22:00:00.000Z");
  assert.equal(period.end.toISOString(), "2026-11-30T22:00:00.000Z");
  // 23:30 UTC on 31 Oct is already 1 Nov in Johannesburg.
  assert.equal(billingPeriod(new Date("2026-10-31T23:30:00Z")).key, "2026-11");
});

test("rates come from the published list, else the generated defaults", () => {
  assert.deepEqual(ratesFrom(undefined), defaults);
  // The shape the app writes to priceLists/{tenantId} (PriceCatalog JSON).
  const rates = ratesFrom({
    boxes: [{ id: "small", label: "Small", desc: "", price: 210 }],
    looseItems: [{ id: "desk", name: "Desk", category: "Office", price: 120 }],
  });
  assert.deepEqual(rates, { small: 210, desk: 120 });
});

test("a month runs to the same day next month, or the month's last day",
    () => {
      assert.equal(iso(addMonths(day("2026-12-14"), 1)), "2027-01-14");
      assert.equal(iso(addMonths(day("2027-01-31"), 1)), "2027-02-28");
      assert.equal(iso(addMonths(day("2027-01-31"), 2)), "2027-03-31");
      assert.equal(iso(addMonths(day("2026-12-31"), 2)), "2027-02-28");
    });

test("a unit's cycle starts the day it is collected", () => {
  const first = nextPeriod({}, NOW);
  assert.equal(iso(first.billingStart), "2026-12-14");
  assert.equal(iso(first.start), "2026-12-14");
  assert.equal(iso(first.end), "2027-01-14");
});

test("renewals follow on from the period already billed", () => {
  const second = nextPeriod({ billingStart: day("2026-12-14"),
    billedThrough: day("2027-01-14") }, new Date("2027-01-14T04:00:00Z"));
  assert.equal(iso(second.start), "2027-01-14");
  assert.equal(iso(second.end), "2027-02-14");
  // A cycle begun on the 31st comes back to the 31st after February.
  const march = nextPeriod({ billingStart: day("2027-01-31"),
    billedThrough: day("2027-02-28") }, new Date("2027-02-28T04:00:00Z"));
  assert.equal(iso(march.start), "2027-02-28");
  assert.equal(iso(march.end), "2027-03-31");
  // A late run bills the period that was missed, not one from today.
  const late = nextPeriod({ billingStart: day("2026-12-14"),
    billedThrough: day("2027-01-14") }, new Date("2027-01-20T04:00:00Z"));
  assert.equal(iso(late.start), "2027-01-14");
});

test("what is signed for is billed; what is only on the truck is not", () => {
  const units = [
    unit("1", { status: "inTransit" }), // scanned and signed for
    unit("2", { status: "inTransit" }), // on another, unsigned pickup
    unit("3", { status: "pendingPickup" }),
    unit("4", { status: "cancelled" }), // marked not collected
    unit("5", { status: "inStorage", isDeleted: true }),
  ];
  assert.deepEqual(dueUnits(units, NOW, ["1", "3", "4"]).map((u) => u.id),
      ["1"]);
  assert.deepEqual(dueUnits(units, NOW).map((u) => u.id), []);
});

test("the daily run renews units whose paid month has run out", () => {
  const paid = (through, fields) => unit("x", { billingStart: day("2026-11-14"),
    billedThrough: day(through), ...fields });
  const now = new Date("2026-12-14T04:00:00Z"); // 06:00 SAST
  assert.equal(dueUnits([paid("2026-12-14")], now).length, 1);
  assert.equal(dueUnits([paid("2026-12-15")], now).length, 0);
  // Still with us while awaiting delivery — billed; gone — not.
  assert.equal(dueUnits(
      [paid("2026-12-14", { status: "pendingDelivery" })], now).length, 1);
  assert.equal(dueUnits(
      [paid("2026-12-14", { status: "delivered" })], now).length, 0);
  // Safety net: in storage but never billed (registered by an admin, or a
  // sign-off whose invoice failed).
  assert.equal(dueUnits([unit("y", { status: "inStorage" })], now).length, 1);
});

test("bills each unit a month at its recorded rate", () => {
  const invoice = buildInvoice(client, [
    unit("1", { monthlyRateZar: 195 }),
    unit("2", { status: "inTransit", monthlyRateZar: 295 }),
  ], {}, NOW, [], "job-1");

  assert.equal(invoice.amount, 195 + 295);
  assert.equal(invoice.unitCount, 2);
  assert.deepEqual(invoice.lines.map((l) => l.unitId), ["1", "2"]);
  assert.equal(iso(invoice.lines[0].periodStart), "2026-12-14");
  assert.equal(iso(invoice.lines[0].periodEnd), "2027-01-14");
  assert.equal(invoice.status, "open");
  assert.equal(invoice.jobId, "job-1");
  // The client's account number (SB-C11PBY), never their id.
  assert.match(invoice.reference, /^INV-20261214-C11PBY-[0-9A-Z]{2}$/);
  assert.equal(invoice.description, "Storage — 14 Dec 2026 to 13 Jan 2027");
  // Due a week after it is issued.
  assert.equal(invoice.dueAt.toISOString(), "2026-12-21T08:00:00.000Z");
});

test("a renewal invoice covers each unit's own next month", () => {
  const now = new Date("2027-01-14T04:00:00Z");
  const invoice = buildInvoice(client, [
    unit("1", { monthlyRateZar: 195, billingStart: day("2026-12-14"),
      billedThrough: day("2027-01-14") }),
  ], {}, now);
  assert.equal(invoice.reference, "INV-20270114-C11PBY");
  assert.equal(invoice.description, "Storage — 14 Jan 2027 to 13 Feb 2027");
  assert.equal(invoice.jobId, null);
});

test("a recorded rate wins over a later price change", () => {
  const invoice = buildInvoice(client,
      [unit("1", { priceKey: "small", monthlyRateZar: 180 })],
      { small: 250 }, NOW);
  assert.equal(invoice.amount, 180);
});

test("a noticed rate applies from the period starting on its day", () => {
  const change = { rateZar: 220, effectiveFrom: day("2027-02-14"),
    noticeId: "n1" };
  const stored = (billedThrough) => unit("1", { monthlyRateZar: 195,
    billingStart: day("2026-12-14"), billedThrough: day(billedThrough),
    rateChange: change });
  // The renewal before the notice day: still the old rate.
  const january = buildInvoice(client, [stored("2027-01-14")], {},
      new Date("2027-01-14T04:00:00Z"));
  assert.equal(january.amount, 195);
  assert.equal(january.lines[0].rateChanged, false);
  // The renewal on it: the new rate, and the caller records it.
  const february = buildInvoice(client, [stored("2027-02-14")], {},
      new Date("2027-02-14T04:00:00Z"));
  assert.equal(february.amount, 220);
  assert.equal(february.lines[0].rateChanged, true);
  assert.equal(rateChangeFor({ rateChange: { rateZar: 0 } }, NOW), null);
  assert.equal(rateChangeFor({}, NOW), null);
});

test("units without a recorded rate fall back to the list; unsized ones are skipped", () => {
  const invoice = buildInvoice(client, [
    unit("1", { priceKey: "small" }),
    unit("2", { priceKey: null }),
    unit("3", { priceKey: "retired-size" }),
  ], { small: 195 }, NOW);
  assert.equal(invoice.amount, 195);
  assert.equal(invoice.unitCount, 1);
  assert.equal(invoice.unpricedUnitCount, 2);
});

test("no invoice when there is nothing to bill", () => {
  assert.equal(buildInvoice(client, [], {}, NOW), null);
  assert.equal(buildInvoice(client, [unit("1", {})], {}, NOW), null);
});

test("invoice ids: one per client per day, and one per pickup signed for",
    () => {
      assert.equal(invoiceId("abc", NOW), "abc_2026-12-14");
      assert.equal(invoiceId("abc", NOW, "job-1"), "abc_2026-12-14_job-1");
      // 23:30 SAST is still the 14th.
      assert.equal(invoiceId("abc", new Date("2026-12-14T21:30:00Z")),
          "abc_2026-12-14");
      assert.equal(invoiceId("abc", new Date("2026-12-14T22:30:00Z")),
          "abc_2026-12-15");
      assert.notEqual(invoiceReference("abc", NOW, "job-1"),
          invoiceReference("abc", NOW));
    });

test("billing status follows overdue invoices", () => {
  const now = new Date("2026-11-10T08:00:00Z");
  const overdue = { status: "open", dueAt: new Date("2026-11-07T22:00:00Z") };
  const current = { status: "open", dueAt: new Date("2026-12-07T22:00:00Z") };
  const paid = { status: "paid", dueAt: new Date("2026-10-07T22:00:00Z") };

  assert.equal(billingStatusFor("active", [overdue, paid], now), "pastDue");
  assert.equal(billingStatusFor("pastDue", [current, paid], now), "active");
  assert.equal(billingStatusFor("incomplete", [current], now), "active");
  assert.equal(billingStatusFor("incomplete", [], now), "incomplete");
  assert.equal(billingStatusFor("cancelled", [overdue], now), "cancelled");
  // A voided invoice is never chased.
  assert.equal(billingStatusFor("pastDue",
      [{ ...overdue, status: "voided" }], now), "active");
});

test("amounts format like the app's formatZarExact", () => {
  assert.equal(formatZar(1234), "R1,234.00");
  assert.equal(formatZar(195.5), "R195.50");
});

test("once-off job charges are billed once, after collection", () => {
  const jobs = [
    { id: "pickup1", type: "pickup", status: "collected", onceOffZar: 750 },
    { id: "pickup2", type: "pickup", status: "pendingConfirmation",
      onceOffZar: 450 },
    { id: "pickup3", type: "pickup", status: "completed", onceOffZar: 250,
      invoicedIn: "abc123xyz_2026-10" },
    { id: "drop1", type: "supplyDrop", status: "completed", onceOffZar: 0 },
  ];
  assert.deepEqual(onceOffCharges(jobs).map((c) => [c.jobId, c.amountZar]),
      [["pickup1", 750]]);
  const invoice = buildInvoice(client,
      [unit("1", { monthlyRateZar: 195 })], {}, NOW, jobs);
  assert.equal(invoice.storageZar, 195);
  assert.equal(invoice.amount, 195 + 750);
  assert.match(invoice.charges[0].label, /^Pickup PU-[0-9A-Z]{6} — once-off$/);
  // Charges alone still raise an invoice (nothing collected).
  const chargesOnly = buildInvoice(client, [], {}, NOW, jobs);
  assert.equal(chargesOnly.amount, 750);
  assert.equal(chargesOnly.description, "Once-off charges — 14 Dec 2026");
});

test("a pickup's collection and return delivery are separate lines", () => {
  const lines = [
    { label: "Collection · Small Van", amountZar: 650 },
    { label: "Return delivery · Small Van", amountZar: 650 },
    { label: "Bubble wrap × 2", amountZar: 100 },
  ];
  const jobs = [{ id: "pickup1", type: "pickup", status: "collected",
    onceOffZar: 1400, onceOffLines: lines }];
  const charges = onceOffCharges(jobs);
  assert.deepEqual(charges.map((c) => c.amountZar), [650, 650, 100]);
  assert.ok(charges.every((c) => c.jobId === "pickup1"));
  assert.match(charges[0].label,
      /^Pickup PU-[0-9A-Z]{6} — Collection · Small Van$/);
  assert.match(charges[1].label,
      /^Pickup PU-[0-9A-Z]{6} — Return delivery · Small Van$/);
  assert.equal(buildInvoice(client, [], {}, NOW, jobs).amount, 1400);

  // Lines that don't add up to the job's total (or older jobs without
  // them) fall back to one line, so the invoice total never changes.
  const off = [{ ...jobs[0], onceOffZar: 1500 }];
  assert.deepEqual(onceOffCharges(off).map((c) => c.amountZar), [1500]);
  assert.match(onceOffCharges(off)[0].label, / — once-off$/);
  const bad = [{ ...jobs[0], onceOffLines: [{ label: "", amountZar: 1400 }] }];
  assert.deepEqual(onceOffCharges(bad).map((c) => c.amountZar), [1400]);
});
