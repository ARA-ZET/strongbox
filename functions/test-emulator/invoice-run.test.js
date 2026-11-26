/**
 * Sign-off invoicing, the daily renewal run and the daily billing sweep
 * against the Firestore emulator, driven directly (schedules don't fire on
 * the emulator).
 *
 *   npm run test:emulator
 */
const test = require("node:test");
const assert = require("node:assert/strict");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");
const { createStore } = require("../src/store");

const PROJECT = process.env.GCLOUD_PROJECT || "demo-strongbox";
const TENANT = "strongbox-default";
// 10:00 SAST on 14 December 2026: the client signs for their pickup.
const SIGNED_AT = new Date("2026-12-14T08:00:00Z");
// 06:00 SAST, when the daily run fires.
const run = (day) => new Date(`${day}T04:00:00Z`);

const db = getFirestore(initializeApp({ projectId: PROJECT }, "invoice-run"));
const store = createStore(db);

async function clear() {
  for (const name of ["tenants", "clients", "storageUnits", "invoices",
    "jobs", "notifications", "auditEvents", "users"]) {
    const snap = await db.collection(name).get();
    await Promise.all(snap.docs.map((d) => d.ref.delete()));
  }
}

const RATES = require("../src/default-rates.g.json").monthlyZar;

/**
 * A client whose pickup the driver has just had signed: u1 and u2 scanned
 * onto the truck, u3 marked not collected, plus u4 on a second pickup that
 * is still at the door.
 */
async function seedCollection() {
  await db.doc("clients/client-1").set({
    tenantId: TENANT, primaryUserId: "client-user",
    displayName: "Thandi Nkosi", subscriptionStatus: "incomplete",
    isDeleted: false,
  });
  const unit = (status, fields) => ({
    tenantId: TENANT, clientId: "client-1", status, isDeleted: false,
    monthlyRateZar: 0, label: "", ...fields,
  });
  await db.doc("storageUnits/u1").set(unit("inTransit",
      { qrCodeId: "SBX-0001-A1", priceKey: "small", monthlyRateZar: 195,
        jobId: "job-1" }));
  await db.doc("storageUnits/u2").set(unit("inTransit",
      { qrCodeId: "SBX-0002-A1", priceKey: "medium", jobId: "job-1" }));
  await db.doc("storageUnits/u3").set(unit("cancelled",
      { qrCodeId: "SBX-0003-A1", monthlyRateZar: 395 }));
  await db.doc("storageUnits/u4").set(unit("inTransit",
      { qrCodeId: "SBX-0004-A1", monthlyRateZar: 595, jobId: "job-2" }));
  const job = (fields) => ({ tenantId: TENANT, type: "pickup",
    clientId: "client-1", isDeleted: false, ...fields });
  await db.doc("jobs/job-1").set(job({ status: "collected", onceOffZar: 750,
    storageUnitIds: ["u1", "u2", "u3"], scannedUnitIds: ["u1", "u2"],
    notCollectedUnitIds: ["u3"] }));
  await db.doc("jobs/job-2").set(job({ status: "inProgress", onceOffZar: 450,
    storageUnitIds: ["u4"], scannedUnitIds: ["u4"] }));
}

const sign = async () => store.issueCollectionInvoice("job-1",
    (await db.doc("jobs/job-1").get()).data(), SIGNED_AT);
const invoicesOf = async () => (await db.collection("invoices").get()).docs;
const sastDate = (ts) => new Date(ts.toMillis() + 2 * 3600e3)
    .toISOString().slice(0, 10);

test.beforeEach(clear);

test("signing for a pickup bills what was collected, once", async () => {
  await seedCollection();

  const invoice = await sign();
  await sign(); // a retried trigger must not double-bill

  const invoices = await invoicesOf();
  assert.equal(invoices.length, 1);
  const doc = invoices[0];
  assert.equal(doc.id, "client-1_2026-12-14_job-1");
  // u1 at its recorded R195 + u2 at the list price + the pickup's once-off
  // charge. Not u3 (never collected) or u4 (not signed for yet).
  assert.equal(doc.get("amount"), 195 + RATES.medium + 750);
  assert.equal(invoice.amount, doc.get("amount"));
  assert.deepEqual(doc.get("lines").map((l) => l.unitId), ["u1", "u2"]);
  assert.deepEqual(doc.get("charges").map((c) => c.jobId), ["job-1"]);
  assert.equal(doc.get("status"), "open");
  assert.equal(doc.get("jobId"), "job-1");
  assert.equal(doc.get("description"), "Storage — 14 Dec 2026 to 13 Jan 2027");
  assert.match(doc.get("reference"), /^INV-20261214-[0-9A-Z]{6}-[0-9A-Z]{2}$/);
  assert.equal(sastDate(doc.get("dueAt")), "2026-12-21");

  // The units are paid up to 14 January; the job's charge is spent.
  const u1 = await db.doc("storageUnits/u1").get();
  assert.equal(sastDate(u1.get("billingStart")), "2026-12-14");
  assert.equal(sastDate(u1.get("billedThrough")), "2027-01-14");
  assert.equal((await db.doc("storageUnits/u4").get()).get("billedThrough"),
      undefined);
  assert.equal((await db.doc("jobs/job-1").get()).get("invoicedIn"), doc.id);
  assert.equal((await db.doc("jobs/job-2").get()).get("invoicedIn"),
      undefined);

  const notes = (await db.collection("notifications").get()).docs
      .map((d) => d.data()).filter((n) => n.userId === "client-user");
  assert.equal(notes.length, 1);
  assert.equal(notes[0].type, "invoiceReady");
  assert.match(notes[0].body, /2 items plus once-off charges — due 21 Dec/);
  assert.equal((await db.doc("clients/client-1").get())
      .get("subscriptionStatus"), "active");
});

test("each unit renews a month after it was collected, not on the 1st",
    async () => {
      await seedCollection();
      await sign();

      // Nothing on the 1st, nothing the day before the month is up.
      await store.runDailyInvoices(run("2027-01-01"));
      await store.runDailyInvoices(run("2027-01-13"));
      assert.equal((await invoicesOf()).length, 1);

      await store.runDailyInvoices(run("2027-01-14"));
      await store.runDailyInvoices(run("2027-01-14")); // re-run: no double
      const renewal = (await invoicesOf())
          .find((d) => d.id === "client-1_2027-01-14");
      assert.ok(renewal);
      assert.equal((await invoicesOf()).length, 2);
      assert.equal(renewal.get("amount"), 195 + RATES.medium); // no charges
      assert.equal(renewal.get("description"),
          "Storage — 14 Jan 2027 to 13 Feb 2027");
      assert.equal(sastDate((await db.doc("storageUnits/u1").get())
          .get("billedThrough")), "2027-02-14");

      const summary = (await db.collection("notifications").get()).docs
          .map((d) => d.data())
          .find((n) => n.title === "Renewal invoices issued");
      assert.equal(summary.userId, null);
      assert.match(summary.body, /^1 client · /);
    });

test("a unit returned before its month is up is not billed again",
    async () => {
      await seedCollection();
      await sign();
      await db.doc("storageUnits/u1").update({ status: "delivered" });

      await store.runDailyInvoices(run("2027-01-14"));
      const renewal = (await invoicesOf())
          .find((d) => d.id === "client-1_2027-01-14");
      assert.deepEqual(renewal.get("lines").map((l) => l.unitId), ["u2"]);
    });

test("the daily run sweeps up a sign-off whose invoice never went out",
    async () => {
      await seedCollection();
      // No sign-off invoice. The units are then received at the facility.
      await db.doc("storageUnits/u1").update({ status: "inStorage" });
      await db.doc("storageUnits/u2").update({ status: "inStorage" });

      await store.runDailyInvoices(run("2026-12-15"));

      const invoices = await invoicesOf();
      assert.equal(invoices.length, 1);
      assert.deepEqual(invoices[0].get("lines").map((l) => l.unitId),
          ["u1", "u2"]);
      assert.deepEqual(invoices[0].get("charges").map((c) => c.jobId),
          ["job-1"]);
      // Still on the truck, unsigned: left for its own sign-off.
      assert.equal((await db.doc("storageUnits/u4").get())
          .get("billedThrough"), undefined);
    });

test("invoices go out without EFT details — clients can pay online",
    async () => {
      await seedCollection();
      assert.ok(await sign());
    });

test("an overdue invoice makes the account past due until settled",
    async () => {
      await seedCollection();
      await db.doc("invoices/client-1_2026-10").set({
        tenantId: TENANT, clientId: "client-1", status: "open", amount: 195,
        dueAt: Timestamp.fromDate(new Date("2026-10-07T22:00:00Z")),
        isDeleted: false,
      });

      await store.runBillingSweep(new Date("2026-10-10T05:00:00Z"));
      assert.equal(
          (await db.doc("clients/client-1").get()).get("subscriptionStatus"),
          "pastDue");

      await db.doc("invoices/client-1_2026-10").update({ status: "paid" });
      await store.runBillingSweep(new Date("2026-10-11T05:00:00Z"));
      assert.equal(
          (await db.doc("clients/client-1").get()).get("subscriptionStatus"),
          "active");
      // Each change is audited exactly once, even though the invoice
      // trigger and the sweep both reacted to the payment.
      const changes = (await db.collection("auditEvents").get()).docs
          .filter((d) => d.get("action") === "subscriptionUpdated")
          .map((d) => `${d.get("metadata").from}→${d.get("metadata").to}`)
          .sort();
      assert.deepEqual(changes, ["incomplete→pastDue", "pastDue→active"]);
    });
