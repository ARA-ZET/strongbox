/**
 * Storage billing — pure functions, no Firestore access.
 *
 * Billing starts at the door: when the client signs for a pickup the units
 * the driver scanned are invoiced for their first month, together with the
 * job's once-off charges (pickup vehicle, packing supplies, packing helper,
 * recorded on the job as `onceOffZar` when booked). From then on each unit
 * renews monthly on the day it was collected: `billedThrough` on the unit
 * is the end of the period already invoiced, `billingStart` the day its
 * cycle began. Billing is in advance, with no minimum term or
 * discounts. Rates are the ones recorded on the unit when it was
 * registered (units registered before rates were recorded fall back to the
 * current price list) — the same rates as StorageBill in
 * app/lib/core/constants/pricing.dart.
 *
 * TODO(billing-cycle): the cycle is NOT finally decided. For now every
 * unit's month starts on the day it is collected, with no pro-rating: a
 * unit returned mid-period is not refunded, and one still with us on its
 * renewal day (even awaiting delivery) is billed a full further month. The
 * alternatives still on the table are (a) pro-rating the first and last
 * period and (b) putting every client on a cycle that starts on the 1st.
 * Changing it means changing nextPeriod() and dueUnits() here — nothing
 * else computes periods.
 */
const {
  BILLABLE_STATUSES,
  SAST_OFFSET_MS,
  INVOICE_DUE_DAYS,
} = require("./constants");
const defaultRates = require("./default-rates.g.json").monthlyZar;
const { clientRef, jobRef } = require("./references");

const DAY_MS = 24 * 60 * 60 * 1000;

const MONTHS = [
  "January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December",
];

/**
 * The SAST calendar month containing [now].
 * @param {Date} now
 * @return {{key: string, label: string, start: Date, end: Date}}
 *   key "2026-11"; start/end are SAST midnights as UTC instants.
 */
function billingPeriod(now) {
  const local = new Date(now.getTime() + SAST_OFFSET_MS);
  const year = local.getUTCFullYear();
  const month = local.getUTCMonth();
  return {
    key: `${year}-${String(month + 1).padStart(2, "0")}`,
    label: `${MONTHS[month]} ${year}`,
    start: new Date(Date.UTC(year, month, 1) - SAST_OFFSET_MS),
    end: new Date(Date.UTC(year, month + 1, 1) - SAST_OFFSET_MS),
  };
}

/**
 * Monthly rate per price key: the tenant's published price list
 * (`priceLists/{tenantId}`), or the generated defaults before the first
 * publish — the same fallback priceCatalogProvider uses.
 * @param {object|undefined} priceList
 * @return {Object<string, number>}
 */
function ratesFrom(priceList) {
  if (!priceList) return { ...defaultRates };
  const rates = {};
  // Stored with the app's JSON names (PriceCatalog): `price`, `desc`.
  for (const entry of [...(priceList.boxes || []),
    ...(priceList.looseItems || [])]) {
    rates[entry.id] = Number(entry.price) || 0;
  }
  return rates;
}

/** The SAST calendar day containing [date], as a UTC instant. */
function sastDayStart(date) {
  const local = new Date(date.getTime() + SAST_OFFSET_MS);
  return new Date(Date.UTC(local.getUTCFullYear(), local.getUTCMonth(),
      local.getUTCDate()) - SAST_OFFSET_MS);
}

/**
 * [start] (a SAST midnight) plus [months] calendar months, on the same day
 * of the month — or the month's last day when it has no such day
 * (31 Jan + 1 month = 28 Feb).
 */
function addMonths(start, months) {
  const local = new Date(start.getTime() + SAST_OFFSET_MS);
  const year = local.getUTCFullYear();
  const month = local.getUTCMonth() + months;
  const lastDay = new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
  return new Date(Date.UTC(year, month,
      Math.min(local.getUTCDate(), lastDay)) - SAST_OFFSET_MS);
}

/** A Firestore Timestamp, a Date or nothing → Date | null. */
function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  return typeof value.toDate === "function" ? value.toDate() : null;
}

/**
 * The next month to invoice [unit] for. A unit never billed starts its
 * cycle today; otherwise the period follows the one already billed,
 * counted in whole months from the day its cycle began (so a cycle that
 * started on the 31st returns to the 31st after February).
 * @param {{billingStart?: any, billedThrough?: any}} unit
 * @param {Date} now
 * @return {{billingStart: Date, start: Date, end: Date}}
 */
function nextPeriod(unit, now) {
  const billedThrough = toDate(unit.billedThrough);
  if (!billedThrough) {
    const start = sastDayStart(now);
    return { billingStart: start, start, end: addMonths(start, 1) };
  }
  const billingStart = toDate(unit.billingStart) || billedThrough;
  let months = 1;
  while (addMonths(billingStart, months) <= billedThrough) months++;
  return { billingStart, start: billedThrough,
    end: addMonths(billingStart, months) };
}

/**
 * The rate change (src/repricing.js) that applies to a period of [unit]
 * starting [periodStart]: one noticed to start on or before that day.
 * @return {{rateZar: number}|null}
 */
function rateChangeFor(unit, periodStart) {
  const change = unit.rateChange;
  if (!change || !(change.rateZar > 0)) return null;
  const from = toDate(change.effectiveFrom);
  if (!from || from.getTime() > periodStart.getTime()) return null;
  return { rateZar: change.rateZar };
}

/**
 * The units to invoice now.
 *  - Already on a cycle: when the period billed has run out.
 *  - Never billed: the ones just signed for ([collectedIds], from the
 *    pickup the client signed), or any already in storage — the safety net
 *    for a unit an admin registered straight into storage, or a sign-off
 *    whose invoice failed. A unit scanned onto the truck but not yet
 *    signed for is not billed.
 * @param {Array<object>} units storageUnits docs (with id)
 * @param {Date} now
 * @param {Iterable<string>} [collectedIds]
 * @return {Array<object>}
 */
function dueUnits(units, now, collectedIds = []) {
  const collected = new Set(collectedIds);
  return units.filter((unit) => {
    if (unit.isDeleted || !BILLABLE_STATUSES.has(unit.status)) return false;
    const billedThrough = toDate(unit.billedThrough);
    if (billedThrough) return billedThrough.getTime() <= now.getTime();
    return collected.has(unit.id) || unit.status !== "inTransit";
  });
}

/** "20261214" — the SAST date of [date]. */
function dayKey(date) {
  const local = new Date(date.getTime() + SAST_OFFSET_MS);
  return `${local.getUTCFullYear()}` +
    `${String(local.getUTCMonth() + 1).padStart(2, "0")}` +
    `${String(local.getUTCDate()).padStart(2, "0")}`;
}

/** "14 Dec 2026" in SAST. */
function dayLabel(date) {
  const local = new Date(date.getTime() + SAST_OFFSET_MS);
  return `${local.getUTCDate()} ` +
    `${MONTHS[local.getUTCMonth()].slice(0, 3)} ${local.getUTCFullYear()}`;
}

/**
 * Deterministic id — one invoice per client per day, plus one per pickup
 * signed for that day — so a retried trigger or a re-run never bills twice.
 * @param {string} clientId
 * @param {Date} now
 * @param {string} [jobId] the pickup whose sign-off raised it
 */
function invoiceId(clientId, now, jobId) {
  const day = dayKey(now);
  return `${clientId}_${day.slice(0, 4)}-${day.slice(4, 6)}-${day.slice(6)}` +
    (jobId ? `_${jobId}` : "");
}

/**
 * "INV-20261214-7K3QX9" — what clients quote as their EFT reference. Ends
 * in the client's account number (never their Firebase id), so a payment
 * can be matched to the client; a pickup's invoice adds two characters of
 * the job reference so two invoices on one day never share a reference.
 */
function invoiceReference(clientId, now, jobId) {
  return `INV-${dayKey(now)}-` + clientRef(clientId).slice(3) +
    (jobId ? `-${jobRef(jobId, "pickup").slice(-2)}` : "");
}

/** Job statuses whose once-off charges are due. */
const CHARGEABLE_JOB_STATUSES = new Set(["collected", "completed"]);

const JOB_KIND = {
  pickup: "Pickup",
  delivery: "Delivery",
  supplyDrop: "Supply drop-off",
};

/**
 * A job's itemised once-off lines (booking.js `onceOffLines`: each transport
 * trip, supply and the packing helper), or null unless they are well formed
 * and add up to exactly [totalZar] — jobs booked before they existed are
 * billed as one line.
 * @param {*} lines the job's `onceOffLines`
 * @param {number} totalZar the job's onceOffZar
 * @return {Array<{label: string, amountZar: number}>|null}
 */
function itemisedLines(lines, totalZar) {
  if (!Array.isArray(lines) || lines.length === 0) return null;
  const ok = lines.every((line) => line && typeof line.label === "string" &&
    line.label.trim() && Number.isInteger(line.amountZar) &&
    line.amountZar >= 0);
  if (!ok) return null;
  const sum = lines.reduce((total, line) => total + line.amountZar, 0);
  return sum === totalZar ? lines : null;
}

/**
 * Once-off charge lines for [jobs] not billed yet, one per item where the
 * job lists them (a pickup's collection and return delivery are separate
 * lines), else one per job. A pickup's charges are due once the client has
 * signed for it.
 * @param {Array<object>} jobs the client's jobs docs (with id)
 * @return {Array<{jobId: string, label: string, amountZar: number}>}
 */
function onceOffCharges(jobs) {
  return jobs
      .filter((job) => !job.isDeleted && !job.invoicedIn &&
        CHARGEABLE_JOB_STATUSES.has(job.status) &&
        Number(job.onceOffZar) > 0)
      .flatMap((job) => {
        const totalZar = Math.round(Number(job.onceOffZar));
        const kind = `${JOB_KIND[job.type] || "Job"} ` +
          jobRef(job.id, job.type);
        const lines = itemisedLines(job.onceOffLines, totalZar);
        if (!lines) {
          return [{ jobId: job.id, label: `${kind} — once-off`,
            amountZar: totalZar }];
        }
        return lines.map((line) => ({
          jobId: job.id,
          label: `${kind} — ${line.label.trim()}`,
          amountZar: line.amountZar,
        }));
      })
      // Stable: a job's lines keep their order (collection first).
      .sort((a, b) => a.jobId.localeCompare(b.jobId));
}

/**
 * The invoice for [units] — each for its next month — plus any once-off
 * charges not billed yet; null when there is nothing to bill.
 * @param {{id: string, tenantId: string}} client
 * @param {Array<object>} units the units to bill now (see dueUnits)
 * @param {Object<string, number>} rates from ratesFrom()
 * @param {Date} now
 * @param {Array<object>} jobs the client's jobs docs (with id), for
 *   once-off charges
 * @param {string} [jobId] the pickup whose sign-off raised this invoice
 * @return {object|null} invoice fields, minus server timestamps. Each line
 *   carries the period it pays for (`billingStart`, `periodStart`,
 *   `periodEnd`), which the caller stamps on the unit.
 */
function buildInvoice(client, units, rates, now, jobs = [], jobId) {
  const lines = [];
  let unpriced = 0;
  for (const unit of units) {
    const period = nextPeriod(unit, now);
    const change = rateChangeFor(unit, period.start);
    const rate = change ? change.rateZar :
      unit.monthlyRateZar > 0 ? unit.monthlyRateZar :
      rates[unit.priceKey] || 0;
    if (!rate) {
      unpriced++;
      continue;
    }
    lines.push({
      unitId: unit.id,
      qrCodeId: unit.qrCodeId || "",
      label: unit.label || "",
      priceKey: unit.priceKey || null,
      rateZar: rate,
      // The caller records the new rate on the unit and clears the change.
      rateChanged: Boolean(change),
      billingStart: period.billingStart,
      periodStart: period.start,
      periodEnd: period.end,
    });
  }
  const charges = onceOffCharges(jobs);
  if (lines.length === 0 && charges.length === 0) return null;

  lines.sort((a, b) => a.qrCodeId.localeCompare(b.qrCodeId));
  const storage = lines.reduce((sum, line) => sum + line.rateZar, 0);
  const amount = storage +
    charges.reduce((sum, charge) => sum + charge.amountZar, 0);
  const today = sastDayStart(now);
  const starts = lines.map((line) => line.periodStart.getTime());
  const ends = lines.map((line) => line.periodEnd.getTime());
  const periodStart = lines.length ? new Date(Math.min(...starts)) : today;
  const periodEnd = lines.length ? new Date(Math.max(...ends)) : today;
  return {
    tenantId: client.tenantId,
    clientId: client.id,
    reference: invoiceReference(client.id, now, jobId),
    // The last day paid for is the day before the period ends.
    description: lines.length ?
      `Storage — ${dayLabel(periodStart)} to ` +
        `${dayLabel(new Date(periodEnd.getTime() - DAY_MS))}` :
      `Once-off charges — ${dayLabel(today)}`,
    amount,
    currency: "zar",
    status: "open",
    lines,
    charges,
    storageZar: storage,
    unitCount: lines.length,
    unpricedUnitCount: unpriced,
    jobId: jobId || null,
    periodStart,
    periodEnd,
    dueAt: new Date(now.getTime() + INVOICE_DUE_DAYS * DAY_MS),
    isDeleted: false,
  };
}

/**
 * The client's billing status given their invoices. Overdue open invoices
 * make an account pastDue; once settled it returns to active. Cancelled
 * accounts are left alone — that is an ops decision.
 * @param {string} current Client.subscriptionStatus
 * @param {Array<{status: string, dueAt: Date, isDeleted?: boolean}>} invoices
 * @param {Date} now
 * @return {string}
 */
function billingStatusFor(current, invoices, now) {
  if (current === "cancelled") return current;
  const live = invoices.filter((invoice) => !invoice.isDeleted &&
    invoice.status !== "voided");
  const overdue = live.some((invoice) => invoice.status === "open" &&
    invoice.dueAt && invoice.dueAt.getTime() < now.getTime());
  if (overdue) return "pastDue";
  if (current === "pastDue" || live.length > 0) return "active";
  return current;
}

/** "R1,234.00" — the app's formatZarExact. */
function formatZar(amount) {
  return "R" + amount.toLocaleString("en-US", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
}

module.exports = {
  billingPeriod,
  sastDayStart,
  addMonths,
  nextPeriod,
  rateChangeFor,
  dueUnits,
  ratesFrom,
  invoiceId,
  invoiceReference,
  buildInvoice,
  onceOffCharges,
  billingStatusFor,
  formatZar,
};
