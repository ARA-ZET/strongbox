/**
 * Changing a pickup's items (src/amend.js) against the Firestore emulator,
 * and the sign-off invoice that follows.
 *
 *   npm run test:emulator
 */
const test = require("node:test");
const assert = require("node:assert/strict");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { createAmend } = require("../src/amend");
const { createStore } = require("../src/store");

const PROJECT = process.env.GCLOUD_PROJECT || "demo-strongbox";
const TENANT = "strongbox-default";
const DEFAULTS = require("../src/default-rates.g.json");
const RATES = DEFAULTS.monthlyZar;
// A measured item is its volume × the rate per m³, rounded up to the Rand.
const PER_M3 = DEFAULTS.catalog.measuredItem.perM3Zar;
const BENCH = Math.ceil(1.44 * PER_M3); // 200 × 80 × 90 cm = 1.44 m³

const db = getFirestore(initializeApp({ projectId: PROJECT }, "amend"));
const amend = createAmend(db);
const store = createStore(db);

async function clear() {
  for (const name of ["users", "clients", "jobs", "storageUnits", "qrCodes",
    "invoices", "notifications", "auditEvents", "priceLists"]) {
    const snap = await db.collection(name).get();
    await Promise.all(snap.docs.map((d) => d.ref.delete()));
  }
}

async function seed(jobFields = {}) {
  await db.doc("users/client-user").set({ tenantId: TENANT, role: "client",
    clientId: "client-1", isDeleted: false });
  await db.doc("users/driver-1").set({ tenantId: TENANT, role: "driver",
    isDeleted: false });
  await db.doc("users/other-user").set({ tenantId: TENANT, role: "client",
    clientId: "client-2", isDeleted: false });
  await db.doc("clients/client-1").set({ tenantId: TENANT,
    primaryUserId: "client-user", displayName: "Thandi Nkosi",
    subscriptionStatus: "incomplete", isDeleted: false });
  for (const id of ["u1", "u2"]) {
    await db.doc(`storageUnits/${id}`).set({ tenantId: TENANT,
      clientId: "client-1", status: "pendingPickup", jobId: "job-1",
      priceKey: "small", monthlyRateZar: RATES.small, label: `Small ${id}`,
      qrCodeId: `SBX-000${id.slice(1)}-A1`, isDeleted: false });
  }
  await db.doc("jobs/job-1").set({ tenantId: TENANT, type: "pickup",
    clientId: "client-1", driverId: "driver-1", status: "assigned",
    storageUnitIds: ["u1", "u2"], scannedUnitIds: [], receivedUnitIds: [],
    handedOverUnitIds: [], onceOffZar: 450, isDeleted: false, ...jobFields });
}

const call = (uid, data) => amend.amendPickup(
    { auth: { uid }, data: { jobId: "job-1", ...data } });
const job = async () => (await db.doc("jobs/job-1").get()).data();
const unit = async (id) => (await db.doc(`storageUnits/${id}`).get()).data();
const rejects = (promise, code) => assert.rejects(promise,
    (error) => error.code === code);

test.beforeEach(clear);

test("before the driver arrives the client adds, removes and re-sizes",
    async () => {
      await seed();

      const result = await call("client-user", {
        add: { boxes: { large: 1 }, loose: { desk: 2 } },
        remove: ["u2"],
        resize: [{ unitId: "u1", priceKey: "medium" }],
      });

      assert.equal(result.unitCount, 4); // u1 + large + 2 desks
      assert.equal(result.monthlyZar,
          RATES.medium + RATES.large + 2 * RATES.desk);
      const after = await job();
      // The removed item has left the booking altogether.
      assert.deepEqual([...after.storageUnitIds].sort(),
          ["u1", ...result.addedUnitIds].sort());
      assert.deepEqual(after.scannedUnitIds, []);
      assert.equal((await unit("u2")).status, "cancelled");
      assert.equal((await unit("u2")).jobId, null);
      assert.equal((await unit("u1")).monthlyRateZar, RATES.medium);
      assert.equal((await unit("u1")).priceKey, "medium");

      // New items wait for collection like any booked item, each with its
      // own QR code for the client to print.
      for (const id of result.addedUnitIds) {
        const added = await unit(id);
        assert.equal(added.status, "pendingPickup");
        assert.equal(added.clientId, "client-1");
        assert.equal(added.jobId, "job-1");
        assert.match(added.qrCodeId, /^SBX-\d{4}-[A-Z]\d$/);
        const code = await db.doc(`qrCodes/${added.qrCodeId}`).get();
        assert.equal(code.get("storageUnitId"), id);
      }
      // Ops are told — they planned a vehicle around the old list.
      const alerts = (await db.collection("notifications").get()).docs
          .map((d) => d.data()).filter((n) => /changed by the client/
              .test(n.title));
      assert.equal(alerts.length, 1);
      assert.equal(alerts[0].userId, null);
      assert.match(alerts[0].body, /Now 4 items \(3 added, 1 removed, 1 re-/);
    });

test("before the driver arrives the client adds their own item by size",
    async () => {
      await seed();

      const result = await call("client-user", {
        add: { measured: [{ label: "Garden bench", lengthCm: 200,
          widthCm: 80, heightCm: 90 }] },
      });

      const bench = await unit(result.addedUnitIds[0]);
      assert.equal(bench.label, "Garden bench (1.44 m³)");
      assert.equal(bench.volumeM3, 1.44);
      assert.equal(bench.monthlyRateZar, BENCH);
      assert.deepEqual(bench.dimensionsCm,
          { length: 200, width: 80, height: 90 });
      // Not collected yet: it waits like any booked item, with its own label.
      assert.equal(bench.status, "pendingPickup");
      assert.equal(bench.labelPending, undefined);
      assert.match(bench.qrCodeId, /^SBX-\d{4}-[A-Z]\d$/);
      assert.equal(result.unitCount, 3);
      assert.equal(result.monthlyZar, 2 * RATES.small + BENCH);
      assert.deepEqual([...(await job()).storageUnitIds].sort(),
          ["u1", "u2", result.addedUnitIds[0]].sort());
    });

test("at the door the driver adds a measured item, and what the client " +
    "signs for is what is billed", async () => {
  await seed({ status: "inProgress", arrivedAt: new Date(),
    scannedUnitIds: ["u1"] });
  await db.doc("storageUnits/u1").update({ status: "inTransit" });

  // The client's own app is closed to changes now.
  await rejects(call("client-user", { remove: ["u2"] }),
      "failed-precondition");

  const result = await call("driver-1", {
    add: { measured: [{ label: "Garden bench", lengthCm: 200, widthCm: 80,
      heightCm: 90 }] },
    remove: ["u2"], // not there after all
  });

  const benchId = result.addedUnitIds[0];
  const bench = await unit(benchId);
  assert.equal(bench.label, "Garden bench (1.44 m³)");
  assert.equal(bench.monthlyRateZar, BENCH);
  assert.equal(bench.volumeM3, 1.44);
  // Added in front of the driver: it is on the truck, label to follow.
  assert.equal(bench.status, "inTransit");
  assert.equal(bench.labelPending, true);
  const after = await job();
  assert.deepEqual([...after.scannedUnitIds].sort(), ["u1", benchId].sort());
  assert.deepEqual(after.notCollectedUnitIds, ["u2"]);
  assert.ok(after.storageUnitIds.includes("u2")); // the record keeps it
  assert.equal((await unit("u2")).status, "cancelled");
  assert.equal(result.unitCount, 2);
  assert.equal(result.monthlyZar, RATES.small + BENCH);

  // The client signs; the invoice is for exactly that list.
  await db.doc("jobs/job-1").update({ status: "collected" });
  const invoice = await store.issueCollectionInvoice("job-1", await job(),
      new Date("2026-12-14T08:00:00Z"));
  assert.deepEqual(invoice.lines.map((l) => l.unitId).sort(),
      ["u1", benchId].sort());
  assert.equal(invoice.amount, RATES.small + BENCH + 450);

  // Signed for: no more changes, by anyone.
  await rejects(call("driver-1", { remove: ["u1"] }), "failed-precondition");
});

test("only the pickup's own client and driver can change it", async () => {
  await seed();
  await rejects(amend.amendPickup({ data: { jobId: "job-1" } }),
      "unauthenticated");
  await rejects(call("other-user", { remove: ["u1"] }), "not-found");
  await rejects(call("nobody", { remove: ["u1"] }), "permission-denied");
  await rejects(call("client-user", { jobId: "missing", remove: ["u1"] }),
      "not-found");
  // The driver waits until they are at the door.
  await rejects(call("driver-1", { remove: ["u1"] }), "failed-precondition");
  // Nor can another client add their own item to it.
  await rejects(call("other-user", { add: { measured: [{ label: "Crate",
    lengthCm: 10, widthCm: 10, heightCm: 10 }] } }), "not-found");
  assert.deepEqual((await job()).storageUnitIds, ["u1", "u2"]);
  assert.equal((await db.collection("storageUnits").get()).size, 2);
});
