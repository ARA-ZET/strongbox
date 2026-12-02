/**
 * Price changes for items already in storage — the `announcePriceChange`
 * admin callable.
 *
 * A new price list applies to new orders as soon as it is saved: each unit
 * records its rate when it is booked (`monthlyRateZar`). Items already
 * stored keep their rate until an admin sends a price notice from Admin →
 * Pricing. Then, per client, one formal notice (`priceNotices/{id}`, filed
 * as a PDF and emailed by src/filing.js) lists each item's current and new
 * rate and the day the new one starts, and each unit gets a `rateChange`
 * that billing applies from that day (src/billing.js buildInvoice):
 *
 *   higher rate  each item's first renewal at least PRICE_NOTICE_DAYS (30)
 *                days after the notice
 *   lower rate   each item's next renewal
 *
 * A change announced and then reversed before it starts is withdrawn (the
 * next notice says so). Items not billed yet, or with no recorded rate, are
 * left alone.
 */
const { HttpsError } = require("firebase-functions/v2/https");
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const logger = require("firebase-functions/logger");

const {
  COL, AUDIT, BILLABLE_STATUSES, PRICE_NOTICE_DAYS, SAST_OFFSET_MS,
} = require("./constants");
const { catalogFrom } = require("./booking");
const { addMonths, sastDayStart } = require("./billing");
const { monthlyFor, SIZED_KEY } = require("./volume");
const { clientRef, publicRef } = require("./references");

const DAY_MS = 24 * 60 * 60 * 1000;
/** Renewals are searched this many months ahead at most (100 years). */
const MAX_MONTHS = 1200;
/** Units a client can have re-priced in one notice (one transaction). */
const MAX_UNITS_PER_NOTICE = 200;

/** A Firestore Timestamp, a Date or nothing → Date | null. */
function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  return typeof value.toDate === "function" ? value.toDate() : null;
}

/**
 * The monthly rate the price list sets for [unit] today, or null when it
 * doesn't price it (no size, or a key that isn't on the list).
 * @param {object} unit storageUnits doc
 * @param {object} catalog from catalogFrom()
 * @return {number|null}
 */
function listRate(unit, catalog) {
  if (unit.priceKey === SIZED_KEY) {
    const m3 = Number(unit.volumeM3) || 0;
    const perM3 = catalog.measuredItem && catalog.measuredItem.perM3Zar;
    return m3 > 0 && perM3 > 0 ? monthlyFor(m3, perM3) : null;
  }
  const entry = catalog.boxes.find((b) => b.id === unit.priceKey) ||
    catalog.looseItems.find((i) => i.id === unit.priceKey);
  return entry && entry.monthlyZar > 0 ? entry.monthlyZar : null;
}

/**
 * The first renewal of [unit] on or after [day]: its next one
 * (`billedThrough`) or a later one, counted in whole months from the day
 * its cycle began. Null for a unit never billed.
 * @param {object} unit
 * @param {Date} day
 * @return {Date|null}
 */
function renewalOnOrAfter(unit, day) {
  const billedThrough = toDate(unit.billedThrough);
  if (!billedThrough) return null;
  const billingStart = toDate(unit.billingStart) || billedThrough;
  const from = Math.max(billedThrough.getTime(), day.getTime());
  for (let months = 0; months <= MAX_MONTHS; months++) {
    const renewal = addMonths(billingStart, months);
    if (renewal.getTime() >= from) return renewal;
  }
  return null;
}

/**
 * When [newRate] starts for [unit], noticed at [now]: a higher rate at its
 * first renewal at least PRICE_NOTICE_DAYS days away, a lower one at its
 * next renewal.
 * @return {Date|null}
 */
function effectiveFrom(unit, newRate, now) {
  if (newRate > unit.monthlyRateZar) {
    const earliest = new Date(sastDayStart(now).getTime() +
      PRICE_NOTICE_DAYS * DAY_MS);
    return renewalOnOrAfter(unit, earliest);
  }
  return toDate(unit.billedThrough);
}

/**
 * What a price notice would change, per client. Pure.
 *
 * Each line: the unit, the rate it is billed at now (`oldRateZar`), the
 * rate the list sets (`newRateZar`) and the day it starts
 * (`effectiveFrom`). `withdrawn` lines cancel a change announced earlier
 * that the list has since reversed: the rate stays as it is.
 * @param {Array<object>} units storageUnits docs (with id)
 * @param {object} catalog from catalogFrom()
 * @param {Date} now
 * @return {Map<string, {lines: Array<object>}>} by clientId
 */
function planNotices(units, catalog, now) {
  const byClient = new Map();
  for (const unit of units) {
    if (unit.isDeleted || !BILLABLE_STATUSES.has(unit.status)) continue;
    if (!toDate(unit.billedThrough) || !(unit.monthlyRateZar > 0)) continue;
    const target = listRate(unit, catalog);
    if (target === null) continue;
    const pending = unit.rateChange && unit.rateChange.rateZar > 0 ?
      unit.rateChange.rateZar : null;
    const announced = pending !== null ? pending : unit.monthlyRateZar;
    if (target === announced) continue;

    const base = {
      unitId: unit.id,
      qrCodeId: unit.qrCodeId || "",
      label: unit.label || "",
      oldRateZar: unit.monthlyRateZar,
      newRateZar: target,
    };
    let line;
    if (target === unit.monthlyRateZar) {
      // Announced, then reversed before it started.
      line = { ...base, effectiveFrom: null, withdrawn: true,
        announcedRateZar: pending };
    } else {
      const from = effectiveFrom(unit, target, now);
      if (!from) continue;
      line = { ...base, effectiveFrom: from, withdrawn: false };
    }
    if (!byClient.has(unit.clientId)) {
      byClient.set(unit.clientId, { lines: [] });
    }
    byClient.get(unit.clientId).lines.push(line);
  }
  for (const plan of byClient.values()) {
    plan.lines.sort((a, b) => a.qrCodeId.localeCompare(b.qrCodeId));
  }
  return byClient;
}

/**
 * A client's notice: its lines plus what they pay a month for those items
 * now and once every change has started, the earliest start, and whether
 * it raises or lowers prices.
 * @param {{lines: Array<object>}} plan
 * @return {object}
 */
function summarise(plan) {
  const changes = plan.lines.filter((line) => !line.withdrawn);
  const sum = (key) => plan.lines.reduce((t, line) => t + line[key], 0);
  const starts = changes.map((line) => line.effectiveFrom.getTime());
  const up = changes.some((line) => line.newRateZar > line.oldRateZar);
  const down = changes.some((line) => line.newRateZar < line.oldRateZar);
  return {
    lines: plan.lines,
    currentMonthlyZar: sum("oldRateZar"),
    newMonthlyZar: sum("newRateZar"),
    effectiveFrom: starts.length ? new Date(Math.min(...starts)) : null,
    direction: up && down ? "mixed" : up ? "increase" :
      down ? "decrease" : "withdrawn",
  };
}

/** "PN-20261202-7K3QX9-4F" — a notice's reference. */
function noticeReference(clientId, noticeId, now) {
  const local = new Date(now.getTime() + SAST_OFFSET_MS);
  const day = local.toISOString().slice(0, 10).replace(/-/g, "");
  return `PN-${day}-${clientRef(clientId).slice(3)}-` +
    publicRef("PN", noticeId).slice(-2);
}

/**
 * @param {FirebaseFirestore.Firestore} db
 */
function createRepricing(db) {
  async function requireAdmin(request) {
    const uid = request.auth && request.auth.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
    const me = await db.collection(COL.users).doc(uid).get();
    if (!me.exists || me.get("role") !== "admin" || me.get("isDeleted")) {
      throw new HttpsError("permission-denied",
          "Only admins can change prices.");
    }
    return { uid, tenantId: me.get("tenantId") };
  }

  async function catalogFor(tenantId) {
    const list = await db.collection(COL.priceLists).doc(tenantId).get();
    return catalogFrom(list.exists ? list.data() : undefined);
  }

  /**
   * Writes one client's notice and the units' `rateChange`, re-planned
   * from the units as they are inside the transaction.
   * @return {Promise<string|null>} the notice id, or null (nothing changed)
   */
  async function sendNotice(tenantId, clientId, unitIds, catalog, now, uid) {
    const noticeRef = db.collection(COL.priceNotices).doc();
    return db.runTransaction(async (txn) => {
      const refs = unitIds.map((id) =>
        db.collection(COL.storageUnits).doc(id));
      const snaps = await txn.getAll(...refs);
      const units = snaps.filter((snap) => snap.exists)
          .map((snap) => ({ id: snap.id, ...snap.data() }))
          .filter((unit) => unit.clientId === clientId);
      const plan = planNotices(units, catalog, now).get(clientId);
      if (!plan || plan.lines.length === 0) return null;
      const notice = summarise(plan);
      const stamp = FieldValue.serverTimestamp();

      for (const line of notice.lines) {
        txn.update(db.collection(COL.storageUnits).doc(line.unitId), {
          rateChange: line.withdrawn ? FieldValue.delete() : {
            rateZar: line.newRateZar,
            effectiveFrom: Timestamp.fromDate(line.effectiveFrom),
            noticeId: noticeRef.id,
          },
          updatedAt: stamp,
        });
      }
      txn.create(noticeRef, {
        tenantId,
        clientId,
        reference: noticeReference(clientId, noticeRef.id, now),
        direction: notice.direction,
        noticeDays: PRICE_NOTICE_DAYS,
        lines: notice.lines.map((line) => ({
          ...line,
          effectiveFrom: line.effectiveFrom ?
            Timestamp.fromDate(line.effectiveFrom) : null,
        })),
        currentMonthlyZar: notice.currentMonthlyZar,
        newMonthlyZar: notice.newMonthlyZar,
        effectiveFrom: notice.effectiveFrom ?
          Timestamp.fromDate(notice.effectiveFrom) : null,
        issuedAt: Timestamp.fromDate(now),
        issuedBy: uid,
        isDeleted: false,
        createdAt: stamp,
      });
      txn.create(db.collection(COL.auditEvents).doc(), {
        tenantId,
        actorId: uid,
        actorRole: "admin",
        action: AUDIT.priceNoticeSent,
        entityType: "client",
        entityId: clientId,
        metadata: { noticeId: noticeRef.id, direction: notice.direction,
          units: notice.lines.length },
        timestamp: stamp,
      });
      return noticeRef.id;
    });
  }

  /**
   * data: { send?: boolean }. Without `send`, a preview of what a notice
   * would change; with it, sends one notice per affected client.
   * → { clients, items, increases, decreases, withdrawn, effectiveFrom,
   *     currentMonthlyZar, newMonthlyZar, sent }
   */
  async function announcePriceChange(request) {
    const { uid, tenantId } = await requireAdmin(request);
    const send = Boolean(request.data && request.data.send);
    const now = new Date();
    const catalog = await catalogFor(tenantId);
    const units = await db.collection(COL.storageUnits)
        .where("tenantId", "==", tenantId)
        .where("isDeleted", "==", false)
        .get();
    const plans = planNotices(
        units.docs.map((doc) => ({ id: doc.id, ...doc.data() })),
        catalog, now);

    const lines = [...plans.values()].flatMap((plan) => plan.lines);
    const changes = lines.filter((line) => !line.withdrawn);
    const starts = changes.map((line) => line.effectiveFrom.getTime());
    const summary = {
      clients: plans.size,
      items: lines.length,
      increases: changes.filter((l) => l.newRateZar > l.oldRateZar).length,
      decreases: changes.filter((l) => l.newRateZar < l.oldRateZar).length,
      withdrawn: lines.length - changes.length,
      effectiveFrom: starts.length ?
        new Date(Math.min(...starts)).toISOString() : null,
      currentMonthlyZar: lines.reduce((t, l) => t + l.oldRateZar, 0),
      newMonthlyZar: lines.reduce((t, l) => t + l.newRateZar, 0),
      sent: 0,
    };
    if (!send) return summary;

    for (const [clientId, plan] of plans) {
      const ids = plan.lines.map((line) => line.unitId)
          .slice(0, MAX_UNITS_PER_NOTICE);
      try {
        if (await sendNotice(tenantId, clientId, ids, catalog, now, uid)) {
          summary.sent++;
        }
      } catch (error) {
        logger.error("Price notice failed", { clientId,
          error: String(error) });
      }
    }
    logger.info("Price notices sent", { tenantId, sent: summary.sent,
      clients: summary.clients });
    return summary;
  }

  return { announcePriceChange };
}

module.exports = {
  createRepricing,
  planNotices,
  summarise,
  listRate,
  renewalOnOrAfter,
  effectiveFrom,
  noticeReference,
};
