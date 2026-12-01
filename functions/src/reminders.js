/**
 * Reminders — pure functions, no Firestore access.
 *
 *   dailyReminders (17:00 SAST): each client with a pickup, delivery or
 *   supply drop-off tomorrow is reminded what to have ready; each driver
 *   gets tomorrow's run.
 *   dailyBillingSweep: an invoice due in two days gets a nudge; one past
 *   its due date gets an overdue notice (once each — fixed notification
 *   ids), and admins a daily count of invoices that went overdue.
 */
const { NOTIFY, SAST_OFFSET_MS } = require("./constants");
const { formatZar } = require("./billing");
const messages = require("./messages");

const DAY_MS = 24 * 60 * 60 * 1000;

/** Job statuses that will go ahead tomorrow. */
const UPCOMING = new Set(["scheduled", "assigned"]);

/** Business hours per window until an admin saves their own (Settings). */
const DEFAULT_HOURS = {
  morning: { start: "08:00", end: "12:00" },
  afternoon: { start: "12:00", end: "16:00" },
  evening: { start: "16:00", end: "20:00" },
};

/** An invoice this close to its due date gets a reminder. */
const DUE_SOON_MS = 2 * DAY_MS;

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === "function") return value.toDate();
  return new Date(value);
}

/**
 * The SAST calendar day [offsetDays] after [now]'s, as UTC instants:
 * `{ start, end, key: "2026-11-03" }`.
 * @param {Date} now
 * @param {number} offsetDays 0 = today, 1 = tomorrow
 * @return {{start: Date, end: Date, key: string}}
 */
function sastDayBounds(now, offsetDays = 0) {
  const day = Math.floor((now.getTime() + SAST_OFFSET_MS) / DAY_MS) +
    offsetDays;
  const start = new Date(day * DAY_MS - SAST_OFFSET_MS);
  return {
    start,
    end: new Date(start.getTime() + DAY_MS),
    key: new Date(day * DAY_MS).toISOString().slice(0, 10),
  };
}

/** "08:00–12:00" for [window] from the tenant's [hours]. */
function windowRange(window, hours = {}) {
  const h = hours[window] || DEFAULT_HOURS[window];
  return h ? `${h.start}–${h.end}` : "";
}

/**
 * Tomorrow's reminder for the client on [job], or null when it isn't going
 * ahead (or is a supply drop-off travelling with its pickup's reminder).
 * @param {object} job
 * @param {string} jobId
 * @param {object} hours the tenant's window hours (BusinessSettings)
 * @return {object|null} a notification draft
 */
function clientReminder(job, jobId, hours) {
  if (job.isDeleted || !UPCOMING.has(job.status)) return null;
  const ref = messages.jobReference(job, jobId);
  const when = `tomorrow, ${job.timeWindow || "during the day"}` +
    (windowRange(job.timeWindow, hours) ?
      ` (${windowRange(job.timeWindow, hours)})` : "");
  const draft = (title, body) => ({
    to: "client",
    type: NOTIFY.jobReminder,
    title,
    body,
    entityType: "job",
    entityId: jobId,
  });
  switch (job.type) {
    case "pickup":
      return draft("Your pickup is tomorrow",
          `We're collecting ${ref} ${when}. Have your boxes packed, closed ` +
          "and labelled, and someone 18 or over there to sign.");
    case "delivery":
      return draft("Your delivery is tomorrow",
          `We're bringing ${ref} back ${when}. Someone 18 or over needs ` +
          "to be there to receive it and sign.");
    case "supplyDrop":
      return draft("Your packing supplies arrive tomorrow",
          `We're dropping off your boxes and supplies ${when} (${ref}).`);
    default:
      return null;
  }
}

/**
 * One "tomorrow's run" draft per driver with jobs tomorrow, in time order.
 * @param {Array<{id: string, data: object}>} jobs tomorrow's jobs
 * @param {object} hours the tenant's window hours
 * @return {Array<object>} drafts (`to: "driver"`, `userId` set)
 */
function driverRuns(jobs, hours) {
  const order = ["morning", "afternoon", "evening"];
  const byDriver = new Map();
  for (const { data } of jobs) {
    if (data.isDeleted || !UPCOMING.has(data.status) || !data.driverId) {
      continue;
    }
    const list = byDriver.get(data.driverId) || [];
    list.push(data);
    byDriver.set(data.driverId, list);
  }
  const drafts = [];
  for (const [driverId, list] of byDriver) {
    list.sort((a, b) => order.indexOf(a.timeWindow) -
      order.indexOf(b.timeWindow));
    const first = list[0];
    const start = (hours[first.timeWindow] ||
      DEFAULT_HOURS[first.timeWindow] || {}).start;
    const count = (type) => list.filter((j) => j.type === type).length;
    const parts = [
      [count("pickup"), "pickup"],
      [count("delivery"), "delivery"],
      [count("supplyDrop"), "supply drop-off"],
    ].filter(([n]) => n > 0)
        .map(([n, what]) => `${n} ${what}${n === 1 ? "" : "s"}`);
    drafts.push({
      to: "driver",
      userId: driverId,
      type: NOTIFY.jobReminder,
      title: `Tomorrow: ${list.length} ${list.length === 1 ? "job" : "jobs"}` +
        (start ? `, first at ${start}` : ""),
      body: `${parts.join(", ")}. Check the addresses and charge your phone.`,
      entityType: "schedule",
    });
  }
  return drafts;
}

/**
 * The notice an open invoice is due now: `overdue` once past its due date,
 * `dueSoon` within two days of it, else null.
 * @param {object} invoice
 * @param {string} invoiceId
 * @param {Date} now
 * @return {{kind: string, draft: object}|null}
 */
function invoiceNotice(invoice, invoiceId, now) {
  if (invoice.status !== "open" || invoice.isDeleted) return null;
  const due = toDate(invoice.dueAt);
  if (!due || !(invoice.amount > 0)) return null;
  const amount = formatZar(invoice.amount);
  const day = messages.sastDay(due, { weekday: false });
  const base = { to: "client", entityType: "invoice", entityId: invoiceId };
  if (due < now) {
    return {
      kind: "overdue",
      draft: {
        ...base,
        type: NOTIFY.invoiceOverdue,
        title: "Your invoice is overdue",
        body: `${amount} (${invoice.reference}) was due ${day}. Pay now in ` +
          "the app, or by EFT with that reference, to keep booking " +
          "pickups and deliveries.",
      },
    };
  }
  if (due.getTime() - now.getTime() <= DUE_SOON_MS) {
    return {
      kind: "dueSoon",
      draft: {
        ...base,
        type: NOTIFY.invoiceReady,
        title: `Invoice due ${day}`,
        body: `${amount} (${invoice.reference}) is due ${day}. Pay online ` +
          "in the app, or by EFT with that reference.",
      },
    };
  }
  return null;
}

/** Admins' daily count of invoices that went overdue. */
function overdueSummary(count, totalZar) {
  return {
    to: "admins",
    type: NOTIFY.invoiceOverdue,
    title: `${count} ${count === 1 ? "invoice" : "invoices"} went overdue`,
    body: `${formatZar(totalZar)} outstanding. Open Clients to follow up.`,
    entityType: "clients",
  };
}

module.exports = {
  DEFAULT_HOURS,
  sastDayBounds,
  windowRange,
  clientReminder,
  driverRuns,
  invoiceNotice,
  overdueSummary,
};
