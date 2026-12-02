/**
 * End-to-end checks against the Firestore + Functions emulators:
 * the real triggers in index.js and the real firestore.rules.
 *
 *   npm run test:emulator     (from functions/)
 *
 * Runs under a demo- project id, so nothing reaches a live project.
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
  doc, getDoc, getDocs, setDoc, updateDoc, deleteDoc, addDoc, collection,
  query, where, serverTimestamp, writeBatch,
} = require("firebase/firestore");

const PROJECT = process.env.GCLOUD_PROJECT || "demo-strongbox";
const TENANT = "strongbox-default";

let env;

test.before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT,
    firestore: {
      rules: readFileSync(resolve(__dirname, "../../firestore.rules"), "utf8"),
    },
  });
});
test.after(() => env && env.cleanup());

/** Seeds docs bypassing rules (and triggering functions like real writes). */
async function seed(fn) {
  await env.withSecurityRulesDisabled((ctx) => fn(ctx.firestore()));
}

/** Reads bypassing rules. */
async function read(fn) {
  let out;
  await env.withSecurityRulesDisabled(async (ctx) => {
    out = await fn(ctx.firestore());
  });
  return out;
}

/** Polls until [fn] returns something truthy — triggers are async. */
async function eventually(fn, timeoutMs = 20000) {
  const end = Date.now() + timeoutMs;
  for (;;) {
    const value = await fn();
    if (value) return value;
    if (Date.now() > end) throw new Error("timed out waiting for trigger");
    await new Promise((r) => setTimeout(r, 250));
  }
}

const users = {
  admin: { tenantId: TENANT, role: "admin", name: "Ada", email: "ada@x.co",
    isDeleted: false, fcmTokens: [] },
  driver: { tenantId: TENANT, role: "driver", name: "Dee", email: "dee@x.co",
    isDeleted: false, fcmTokens: [] },
  client: { tenantId: TENANT, role: "client", name: "Cee", email: "cee@x.co",
    clientId: "client-1", isDeleted: false, fcmTokens: [] },
  other: { tenantId: TENANT, role: "client", name: "Oz", email: "oz@x.co",
    clientId: "client-2", isDeleted: false, fcmTokens: [] },
};

/** Wipes the emulator, waiting out triggers still holding a transaction. */
async function clearAll() {
  for (let attempt = 0; ; attempt++) {
    try {
      return await env.clearFirestore();
    } catch (error) {
      if (attempt >= 10 || !/ABORTED|lock timeout/.test(String(error))) {
        throw error;
      }
      await new Promise((r) => setTimeout(r, 500));
    }
  }
}

test.beforeEach(async () => {
  await clearAll();
  await seed(async (db) => {
    for (const [uid, data] of Object.entries(users)) {
      await setDoc(doc(db, "users", uid), data);
    }
    await setDoc(doc(db, "clients", "client-1"), {
      tenantId: TENANT, primaryUserId: "client", displayName: "Cee Client",
      email: "cee@x.co", subscriptionStatus: "incomplete", isDeleted: false,
    });
  });
});

// ------------------------------------------------------------- triggers

test("a delivery request flows through to the right people", async () => {
  // Its own job id: other files' late triggers write notifications about
  // their own "job-1", so every lookup here is for this job only.
  const JOB = "delivery-1";
  const about = (type) => async () => (await notificationsAll())
      .find((n) => n.type === type && n.entityId === JOB);
  await seed((db) => setDoc(doc(db, "jobs", JOB), {
    tenantId: TENANT, type: "delivery", status: "scheduled",
    clientId: "client-1", driverId: null, storageUnitIds: ["u1", "u2"],
    timeWindow: "morning", isDeleted: false,
  }));

  const adminAlert = await eventually(about("deliveryRequested"));
  assert.equal(adminAlert.userId, null);
  assert.match(adminAlert.body, /Cee Client · 2 items/);
  await eventually(async () =>
    (await notificationsAll()).find((n) => n.id === adminAlert.id &&
      n.route === `/admin/jobs?job=${JOB}`));

  await seed((db) => updateDoc(doc(db, "jobs", JOB),
      { driverId: "driver", status: "assigned" }));
  const assigned = await eventually(about("jobAssigned"));
  assert.equal(assigned.userId, "driver");
  await eventually(async () =>
    (await notificationsAll()).find((n) => n.id === assigned.id &&
      n.route === `/driver/jobs/${JOB}`));

  // Loaded at the facility and on the way: the client hears who's coming.
  await seed((db) => updateDoc(doc(db, "jobs", JOB),
      { status: "inProgress", departedAt: new Date() }));
  const started = await eventually(about("driverEnRoute"));
  assert.match(started.body, /E-ID DRV-/);
  assert.equal(started.userId, "client");
  // Clients get this one by email too (default preferences).
  const mail = await eventually(() => mailDoc(`notification-${started.id}`));
  assert.equal(mail.to, "cee@x.co");
  assert.equal(mail.message.subject, "Your delivery is on its way");
  // Sending is off until SMTP is set up (onMailCreated is commented out in
  // index.js), so the mail stays queued. When it's switched back on, assert
  // here that it was sent: delivery.state === "SUCCESS".
  assert.equal(mail.delivery, undefined);
});

test("settling an invoice updates the account and thanks the client",
    async () => {
      await seed((db) => setDoc(doc(db, "invoices", "client-1_2026-11"), {
        tenantId: TENANT, clientId: "client-1", reference: "INV-202611-CLIENT",
        description: "Storage — November 2026", amount: 490, status: "open",
        dueAt: new Date(Date.now() - 86400000), isDeleted: false, lines: [],
      }));
      await seed((db) => updateDoc(doc(db, "invoices", "client-1_2026-11"),
          { status: "paid", paidBy: "admin" }));

      const thanks = await eventually(async () =>
        (await notificationsAll()).find((n) => n.type === "invoicePaid"));
      assert.equal(thanks.userId, "client");
      assert.match(thanks.body, /R490\.00/);
      const status = await eventually(async () => {
        const s = await clientDoc("client-1");
        return s.subscriptionStatus === "active" && s.subscriptionStatus;
      });
      assert.equal(status, "active");
    });

test("a new client with a login gets a welcome email", async () => {
  await seed((db) => setDoc(doc(db, "clients", "client-9"), {
    tenantId: TENANT, primaryUserId: "u9", displayName: "Nomsa Dube",
    email: "nomsa@x.co", isDeleted: false,
  }));
  const mail = await eventually(() => mailDoc("welcome-client-9"));
  assert.equal(mail.message.subject, "Welcome to StrongBox, Nomsa");
});

// ---------------------------------------------------------------- rules

test("rules: clients book only through the functions; drivers work " +
    "only their confirmed jobs", async () => {
  await seed(async (db) => {
    await setDoc(doc(db, "storageUnits", "u9"), { tenantId: TENANT,
      clientId: "client-1", status: "inStorage", isDeleted: false });
    await setDoc(doc(db, "jobs", "j9"), { tenantId: TENANT, type: "pickup",
      clientId: "client-1", driverId: "driver", status: "pendingConfirmation",
      storageUnitIds: [], isDeleted: false });
    await setDoc(doc(db, "jobs", "j10"), { tenantId: TENANT, type: "pickup",
      clientId: "client-1", driverId: "driver", status: "assigned",
      storageUnitIds: [], isDeleted: false });
  });
  const client = env.authenticatedContext("client").firestore();
  await assertFails(setDoc(doc(client, "jobs", "mine"), {
    tenantId: TENANT, type: "delivery", clientId: "client-1",
    status: "scheduled", driverId: null,
  }));
  await assertFails(updateDoc(doc(client, "storageUnits", "u9"),
      { status: "pendingDelivery", jobId: "x", updatedAt: serverTimestamp() }));

  const driver = env.authenticatedContext("driver").firestore();
  // Not confirmed yet — hands off.
  await assertFails(updateDoc(doc(driver, "jobs", "j9"),
      { status: "inProgress", updatedAt: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(driver, "jobs", "j10"),
      { status: "inProgress", departedAt: serverTimestamp(),
        updatedAt: serverTimestamp() }));
  // Can't hand the job to someone else or re-price it.
  await assertFails(updateDoc(doc(driver, "jobs", "j10"),
      { driverId: "someone-else" }));
  await assertFails(updateDoc(doc(driver, "jobs", "j10"),
      { onceOffZar: 0, updatedAt: serverTimestamp() }));
});

test("rules: clients add and remove packing photos only while packing",
    async () => {
  await seed(async (db) => {
    await setDoc(doc(db, "storageUnits", "pack-1"), { tenantId: TENANT,
      clientId: "client-1", status: "pendingPickup", photoIds: [],
      isDeleted: false });
    await setDoc(doc(db, "storageUnits", "stored-1"), { tenantId: TENANT,
      clientId: "client-1", status: "inStorage", photoIds: [],
      isDeleted: false });
  });
  const client = env.authenticatedContext("client").firestore();
  const photo = (unitId, extra = {}) => ({ tenantId: TENANT,
    storageUrl: "https://x", storagePath: "p", type: "interior",
    entityType: "storageUnit", entityId: unitId, jobId: null,
    uploadedBy: "client", isDeleted: false, ...extra });

  await assertSucceeds(setDoc(doc(client, "photos", "ph-1"), photo("pack-1")));
  // What the app sends: photos first, on a unit with no description yet.
  await assertSucceeds(updateDoc(doc(client, "storageUnits", "pack-1"),
      { photoIds: ["ph-1"], updatedAt: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(client, "storageUnits", "pack-1"),
      { description: "Boots", updatedAt: serverTimestamp() }));
  await assertSucceeds(updateDoc(doc(client, "photos", "ph-1"),
      { isDeleted: true, deletedAt: serverTimestamp() }));
  // Not the unit's status, label or price, and not once it's with us.
  await assertFails(updateDoc(doc(client, "storageUnits", "pack-1"),
      { status: "inStorage" }));
  await assertFails(updateDoc(doc(client, "storageUnits", "pack-1"),
      { monthlyRateZar: 1 }));
  await assertFails(setDoc(doc(client, "photos", "ph-2"), photo("stored-1")));
  await assertFails(updateDoc(doc(client, "storageUnits", "stored-1"),
      { photoIds: ["x"], updatedAt: serverTimestamp() }));
  // Only as themselves, only packing photo types.
  await assertFails(setDoc(doc(client, "photos", "ph-3"),
      photo("pack-1", { uploadedBy: "driver" })));
  await assertFails(setDoc(doc(client, "photos", "ph-4"),
      photo("pack-1", { type: "signature" })));
});

test("rules: a client sees only their own photos", async () => {
  const photo = (entityId, uploadedBy) => ({ tenantId: TENANT,
    storageUrl: "https://x", storagePath: "p", type: "exterior",
    entityType: "storageUnit", entityId, jobId: null, uploadedBy,
    isDeleted: false });
  await seed(async (db) => {
    await setDoc(doc(db, "clients", "client-2"), { tenantId: TENANT,
      primaryUserId: "other", displayName: "Oz", isDeleted: false });
    await setDoc(doc(db, "storageUnits", "mine-1"), { tenantId: TENANT,
      clientId: "client-1", status: "inStorage", isDeleted: false });
    await setDoc(doc(db, "storageUnits", "theirs-1"), { tenantId: TENANT,
      clientId: "client-2", status: "inStorage", isDeleted: false });
    await setDoc(doc(db, "jobs", "job-mine"), { tenantId: TENANT,
      type: "pickup", clientId: "client-1", driverId: "driver",
      status: "completed", storageUnitIds: ["mine-1"], isDeleted: false });
    await setDoc(doc(db, "photos", "p-mine"), photo("mine-1", "driver"));
    await setDoc(doc(db, "photos", "p-job"), photo("job-mine", "driver"));
    await setDoc(doc(db, "photos", "p-theirs"), photo("theirs-1", "driver"));
  });
  const client = env.authenticatedContext("client").firestore();
  const of = (db, entityId) => getDocs(query(collection(db, "photos"),
      where("entityId", "==", entityId), where("isDeleted", "==", false)));

  // The queries the app runs: a unit's photos, an order's photos.
  assert.equal((await assertSucceeds(of(client, "mine-1"))).size, 1);
  assert.equal((await assertSucceeds(of(client, "job-mine"))).size, 1);
  await assertSucceeds(getDoc(doc(client, "photos", "p-mine")));
  // Someone else's — by id, by unit, or by listing everything.
  await assertFails(getDoc(doc(client, "photos", "p-theirs")));
  await assertFails(of(client, "theirs-1"));
  await assertFails(getDocs(collection(client, "photos")));
  // Staff see them all.
  const driver = env.authenticatedContext("driver").firestore();
  assert.equal((await assertSucceeds(of(driver, "theirs-1"))).size, 1);
  const admin = env.authenticatedContext("admin").firestore();
  assert.equal(
      (await assertSucceeds(getDocs(collection(admin, "photos")))).size, 3);
});

test("rules: a driver only moves the units on their own job", async () => {
  await seed(async (db) => {
    await setDoc(doc(db, "users", "driver-2"), { tenantId: TENANT,
      role: "driver", name: "Dan", isDeleted: false });
    await setDoc(doc(db, "jobs", "job-a"), { tenantId: TENANT,
      type: "pickup", clientId: "client-1", driverId: "driver",
      status: "inProgress", storageUnitIds: ["unit-a"], isDeleted: false });
    await setDoc(doc(db, "storageUnits", "unit-a"), { tenantId: TENANT,
      clientId: "client-1", status: "pendingPickup", jobId: "job-a",
      monthlyRateZar: 295, priceKey: "medium", photoIds: [],
      isDeleted: false });
    await setDoc(doc(db, "storageUnits", "unit-free"), { tenantId: TENANT,
      clientId: "client-1", status: "inStorage", jobId: null,
      monthlyRateZar: 295, isDeleted: false });
    await setDoc(doc(db, "items", "item-1"), { tenantId: TENANT,
      clientId: "client-1", boxId: "unit-a", isDeleted: false });
    await setDoc(doc(db, "qrCodes", "SBX-0001-A1"), { tenantId: TENANT,
      isLinked: false });
  });
  const driver = env.authenticatedContext("driver").firestore();
  const stamp = { updatedAt: serverTimestamp() };

  // The scan, a photo, a condition note.
  await assertSucceeds(updateDoc(doc(driver, "storageUnits", "unit-a"),
      { status: "inTransit", condition: "good", ...stamp }));
  await assertSucceeds(updateDoc(doc(driver, "storageUnits", "unit-a"),
      { photoIds: ["ph-1"], ...stamp }));
  // Never the owner, the size or the rate; never a made-up status.
  await assertFails(updateDoc(doc(driver, "storageUnits", "unit-a"),
      { clientId: "client-2", ...stamp }));
  await assertFails(updateDoc(doc(driver, "storageUnits", "unit-a"),
      { monthlyRateZar: 1, ...stamp }));
  await assertFails(updateDoc(doc(driver, "storageUnits", "unit-a"),
      { priceKey: "small", ...stamp }));
  await assertFails(updateDoc(doc(driver, "storageUnits", "unit-a"),
      { status: "archived", ...stamp }));
  await assertFails(updateDoc(doc(driver, "storageUnits", "unit-a"),
      { isDeleted: true, ...stamp }));
  // Nothing is created or hard-deleted from a driver login.
  await assertFails(deleteDoc(doc(driver, "storageUnits", "unit-a")));
  await assertFails(setDoc(doc(driver, "storageUnits", "new-1"), {
    tenantId: TENANT, clientId: "client-1", status: "inStorage" }));
  // Units not on one of their jobs are out of reach.
  await assertFails(updateDoc(doc(driver, "storageUnits", "unit-free"),
      { status: "delivered", ...stamp }));
  const other = env.authenticatedContext("driver-2").firestore();
  await assertFails(updateDoc(doc(other, "storageUnits", "unit-a"),
      { status: "inStorage", ...stamp }));
  // Items and QR codes are read-only to drivers.
  await assertFails(updateDoc(doc(driver, "items", "item-1"),
      { description: "x" }));
  await assertFails(deleteDoc(doc(driver, "items", "item-1")));
  await assertFails(updateDoc(doc(driver, "qrCodes", "SBX-0001-A1"),
      { isLinked: true, storageUnitId: "unit-a", linkedBy: "driver" }));
  await assertSucceeds(getDoc(doc(driver, "qrCodes", "SBX-0001-A1")));
  // Admins don't hard-delete either.
  const admin = env.authenticatedContext("admin").firestore();
  await assertFails(deleteDoc(doc(admin, "storageUnits", "unit-a")));
  await assertSucceeds(updateDoc(doc(admin, "storageUnits", "unit-a"),
      { monthlyRateZar: 300, ...stamp }));
});

test("rules: a driver works a job in order and never skips the signature",
    async () => {
      const job = (status, fields) => ({ tenantId: TENANT, type: "pickup",
        clientId: "client-1", driverId: "driver", status,
        storageUnitIds: ["a", "b"], scannedUnitIds: [], receivedUnitIds: [],
        handedOverUnitIds: [], isDeleted: false, ...fields });
      await seed(async (db) => {
        await setDoc(doc(db, "jobs", "fresh"), job("assigned"));
        await setDoc(doc(db, "jobs", "pickup"), job("inProgress"));
        await setDoc(doc(db, "jobs", "delivery"),
            job("inProgress", { type: "delivery" }));
        await setDoc(doc(db, "jobs", "done"), job("completed",
            { scannedUnitIds: ["a", "b"], receivedUnitIds: ["a", "b"] }));
        await setDoc(doc(db, "jobs", "gone"), job("cancelled"));
      });
      const driver = env.authenticatedContext("driver").firestore();
      const stamp = { updatedAt: serverTimestamp() };
      const sign = { clientSignatureUrl: "https://sig",
        clientConfirmMethod: "signature" };

      // No jumping to the end, no reopening, no touching a cancelled job.
      await assertFails(updateDoc(doc(driver, "jobs", "fresh"),
          { status: "completed", ...sign, ...stamp }));
      await assertFails(updateDoc(doc(driver, "jobs", "fresh"),
          { status: "collected", ...sign, ...stamp }));
      await assertFails(updateDoc(doc(driver, "jobs", "done"),
          { status: "inProgress", ...stamp }));
      await assertFails(updateDoc(doc(driver, "jobs", "gone"),
          { status: "inProgress", ...stamp }));
      // The manifest is not theirs to change.
      await assertFails(updateDoc(doc(driver, "jobs", "pickup"),
          { storageUnitIds: ["a"], ...stamp }));

      // Pickup: not collected until every unit is scanned or written off,
      // and the client has signed.
      await assertSucceeds(updateDoc(doc(driver, "jobs", "pickup"),
          { scannedUnitIds: ["a"], ...stamp }));
      await assertFails(updateDoc(doc(driver, "jobs", "pickup"),
          { status: "collected", ...sign, ...stamp }));
      await assertSucceeds(updateDoc(doc(driver, "jobs", "pickup"),
          { notCollectedUnitIds: ["b"], ...stamp }));
      await assertFails(updateDoc(doc(driver, "jobs", "pickup"),
          { status: "collected", ...stamp })); // no signature
      await assertFails(updateDoc(doc(driver, "jobs", "pickup"),
          { status: "completed", ...sign, ...stamp })); // not received
      // The contract: the client's signature and the driver's
      // countersignature, and a photo of every box collected.
      const contract = { ...sign, clientSignedAt: serverTimestamp(),
        clientSignedOn: "driverPhone", driverSignatureUrl: "https://drv",
        driverSignedAt: serverTimestamp(), driverSignerName: "Sipho" };
      await assertFails(updateDoc(doc(driver, "jobs", "pickup"),
          { status: "collected", collectedAt: serverTimestamp(), ...sign,
            photographedUnitIds: ["a"], ...stamp })); // not countersigned
      await assertFails(updateDoc(doc(driver, "jobs", "pickup"),
          { status: "collected", collectedAt: serverTimestamp(), ...contract,
            ...stamp })); // box "a" has no photo
      await assertSucceeds(updateDoc(doc(driver, "jobs", "pickup"),
          { photographedUnitIds: ["a"], ...stamp }));
      await assertSucceeds(updateDoc(doc(driver, "jobs", "pickup"),
          { status: "collected", collectedAt: serverTimestamp(), ...contract,
            ...stamp }));
      // Completed once what was collected is received at the facility.
      await assertFails(updateDoc(doc(driver, "jobs", "pickup"),
          { status: "completed", ...stamp }));
      await assertSucceeds(updateDoc(doc(driver, "jobs", "pickup"),
          { status: "completed", receivedUnitIds: ["a"],
            completedAt: serverTimestamp(), ...stamp }));

      // Delivery: completed only once every unit is handed over and signed.
      await assertFails(updateDoc(doc(driver, "jobs", "delivery"),
          { status: "completed", handedOverUnitIds: ["a"], ...sign,
            ...stamp }));
      await assertFails(updateDoc(doc(driver, "jobs", "delivery"),
          { status: "collected", handedOverUnitIds: ["a", "b"], ...sign,
            ...stamp }));
      await assertSucceeds(updateDoc(doc(driver, "jobs", "delivery"),
          { status: "completed", handedOverUnitIds: ["a", "b"], ...sign,
            completedAt: serverTimestamp(), ...stamp }));
    });

test("rules: a client's own-phone signature can't be forged or replaced " +
    "by the driver", async () => {
  const atDoor = { tenantId: TENANT, type: "pickup", clientId: "client-1",
    driverId: "driver", status: "inProgress", storageUnitIds: ["a"],
    scannedUnitIds: ["a"], photographedUnitIds: ["a"], receivedUnitIds: [],
    handedOverUnitIds: [], isDeleted: false };
  await seed(async (db) => {
    await setDoc(doc(db, "jobs", "open"), atDoor);
    await setDoc(doc(db, "jobs", "signed"), { ...atDoor,
      contractSentAt: new Date(), clientSignatureUrl: "https://client",
      clientSignedAt: new Date("2026-12-01T09:00:00Z"),
      clientSignedOn: "clientPhone", recipientName: "Thandi" });
  });
  const driver = env.authenticatedContext("driver").firestore();
  const stamp = { updatedAt: serverTimestamp() };
  // Sending the contract to the client's phone is the driver's to do...
  await assertSucceeds(updateDoc(doc(driver, "jobs", "open"),
      { contractSentAt: serverTimestamp(), ...stamp }));
  // ...but saying the client signed it there is not.
  await assertFails(updateDoc(doc(driver, "jobs", "open"),
      { clientSignatureUrl: "https://fake", clientSignedAt: serverTimestamp(),
        clientSignedOn: "clientPhone", ...stamp }));
  const finish = { status: "collected", collectedAt: serverTimestamp(),
    driverSignatureUrl: "https://drv", driverSignedAt: serverTimestamp(),
    driverSignerName: "Sipho", ...stamp };
  // Signed on the client's phone: the driver countersigns around it...
  await assertFails(updateDoc(doc(driver, "jobs", "signed"),
      { ...finish, clientSignatureUrl: "https://other",
        clientSignedOn: "driverPhone" }));
  await assertSucceeds(updateDoc(doc(driver, "jobs", "signed"), finish));
});

test("rules: audit events are written only in the writer's own name",
    async () => {
      const event = (actorId, extra = {}) => ({ tenantId: TENANT, actorId,
        actorRole: "client", action: "unitUpdated", entityType: "storageUnit",
        entityId: "u1", metadata: {}, timestamp: serverTimestamp(),
        ...extra });
      const client = env.authenticatedContext("client").firestore();
      await assertSucceeds(addDoc(collection(client, "auditEvents"),
          event("client")));
      await assertFails(addDoc(collection(client, "auditEvents"),
          event("admin")));
      await assertFails(addDoc(collection(client, "auditEvents"),
          event("system")));
      await assertFails(addDoc(collection(client, "auditEvents"),
          event("client", { tenantId: "another-tenant" })));
      await assertFails(getDocs(collection(client, "auditEvents")));
    });

test("rules: sign-up makes one fresh client record, and only that",
    async () => {
      const profile = { tenantId: TENANT, role: "client", name: "Nia",
        email: "nia@x.co", clientId: null, isDeleted: false, fcmTokens: [] };
      const record = (fields) => ({ tenantId: TENANT, primaryUserId: "new",
        displayName: "Nia", email: "nia@x.co", subscriptionStatus: "incomplete",
        subscriptionId: null, stripeCustomerId: null, closure: null,
        isActive: true, isDeleted: false, ...fields });
      const fresh = env.authenticatedContext("new").firestore();

      // Nobody signs up as staff, or into another tenant.
      await assertFails(setDoc(doc(fresh, "users", "new"),
          { ...profile, role: "admin" }));
      await assertFails(setDoc(doc(fresh, "users", "new"),
          { ...profile, tenantId: "another-tenant" }));
      await assertSucceeds(setDoc(doc(fresh, "users", "new"), profile));

      // The record must be theirs and carry no billing state.
      await assertFails(setDoc(doc(fresh, "clients", "c-new"),
          record({ subscriptionStatus: "active" })));
      await assertFails(setDoc(doc(fresh, "clients", "c-new"),
          record({ primaryUserId: "client" })));
      await assertFails(setDoc(doc(fresh, "clients", "c-new"),
          record({ closure: { status: "closed" } })));
      await assertSucceeds(setDoc(doc(fresh, "clients", "c-new"), record()));
      await assertSucceeds(updateDoc(doc(fresh, "users", "new"),
          { clientId: "c-new" }));
      await assertSucceeds(getDoc(doc(fresh, "clients", "c-new")));

      // One record per login; and it can't be handed over or re-statused.
      await assertFails(setDoc(doc(fresh, "clients", "c-second"), record()));
      await assertFails(updateDoc(doc(fresh, "clients", "c-new"),
          { primaryUserId: "client" }));
      await assertFails(updateDoc(doc(fresh, "clients", "c-new"),
          { subscriptionStatus: "active" }));
      await assertSucceeds(updateDoc(doc(fresh, "clients", "c-new"),
          { phone: "0820000000" }));
      // Another client's record stays closed to them.
      await assertFails(getDoc(doc(fresh, "clients", "client-1")));
      // A driver can't create client records at all.
      const driver = env.authenticatedContext("driver").firestore();
      await assertFails(setDoc(doc(driver, "clients", "c-drv"),
          record({ primaryUserId: "driver" })));
    });

test("rules: only admins address notifications to people", async () => {
  const client = env.authenticatedContext("client").firestore();
  await assertFails(addDoc(collection(client, "notifications"), {
    tenantId: TENANT, type: "systemAlert", title: "x", body: "y",
    userId: "driver", isRead: false,
  }));
  await assertFails(addDoc(collection(client, "notifications"), {
    tenantId: TENANT, type: "jobAssigned", title: "x", body: "y",
    userId: null, isRead: false,
  }));
  // Not even a plain alert to the admins — it would be pushed to them all.
  await assertFails(addDoc(collection(client, "notifications"), {
    tenantId: TENANT, type: "systemAlert", title: "Account deletion",
    body: "requested", userId: null, isRead: false,
  }));
  const driver = env.authenticatedContext("driver").firestore();
  await assertFails(addDoc(collection(driver, "notifications"), {
    tenantId: TENANT, type: "systemAlert", title: "x", body: "y",
    userId: null, isRead: false,
  }));
  const admin = env.authenticatedContext("admin").firestore();
  await assertSucceeds(addDoc(collection(admin, "notifications"), {
    tenantId: TENANT, type: "directMessage", title: "Gate code",
    body: "4410", userId: "driver", isRead: false,
  }));
});

test("rules: recipients can only mark notifications read", async () => {
  await seed((db) => setDoc(doc(db, "notifications", "n1"), {
    tenantId: TENANT, type: "jobAssigned", title: "t", body: "b",
    userId: "driver", isRead: false,
  }));
  const driver = env.authenticatedContext("driver").firestore();
  await assertSucceeds(updateDoc(doc(driver, "notifications", "n1"),
      { isRead: true, readAt: serverTimestamp() }));
  await assertFails(updateDoc(doc(driver, "notifications", "n1"),
      { title: "changed" }));
  const other = env.authenticatedContext("other").firestore();
  await assertFails(updateDoc(doc(other, "notifications", "n1"),
      { isRead: true }));
});

test("rules: admins settle open invoices, nobody edits amounts", async () => {
  const invoice = {
    tenantId: TENANT, clientId: "client-1", amount: 490, status: "open",
    reference: "INV-1", isDeleted: false,
  };
  await seed((db) => setDoc(doc(db, "invoices", "i1"), invoice));
  const admin = env.authenticatedContext("admin").firestore();
  const client = env.authenticatedContext("client").firestore();

  await assertFails(updateDoc(doc(client, "invoices", "i1"),
      { status: "paid" }));
  await assertFails(updateDoc(doc(admin, "invoices", "i1"),
      { amount: 1 }));
  await assertFails(setDoc(doc(admin, "invoices", "i2"), invoice));
  await assertSucceeds(updateDoc(doc(admin, "invoices", "i1"), {
    status: "paid", paidBy: "admin", paymentNote: "EFT",
    paidAt: serverTimestamp(), updatedAt: serverTimestamp(),
  }));
  // Settled is final.
  await assertFails(updateDoc(doc(admin, "invoices", "i1"),
      { status: "voided" }));
});

test("rules: only admins read payments, and nobody writes them", async () => {
  const payment = { tenantId: TENANT, clientId: "client-1", amount: 490,
    outcome: "applied" };
  await seed((db) => setDoc(doc(db, "payments", "INV-1-abc"), payment));
  const admin = env.authenticatedContext("admin").firestore();
  const client = env.authenticatedContext("client").firestore();

  await assertSucceeds(getDoc(doc(admin, "payments", "INV-1-abc")));
  await assertFails(getDoc(doc(client, "payments", "INV-1-abc")));
  await assertFails(setDoc(doc(admin, "payments", "INV-2-abc"), payment));
  await assertFails(setDoc(doc(client, "payments", "INV-2-abc"), payment));
  await assertFails(updateDoc(doc(admin, "payments", "INV-1-abc"),
      { outcome: "alreadySettled" }));
});

test("rules: payment instructions are part of the public tenant doc",
    async () => {
      const admin = env.authenticatedContext("admin").firestore();
      const settings = {
        tenantId: TENANT, name: "StrongBox", contactPhone: "0719090839",
        contactEmail: "hi@x.co", serviceArea: "Cape Town", address: {},
        morning: {}, afternoon: {}, evening: {},
        paymentInstructions: "FNB · Acc 620 · Branch 250655",
        updatedBy: "admin", updatedAt: serverTimestamp(),
      };
      await assertSucceeds(setDoc(doc(admin, "tenants", TENANT), settings));
      await assertFails(setDoc(doc(admin, "tenants", TENANT), {
        ...settings, paymentInstructions: "x".repeat(501),
      }));
    });

// --------------------------------------------------------------- helpers

async function notificationsAll() {
  return read(async (db) => {
    const snap = await getDocs(collection(db, "notifications"));
    return snap.docs.map((d) => ({ id: d.id, ...d.data() }));
  });
}

async function mailDoc(id) {
  return read(async (db) => {
    const snap = await getDoc(doc(db, "mail", id));
    return snap.exists() ? snap.data() : null;
  });
}

async function clientDoc(id) {
  return read(async (db) => {
    return (await getDoc(doc(db, "clients", id))).data();
  });
}

test("rules: only admins read email status; nobody writes it", async () => {
  await seed((db) => setDoc(doc(db, "mail", "invite-x-1"), {
    to: "dee@x.co", message: { subject: "Invite" },
    delivery: { state: "SUCCESS" },
  }));
  const admin = env.authenticatedContext("admin").firestore();
  const driver = env.authenticatedContext("driver").firestore();
  await assertSucceeds(getDoc(doc(admin, "mail", "invite-x-1")));
  await assertFails(getDoc(doc(driver, "mail", "invite-x-1")));
  await assertFails(setDoc(doc(admin, "mail", "m2"),
      { to: "a@b.co", message: { subject: "spoof" } }));
});

test("rules: admins manage vehicles, drivers can see them", async () => {
  const vehicle = {
    tenantId: TENANT, type: "bakkie", name: "Bakkie 1",
    registration: "CA 123-456", status: "available", isDeleted: false,
  };
  const admin = env.authenticatedContext("admin").firestore();
  const driver = env.authenticatedContext("driver").firestore();
  const client = env.authenticatedContext("client").firestore();

  await assertSucceeds(setDoc(doc(admin, "vehicles", "v1"), vehicle));
  await assertSucceeds(getDoc(doc(driver, "vehicles", "v1")));
  await assertFails(getDoc(doc(client, "vehicles", "v1")));
  await assertFails(updateDoc(doc(driver, "vehicles", "v1"),
      { status: "maintenance" }));
  await assertFails(setDoc(doc(admin, "vehicles", "v2"),
      { ...vehicle, type: "spaceship" }));
  await assertFails(setDoc(doc(admin, "vehicles", "v3"),
      { ...vehicle, registration: "" }));
  await assertSucceeds(updateDoc(doc(admin, "vehicles", "v1"),
      { isDeleted: true }));
});
