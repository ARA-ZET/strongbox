/**
 * Changing a pickup before the client signs for it — the `amendPickup`
 * callable.
 *
 * What a client books is an estimate; what is stored (and billed) is what
 * is agreed at the door. So until the signature, the items on a pickup can
 * be added to, removed or re-sized:
 *
 *   - the client, in their own app, until the driver arrives;
 *   - the driver, at the door (arrived, not yet signed);
 *   - an admin, any time before the signature.
 *
 * The client then signs the contract for the final list and its monthly
 * price (on the driver's phone or their own — src/contract.js), and that
 * is what the sign-off invoice bills (src/billing.js). A change after the
 * contract was sent or signed resets it, to be signed again. Prices never
 * come from the request: boxes and listed items take the price list's
 * rate, and an item that is not on the list is
 * priced from its size (`measuredItem`: Rand per m³ per month, no minimum —
 * src/volume.js). The client gives the size of their own items; at the
 * door the driver can re-measure any loose item (`remeasure`), which
 * reprices it by its real size.
 *
 * Like booking, this runs here because clients can't write jobs and drivers
 * can't create units or set rates (firestore.rules).
 */
const { HttpsError } = require("firebase-functions/v2/https");
const { FieldValue } = require("firebase-admin/firestore");
const logger = require("firebase-functions/logger");

const { COL, NOTIFY } = require("./constants");
const { freshUnitCodes } = require("./qr");
const { catalogFrom, MAX_UNITS, MAX_PER_ITEM } = require("./booking");
const { jobRef } = require("./references");
const { measuredPrice, sizedRate, sizedLabel, sizedSides, sizedUnit,
  baseLabel, MAX_SIDE_CM } = require("./volume");

/** gRPC ALREADY_EXISTS — a QR code taken between check and write. */
const ALREADY_EXISTS = 6;
const MAX_MEASURED = 20;
/**
 * A pickup's contract fields, cleared when its items change (a signature
 * applies to the list it was given for). onJobUpdated tells the client.
 */
const CONTRACT_RESET = Object.freeze({
  contractSentAt: null,
  clientSignatureUrl: null,
  clientConfirmMethod: null,
  clientSignedAt: null,
  clientSignedOn: null,
  recipientName: null,
  driverSignatureUrl: null,
  driverSignedAt: null,
  driverSignerName: null,
});
/** Job statuses before the driver sets off. */
const NOT_STARTED = new Set(["pendingConfirmation", "scheduled", "assigned"]);

function bad(message) {
  return new HttpsError("invalid-argument", message);
}

/**
 * Who may change [job] now, as what. Pure.
 * @param {object|undefined} job
 * @param {{uid: string, role: string, clientId?: string}} caller
 * @return {"client"|"driver"|"admin"}
 * @throws {HttpsError}
 */
function amendRole(job, caller) {
  const mine = caller.role === "admin" ||
    (caller.role === "client" && job && job.clientId === caller.clientId) ||
    (caller.role === "driver" && job && job.driverId === caller.uid);
  if (!job || job.isDeleted || !mine) {
    throw new HttpsError("not-found", "We couldn't find that pickup.");
  }
  if (job.type !== "pickup") {
    throw new HttpsError("failed-precondition",
        "Only a pickup's items can be changed.");
  }
  if (job.status === "cancelled") {
    throw new HttpsError("failed-precondition", "This pickup was cancelled.");
  }
  if (job.status !== "inProgress" && !NOT_STARTED.has(job.status)) {
    throw new HttpsError("failed-precondition",
        "This pickup is already signed for — contact us to change what " +
        "is stored.");
  }
  if (caller.role === "client" && job.arrivedAt) {
    throw new HttpsError("failed-precondition",
        "Your driver has arrived — ask them to update the items with you.");
  }
  if (caller.role === "driver" &&
      (job.status !== "inProgress" || !job.arrivedAt)) {
    throw new HttpsError("failed-precondition",
        "Check in as arrived before changing the items.");
  }
  return caller.role;
}

/**
 * Validates a change to [job]'s items and returns what to write. Pure.
 * @param {object} data { add?: {boxes?, loose?, measured?}, remove?: string[],
 *   resize?: [{unitId, priceKey}],
 *   remeasure?: [{unitId, lengthCm, widthCm, heightCm}] (driver / admin) }
 * @param {object} catalog from catalogFrom()
 * @param {object} job
 * @param {Map<string, object>} units the job's unit docs, by id
 * @param {"client"|"driver"|"admin"} role
 * @return {{add: Array<object>, remove: string[],
 *   resize: Array<{unitId: string, fields: object}>,
 *   remeasure: Array<{unitId: string, fields: object}>}}
 */
function planAmendment(data, catalog, job, units, role) {
  const manifest = new Set(job.storageUnitIds || []);
  const gone = new Set(job.notCollectedUnitIds || []);
  const adding = data.add || {};
  const counts = (raw) => {
    if (raw == null) return {};
    if (typeof raw !== "object" || Array.isArray(raw)) {
      throw bad("Items must be counts per item.");
    }
    return raw;
  };

  // ---- add: listed boxes and items at the list price
  const add = [];
  const listed = (entries, list, name, type) => {
    for (const [id, rawCount] of Object.entries(entries)) {
      const count = Number(rawCount);
      if (!Number.isInteger(count) || count < 0 || count > MAX_PER_ITEM) {
        throw bad(`Quantity for "${id}" must be 0–${MAX_PER_ITEM}.`);
      }
      if (count === 0) continue;
      const item = list.find((entry) => entry.id === id);
      if (!item || item.active === false || !(item.monthlyZar > 0)) {
        throw bad(`"${id}" isn't on the price list any more.`);
      }
      for (let i = 0; i < count; i++) {
        add.push({ priceKey: id, monthlyRateZar: item.monthlyZar, type,
          label: item[name] });
      }
    }
  };
  listed(counts(adding.boxes), catalog.boxes, "label", "closed");
  listed(counts(adding.loose), catalog.looseItems, "name", "open");

  // ---- add: anything else, priced by the size measured at the door
  const measured = adding.measured == null ? [] : adding.measured;
  if (!Array.isArray(measured) || measured.length > MAX_MEASURED) {
    throw bad(`Add up to ${MAX_MEASURED} measured items at a time.`);
  }
  if (measured.length > 0) {
    const rate = sizedRate(catalog);
    for (const raw of measured) {
      const label = sizedLabel(raw);
      add.push(sizedUnit(label, sizedSides(raw, label), rate));
    }
  }

  // ---- remove
  const remove = [...new Set(Array.isArray(data.remove) ?
    data.remove.filter((id) => typeof id === "string") : [])];
  for (const id of remove) {
    const unit = units.get(id);
    if (!manifest.has(id) || !unit || gone.has(id)) {
      throw bad("One of those items isn't on this pickup.");
    }
    if (unit.status !== "pendingPickup" && unit.status !== "inTransit") {
      throw new HttpsError("failed-precondition",
          `${unit.label || "An item"} can't be removed any more.`);
    }
  }

  // ---- resize: a different box size or listed item, at its list price
  const resize = [];
  const seen = new Set(remove);
  for (const raw of Array.isArray(data.resize) ? data.resize : []) {
    const unitId = raw && raw.unitId;
    const unit = units.get(unitId);
    if (!manifest.has(unitId) || !unit || gone.has(unitId) ||
        seen.has(unitId)) {
      throw bad("One of those items isn't on this pickup.");
    }
    seen.add(unitId);
    if (unit.status !== "pendingPickup" && unit.status !== "inTransit") {
      throw new HttpsError("failed-precondition",
          `${unit.label || "An item"} can't be changed any more.`);
    }
    const box = catalog.boxes.find((b) => b.id === raw.priceKey);
    const loose = catalog.looseItems.find((i) => i.id === raw.priceKey);
    const item = box || loose;
    if (!item || item.active === false || !(item.monthlyZar > 0)) {
      throw bad("Choose a size from the price list.");
    }
    if (unit.priceKey === raw.priceKey) continue;
    resize.push({ unitId, fields: {
      priceKey: item.id,
      monthlyRateZar: item.monthlyZar,
      type: box ? "closed" : "open",
      label: box ? box.label : loose.name,
    } });
  }

  // ---- re-measure: a loose item's real size, measured at the door
  const remeasure = [];
  const sizes = Array.isArray(data.remeasure) ? data.remeasure : [];
  if (sizes.length > 0 && role === "client") {
    throw bad("Your driver checks sizes at pickup.");
  }
  if (sizes.length > MAX_MEASURED) {
    throw bad(`Re-measure up to ${MAX_MEASURED} items at a time.`);
  }
  const rate = sizes.length ? sizedRate(catalog) : null;
  for (const raw of sizes) {
    const unitId = raw && raw.unitId;
    const unit = units.get(unitId);
    if (!manifest.has(unitId) || !unit || gone.has(unitId) ||
        seen.has(unitId)) {
      throw bad("One of those items isn't on this pickup.");
    }
    seen.add(unitId);
    if (unit.status !== "pendingPickup" && unit.status !== "inTransit") {
      throw new HttpsError("failed-precondition",
          `${unit.label || "An item"} can't be changed any more.`);
    }
    if (unit.type === "closed" ||
        catalog.boxes.some((b) => b.id === unit.priceKey)) {
      throw bad("Boxes change size, not measurements — pick a box size.");
    }
    const name = baseLabel(unit);
    remeasure.push({ unitId,
      fields: sizedUnit(name, sizedSides(raw, name), rate) });
  }

  if (add.length === 0 && remove.length === 0 && resize.length === 0 &&
      remeasure.length === 0) {
    throw bad("Nothing to change.");
  }
  const left = [...manifest].filter((id) => !gone.has(id) &&
    !remove.includes(id)).length + add.length;
  if (left === 0) {
    throw new HttpsError("failed-precondition",
        "A pickup needs at least one item — cancel it instead.");
  }
  if (manifest.size + add.length > MAX_UNITS) {
    throw bad(`That's more than ${MAX_UNITS} items on one pickup — ` +
      "contact us and we'll plan it with you.");
  }
  return { add, remove, resize, remeasure };
}

/**
 * @param {FirebaseFirestore.Firestore} db
 */
function createAmend(db) {
  /**
   * data: { jobId, add?: { boxes?: {id: n}, loose?: {id: n},
   *   measured?: [{label, lengthCm, widthCm, heightCm}] },
   *   remove?: [unitId], resize?: [{unitId, priceKey}],
   *   remeasure?: [{unitId, lengthCm, widthCm, heightCm}] }
   * → { jobId, unitCount, monthlyZar, addedUnitIds }
   */
  async function amendPickup(request) {
    const uid = request.auth && request.auth.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
    const userSnap = await db.collection(COL.users).doc(uid).get();
    const user = userSnap.exists ? userSnap.data() : {};
    if (!userSnap.exists || user.isDeleted === true ||
        !["client", "driver", "admin"].includes(user.role)) {
      throw new HttpsError("permission-denied", "You can't change pickups.");
    }
    const caller = { uid, role: user.role, clientId: user.clientId };
    const data = request.data || {};
    const jobId = typeof data.jobId === "string" ? data.jobId : "";
    if (!jobId || jobId.includes("/")) {
      throw bad("Choose a pickup to change.");
    }
    const jobDoc = db.collection(COL.jobs).doc(jobId);

    // A fresh QR code taken between the check and the write fails the
    // transaction (create() never overwrites) — retry with new codes.
    let result;
    for (let attempt = 1; ; attempt++) {
      try {
        result = await db.runTransaction((txn) => amend(txn));
        break;
      } catch (error) {
        if (error.code !== ALREADY_EXISTS || attempt >= 3) throw error;
      }
    }

    async function amend(txn) {
      // All reads before any write.
      const jobSnap = await txn.get(jobDoc);
      const job = jobSnap.exists ? jobSnap.data() : undefined;
      const role = amendRole(job, caller);
      const ids = job.storageUnitIds || [];
      const unitSnaps = ids.length ? await txn.getAll(...ids.map((id) =>
        db.collection(COL.storageUnits).doc(id))) : [];
      const units = new Map(unitSnaps.filter((snap) => snap.exists)
          .map((snap) => [snap.id, snap.data()]));
      const priceList = await txn.get(
          db.collection(COL.priceLists).doc(job.tenantId));
      const plan = planAmendment(data,
          catalogFrom(priceList.exists ? priceList.data() : undefined),
          job, units, role);
      const codes = plan.add.length ?
        await freshUnitCodes(db, plan.add.length) : [];

      const now = FieldValue.serverTimestamp();
      // At the door the driver has the item in front of them: adding it is
      // collecting it. Its label is printed at the facility before it is
      // scanned into storage.
      const atDoor = role === "driver";
      const addedIds = [];
      plan.add.forEach((unit, i) => {
        const ref = db.collection(COL.storageUnits).doc();
        addedIds.push(ref.id);
        txn.set(ref, {
          tenantId: job.tenantId,
          clientId: job.clientId,
          qrCodeId: codes[i],
          ...unit,
          status: atDoor ? "inTransit" : "pendingPickup",
          jobId,
          addedBy: role,
          ...(atDoor ? { labelPending: true } : {}),
          photoIds: [],
          tags: [],
          isDeleted: false,
          createdAt: now,
          updatedAt: now,
        });
        txn.create(db.collection(COL.qrCodes).doc(codes[i]), {
          tenantId: job.tenantId,
          storageUnitId: ref.id,
          isLinked: true,
          source: "amendment",
          createdAt: now,
          linkedAt: now,
          linkedBy: uid,
        });
      });
      for (const id of plan.remove) {
        txn.update(db.collection(COL.storageUnits).doc(id),
            { status: "cancelled", jobId: null, updatedAt: now });
      }
      for (const change of [...plan.resize, ...plan.remeasure]) {
        txn.update(db.collection(COL.storageUnits).doc(change.unitId),
            { ...change.fields, updatedAt: now });
      }

      // Before the driver arrives a removed item simply leaves the booking;
      // at the door it stays on the manifest, marked not collected, so the
      // record shows what was booked and what was taken.
      const jobUpdate = { updatedAt: now };
      const started = job.status === "inProgress";
      if (addedIds.length) {
        jobUpdate.storageUnitIds = FieldValue.arrayUnion(...addedIds);
      }
      if (plan.remove.length && started) {
        jobUpdate.notCollectedUnitIds = FieldValue.arrayUnion(...plan.remove);
      }
      const scanned = new Set(job.scannedUnitIds || []);
      if (atDoor) addedIds.forEach((id) => scanned.add(id));
      plan.remove.forEach((id) => scanned.delete(id));
      if (atDoor || plan.remove.some((id) =>
        (job.scannedUnitIds || []).includes(id))) {
        jobUpdate.scannedUnitIds = [...scanned];
      }
      if (plan.remove.length && !started) {
        // arrayUnion and arrayRemove can't share a field in one update.
        jobUpdate.storageUnitIds = [
          ...ids.filter((id) => !plan.remove.includes(id)), ...addedIds];
      }
      // The contract covers exactly what was agreed: once the list
      // changes, an unsigned or signed one is reset and signed again.
      if (job.contractSentAt || job.clientSignedAt) {
        Object.assign(jobUpdate, CONTRACT_RESET);
      }
      txn.update(jobDoc, jobUpdate);

      // What the pickup comes to now.
      const removed = new Set([...plan.remove,
        ...(job.notCollectedUnitIds || [])]);
      const resized = new Map([...plan.resize, ...plan.remeasure]
          .map((c) => [c.unitId, c.fields]));
      let monthlyZar = plan.add.reduce((sum, u) => sum + u.monthlyRateZar, 0);
      let unitCount = plan.add.length;
      for (const id of ids) {
        if (removed.has(id) || !units.has(id)) continue;
        unitCount++;
        monthlyZar += Number((resized.get(id) || units.get(id))
            .monthlyRateZar) || 0;
      }

      txn.create(db.collection(COL.auditEvents).doc(), {
        tenantId: job.tenantId,
        actorId: uid,
        actorRole: role,
        action: "unitUpdated",
        entityType: "job",
        entityId: jobId,
        metadata: {
          change: "pickupAmended",
          added: addedIds,
          removed: plan.remove,
          resized: plan.resize.map((c) => c.unitId),
          remeasured: plan.remeasure.map((c) => c.unitId),
          unitCount,
          monthlyZar,
        },
        timestamp: now,
      });
      // Ops planned a vehicle and a slot around the booking — tell them
      // when the client changes it.
      if (role === "client") {
        const items = `${unitCount} ${unitCount === 1 ? "item" : "items"}`;
        const changed = `Now ${items} ` +
          `(${plan.add.length} added, ${plan.remove.length} removed, ` +
          `${plan.resize.length} re-sized).`;
        const alert = (fields) => txn.create(
            db.collection(COL.notifications).doc(), {
              tenantId: job.tenantId,
              type: NOTIFY.pickupChanged,
              priority: "high",
              entityType: "job",
              entityId: jobId,
              isRead: false,
              isDeleted: false,
              createdAt: now,
              ...fields,
            });
        alert({
          title: `Pickup ${jobRef(jobId, "pickup")} changed by the client`,
          body: `${changed} Check the vehicle still fits.`,
          userId: null,
        });
        // The driver already has it: they load what's on the list now.
        if (job.driverId) {
          alert({
            title: `Pickup ${jobRef(jobId, "pickup")} changed`,
            body: `${changed} The client updated their list.`,
            userId: job.driverId,
          });
        }
      }
      return { jobId, unitCount, monthlyZar, addedUnitIds: addedIds };
    }

    logger.info("Pickup amended", { jobId, by: caller.role,
      unitCount: result.unitCount });
    return result;
  }

  return { amendPickup };
}

module.exports = { createAmend, planAmendment, amendRole, measuredPrice,
  MAX_SIDE_CM, CONTRACT_RESET };
