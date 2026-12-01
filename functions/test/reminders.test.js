const test = require("node:test");
const assert = require("node:assert/strict");
const {
  sastDayBounds,
  clientReminder,
  driverRuns,
  invoiceNotice,
  overdueSummary,
} = require("../src/reminders");

const job = {
  tenantId: "strongbox-default",
  type: "pickup",
  status: "assigned",
  clientId: "client-1",
  driverId: "drv-1",
  timeWindow: "morning",
  storageUnitIds: ["u1", "u2"],
};

test("tomorrow is the next SAST calendar day, as UTC instants", () => {
  // 23:30 SAST on 2 Nov is 21:30 UTC — tomorrow is still 3 Nov.
  const day = sastDayBounds(new Date("2026-11-02T21:30:00Z"), 1);
  assert.equal(day.key, "2026-11-03");
  assert.equal(day.start.toISOString(), "2026-11-02T22:00:00.000Z");
  assert.equal(day.end.toISOString(), "2026-11-03T22:00:00.000Z");
  // 00:30 SAST on 3 Nov (22:30 UTC on the 2nd) is already "today" = 3 Nov.
  assert.equal(sastDayBounds(new Date("2026-11-02T22:30:00Z")).key,
      "2026-11-03");
});

test("each client is told what to have ready, with their window", () => {
  const pickup = clientReminder(job, "ab12cd34", {});
  assert.equal(pickup.to, "client");
  assert.equal(pickup.type, "jobReminder");
  assert.equal(pickup.title, "Your pickup is tomorrow");
  assert.match(pickup.body,
      /^We're collecting PU-[0-9A-Z]{6} tomorrow, morning \(08:00–12:00\)/);
  assert.match(pickup.body, /packed, closed and labelled/);
  const delivery = clientReminder({ ...job, type: "delivery",
    timeWindow: "afternoon" }, "ab12cd34",
  { afternoon: { start: "13:00", end: "17:00" } });
  assert.match(delivery.body, /\(13:00–17:00\)/);
  assert.match(delivery.body, /18 or over/);
  assert.match(clientReminder({ ...job, type: "supplyDrop" }, "x").title,
      /packing supplies arrive tomorrow/);
  // Not going ahead: nothing.
  assert.equal(clientReminder({ ...job, status: "cancelled" }, "x"), null);
  assert.equal(clientReminder({ ...job, status: "pendingConfirmation" }, "x"),
      null);
  assert.equal(clientReminder({ ...job, isDeleted: true }, "x"), null);
});

test("each driver gets one run summary, first window first", () => {
  const runs = driverRuns([
    { id: "a", data: { ...job, timeWindow: "afternoon" } },
    { id: "b", data: { ...job, type: "delivery" } },
    { id: "c", data: { ...job, driverId: "drv-2", type: "supplyDrop" } },
    { id: "d", data: { ...job, driverId: null } },
    { id: "e", data: { ...job, status: "cancelled" } },
  ], {});
  assert.deepEqual(runs.map((r) => r.userId), ["drv-1", "drv-2"]);
  assert.equal(runs[0].title, "Tomorrow: 2 jobs, first at 08:00");
  assert.match(runs[0].body, /^1 pickup, 1 delivery\./);
  assert.equal(runs[0].entityType, "schedule");
  assert.equal(runs[1].title, "Tomorrow: 1 job, first at 08:00");
  assert.match(runs[1].body, /^1 supply drop-off\./);
});

test("an open invoice is nudged two days out, then flagged overdue", () => {
  const invoice = { status: "open", amount: 450, reference: "INV-202611-AB12CD",
    dueAt: new Date("2026-11-10T10:00:00Z") };
  assert.equal(invoiceNotice(invoice, "i1", new Date("2026-11-05T10:00:00Z")),
      null);
  const soon = invoiceNotice(invoice, "i1", new Date("2026-11-08T12:00:00Z"));
  assert.equal(soon.kind, "dueSoon");
  assert.equal(soon.draft.type, "invoiceReady");
  assert.equal(soon.draft.title, "Invoice due 10 Nov");
  const late = invoiceNotice(invoice, "i1", new Date("2026-11-10T11:00:00Z"));
  assert.equal(late.kind, "overdue");
  assert.equal(late.draft.type, "invoiceOverdue");
  assert.equal(late.draft.entityId, "i1");
  assert.match(late.draft.body, /R450.*INV-202611-AB12CD.*was due 10 Nov/);
  // Paid, voided or nothing owed: no notice.
  const later = new Date("2026-12-01T00:00:00Z");
  assert.equal(invoiceNotice({ ...invoice, status: "paid" }, "i1", later),
      null);
  assert.equal(invoiceNotice({ ...invoice, amount: 0 }, "i1", later), null);
});

test("admins get a count of what went overdue", () => {
  const summary = overdueSummary(3, 1250);
  assert.equal(summary.to, "admins");
  assert.equal(summary.title, "3 invoices went overdue");
  assert.match(summary.body, /^R1,250\.00 outstanding/);
});
