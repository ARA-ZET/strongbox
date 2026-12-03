/**
 * Price notices against the Firestore emulator: an admin previews and sends
 * a notice of the new price list, then the daily invoice run bills the old
 * rate until the noticed day and the new rate from it.
 *
 *   npm run test:emulator
 */
const test = require("node:test");
const assert = require("node:assert/strict");
const { readFileSync } = require("node:fs");
const { resolve } = require("node:path");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const {
  doc, getDoc, setDoc, updateDoc, collection, getDocs, query, where,
} = require("firebase/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");
const { createStore } = require("../src/store");
const { createRepricing } = require("../src/repricing");
const { addMonths, sastDayStart } = require("../src/billing");

const PROJECT = process.env.GCLOUD_PROJECT || "demo-strongbox";
const TENANT = "strongbox-default";
const DAY_MS = 24 * 3600e3;

const db = getFirestore(initializeApp({ projectId: PROJECT }, "repricing"));
const store = createStore(db);
const { announcePriceChange } = createRepricing(db);

async function clear() {
  for (const name of ["tenants", "clients", "storageUnits", "invoices",
    "jobs", "notifications", "auditEvents", "users", "priceLists",
    "priceNotices"]) {
    const snap = await db.collection(name).get();
    await Promise.all(snap.docs.map((d) => d.ref.delete()));
  }
}

const sastDate = (date) => new Date(date.getTime() + 2 * 3600e3)
    .toISOString().slice(0, 10);
// 06:00 SAST on [day], when the daily run fires.
const runAt = (day) => new Date(day.getTime() + 6 * 3600e3);

// The announcement runs now (it reads the clock), so the cycle is set
// around today: next payment in 5 days, the one after that ~35 days away.
const TODAY = sastDayStart(new Date());
const NEXT = new Date(TODAY.getTime() + 5 * DAY_MS);
const START = addMonths(NEXT, -1);
const AFTER = addMonths(START, 2);

async function seed() {
  await db.doc("users/admin-1").set({ role: "admin", tenantId: TENANT,
    isDeleted: false });
  await db.doc("users/client-user").set({ role: "client", tenantId: TENANT,
    clientId: "client-1", isDeleted: false });
  await db.doc("clients/client-1").set({ tenantId: TENANT,
    primaryUserId: "client-user", displayName: "Thandi Nkosi",
    subscriptionStatus: "active", isDeleted: false });
  // The new list: medium R195 → R220, small R195 → R90.
  await db.doc(`priceLists/${TENANT}`).set({ tenantId: TENANT,
    boxes: [{ id: "medium", label: "Medium", price: 220 },
      { id: "small", label: "Small", price: 90 }],
    looseItems: [], vehicles: [], looseItemCategories: [] });
  const unit = (fields) => ({ tenantId: TENANT, clientId: "client-1",
    status: "inStorage", isDeleted: false, monthlyRateZar: 195,
    billingStart: Timestamp.fromDate(START),
    billedThrough: Timestamp.fromDate(NEXT), ...fields });
  await db.doc("storageUnits/up").set(unit({ qrCodeId: "SBX-0001-A1",
    priceKey: "medium", label: "Kitchen box" }));
  await db.doc("storageUnits/down").set(unit({ qrCodeId: "SBX-0002-A1",
    priceKey: "small", label: "Books" }));
  await db.doc("storageUnits/same").set(unit({ qrCodeId: "SBX-0003-A1",
    priceKey: "medium", monthlyRateZar: 220 }));
}

const asAdmin = (data) => ({ auth: { uid: "admin-1" }, data });

test.beforeEach(clear);

test("only admins can announce a price change", async () => {
  await seed();
  await assert.rejects(announcePriceChange({ auth: { uid: "client-user" },
    data: {} }), (error) => error.code === "permission-denied");
});

test("a preview changes nothing; sending notifies and schedules each rate",
    async () => {
      await seed();
      const preview = await announcePriceChange(asAdmin({}));
      assert.deepEqual({ ...preview, effectiveFrom: undefined }, {
        clients: 1, items: 2, increases: 1, decreases: 1, withdrawn: 0,
        effectiveFrom: undefined, currentMonthlyZar: 390, newMonthlyZar: 310,
        sent: 0 });
      assert.equal(sastDate(new Date(preview.effectiveFrom)),
          sastDate(NEXT));
      assert.equal((await db.collection("priceNotices").get()).size, 0);

      const sent = await announcePriceChange(asAdmin({ send: true }));
      assert.equal(sent.sent, 1);
      const [notice] = (await db.collection("priceNotices").get()).docs;
      assert.equal(notice.get("clientId"), "client-1");
      assert.equal(notice.get("direction"), "mixed");
      assert.match(notice.get("reference"), /^PN-\d{8}-[0-9A-Z]{6}-/);
      assert.equal(notice.get("lines").length, 2);

      const up = (await db.doc("storageUnits/up").get()).data();
      assert.equal(up.monthlyRateZar, 195); // not yet
      assert.equal(up.rateChange.rateZar, 220);
      assert.equal(up.rateChange.noticeId, notice.id);
      // Higher: the payment after next, at least 30 days away.
      assert.equal(sastDate(up.rateChange.effectiveFrom.toDate()),
          sastDate(AFTER));
      const down = (await db.doc("storageUnits/down").get()).data();
      // Lower: the next payment.
      assert.equal(sastDate(down.rateChange.effectiveFrom.toDate()),
          sastDate(NEXT));
      assert.equal((await db.doc("storageUnits/same").get())
          .get("rateChange"), undefined);

      // Sending again announces nothing new.
      assert.equal((await announcePriceChange(asAdmin({ send: true }))).sent,
          0);
      const audit = await db.collection("auditEvents")
          .where("action", "==", "priceNoticeSent").get();
      assert.equal(audit.size, 1);
    });

test("billing keeps the old rate until the noticed day, then the new one",
    async () => {
      await seed();
      await announcePriceChange(asAdmin({ send: true }));

      // Next payment: the lower rate starts; the higher one waits.
      await store.runDailyInvoices(runAt(NEXT));
      const first = (await db.collection("invoices").get()).docs
          .map((d) => d.data())[0];
      const rate = (inv, id) => inv.lines.find((l) => l.unitId === id).rateZar;
      assert.equal(rate(first, "down"), 90);
      assert.equal(rate(first, "up"), 195);
      const down = (await db.doc("storageUnits/down").get()).data();
      assert.equal(down.monthlyRateZar, 90);
      assert.equal(down.rateChange, undefined);

      // The payment after: the higher rate starts and becomes the unit's.
      await store.runDailyInvoices(runAt(addMonths(START, 2)));
      const invoices = (await db.collection("invoices").get()).docs
          .map((d) => d.data())
          .sort((a, b) => a.periodStart.toMillis() - b.periodStart.toMillis());
      assert.equal(invoices.length, 2);
      assert.equal(rate(invoices[1], "up"), 220);
      const up = (await db.doc("storageUnits/up").get()).data();
      assert.equal(up.monthlyRateZar, 220);
      assert.equal(up.rateChange, undefined);
    });

// ----------------------------------------------------------------- rules

test("clients read their own notices only; nobody writes them; ten addresses",
    async () => {
      await seed();
      await db.doc("priceNotices/mine").set({ tenantId: TENANT,
        clientId: "client-1", isDeleted: false });
      await db.doc("priceNotices/theirs").set({ tenantId: TENANT,
        clientId: "client-2", isDeleted: false });
      const env = await initializeTestEnvironment({
        projectId: PROJECT,
        firestore: { rules: readFileSync(
            resolve(__dirname, "../../firestore.rules"), "utf8") },
      });
      try {
        const client = env.authenticatedContext("client-user").firestore();
        await assertSucceeds(getDoc(doc(client, "priceNotices/mine")));
        await assertFails(getDoc(doc(client, "priceNotices/theirs")));
        await assertSucceeds(getDocs(query(collection(client, "priceNotices"),
            where("tenantId", "==", TENANT),
            where("clientId", "==", "client-1"),
            where("isDeleted", "==", false))));
        await assertFails(setDoc(doc(client, "priceNotices/fake"),
            { tenantId: TENANT, clientId: "client-1" }));
        await assertFails(updateDoc(doc(client, "priceNotices/mine"),
            { lines: [] }));
        const admin = env.authenticatedContext("admin-1").firestore();
        await assertSucceeds(getDoc(doc(admin, "priceNotices/theirs")));
        await assertFails(updateDoc(doc(admin, "priceNotices/theirs"),
            { pdfPath: "x" }));

        const address = (i) => ({ id: `a${i}`, label: "Home",
          address: { line1: `${i} Long St`, city: "Cape Town" } });
        const ref = doc(client, "clients/client-1");
        await assertSucceeds(updateDoc(ref, {
          addresses: Array.from({ length: 10 }, (_, i) => address(i)) }));
        await assertFails(updateDoc(ref, {
          addresses: Array.from({ length: 11 }, (_, i) => address(i)) }));
        await assertFails(updateDoc(ref, { addresses: "12 Long St" }));
      } finally {
        await env.cleanup();
      }
    });
