/**
 * What to tell whom — pure functions, no Firestore access.
 *
 * A "message" here is a notification draft:
 *   { to: "client" | "driver" | "admins", userId?, type, title, body,
 *     entityType, entityId }
 * index.js resolves `to` into a recipient uid and writes it to
 * `notifications/{id}` in the app's AppNotification shape.
 */
const { NOTIFY, PRIORITY, TIME_ZONE, APP_URL } = require("./constants");
const { jobRef, publicRef } = require("./references");

const WINDOW_LABEL = {
  morning: "morning",
  afternoon: "afternoon",
  evening: "evening",
};

/** The app's jobRef(): "PU-4F8K2M" — never the Firebase id. */
function jobReference(job, jobId) {
  return jobRef(jobId, job.type);
}

/** A driver's E-ID, the app's staffRef(): "DRV-Q2N7HC". */
function staffRef(uid) {
  return publicRef("DRV", uid);
}

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === "function") return value.toDate();
  return new Date(value);
}

/**
 * "Tue 3 Nov" (or "3 Nov" without [weekday]) in SAST. Built from parts —
 * locale patterns differ between ICU builds.
 */
function sastDay(date, { weekday = true } = {}) {
  const parts = {};
  for (const part of new Intl.DateTimeFormat("en-US", {
    weekday: "short",
    day: "numeric",
    month: "short",
    timeZone: TIME_ZONE,
  }).formatToParts(date)) {
    parts[part.type] = part.value;
  }
  const day = `${parts.day} ${parts.month}`;
  return weekday ? `${parts.weekday} ${day}` : day;
}

/** "Tue 3 Nov, morning" — or just the window when there is no date. */
function jobWhen(job) {
  const date = toDate(job.scheduledDate);
  const window = WINDOW_LABEL[job.timeWindow] || "";
  if (!date) return window;
  const day = sastDay(date);
  return window ? `${day}, ${window}` : day;
}

/**
 * "3 items" — what the job moves: its manifest less anything marked not
 * collected at the door. A supply drop-off carries supplies, not items.
 * @param {object} job
 * @return {string}
 */
function itemCount(job) {
  if (job.type === "supplyDrop") return "packing supplies";
  const missing = new Set(job.notCollectedUnitIds || []);
  const n = (job.storageUnitIds || []).filter((id) => !missing.has(id))
      .length;
  return `${n} ${n === 1 ? "item" : "items"}`;
}

function kind(job) {
  if (job.type === "supplyDrop") return "supply drop-off";
  return job.type === "delivery" ? "delivery" : "pickup";
}

/** Milliseconds of a Firestore timestamp / Date, or null. */
function millis(value) {
  const date = toDate(value);
  return date ? date.getTime() : null;
}

/**
 * Types that need the reader to act or to know now — the app shows them
 * as "Action needed" (pinned on the home screen, red bell). A draft can
 * set its own `priority` instead (e.g. an urgent issue, a booking to
 * confirm, a client's own cancellation confirmed back to them).
 */
const HIGH_PRIORITY = new Set([
  NOTIFY.jobAssigned,
  NOTIFY.jobCancelled,
  NOTIFY.jobRescheduled,
  NOTIFY.jobReassigned,
  NOTIFY.pickupChanged,
  NOTIFY.contractToSign,
  NOTIFY.driverArrived,
  NOTIFY.bookingDeclined,
  NOTIFY.invoiceOverdue,
]);

/**
 * How loudly the app shows [draft]: "high" (action needed) or "normal".
 * @param {{type: string, to?: string, priority?: string}} draft
 * @return {string}
 */
function priorityFor(draft) {
  if (draft.priority === PRIORITY.high || draft.priority === PRIORITY.normal) {
    return draft.priority;
  }
  // The driver must countersign once the client has signed on their phone;
  // the client's own copy is just for their records.
  if (draft.type === NOTIFY.contractSigned) {
    return draft.to === "driver" ? PRIORITY.high : PRIORITY.normal;
  }
  return HIGH_PRIORITY.has(draft.type) ? PRIORITY.high : PRIORITY.normal;
}

/** Whether a Firestore timestamp field went from unset to set. */
function newlySet(before, after, field) {
  return !before[field] && !!after[field];
}

function capitalise(word) {
  return word.charAt(0).toUpperCase() + word.slice(1);
}

function place(job) {
  const address = job.address || {};
  return [address.line1, address.city].filter(Boolean).join(", ");
}

function assignedMessage(job, jobId) {
  const where = place(job);
  return {
    to: "driver",
    userId: job.driverId,
    type: NOTIFY.jobAssigned,
    title: `New ${kind(job)} assigned — ${jobReference(job, jobId)}`,
    body: [jobWhen(job), where,
      job.type === "supplyDrop" ? "supplies" : itemCount(job)]
        .filter(Boolean).join(" · "),
    entityType: "job",
    entityId: jobId,
  };
}

/**
 * Messages for a job that was just created.
 * @param {object} job
 * @param {string} jobId
 * @param {string} clientName for the admin alert
 * @return {Array<object>}
 */
function jobCreatedMessages(job, jobId, clientName) {
  if (job.isDeleted || job.status === "cancelled") return [];
  // A Path A supply drop-off travels with its pickup: one set of messages.
  if (job.type === "supplyDrop" && job.linkedJobId) return [];
  if (job.driverId) return [assignedMessage(job, jobId)];
  const who = clientName ? `${clientName} · ` : "";
  const ref = jobReference(job, jobId);
  const adminType = job.type === "delivery" ?
    NOTIFY.deliveryRequested :
    NOTIFY.jobScheduled;
  if (job.status === "pendingConfirmation") {
    const extras = [
      job.suppliesFirst ? "supplies first" : "",
      job.helperHours > 0 ? `${job.helperHours}h packing help` : "",
    ].filter(Boolean).join(", ");
    return [{
      to: "admins",
      type: adminType,
      priority: PRIORITY.high,
      title: `New ${kind(job)} to confirm — ${ref}`,
      body: `${who}${itemCount(job)} · ${jobWhen(job)}` +
        (extras ? ` · ${extras}` : ""),
      entityType: "job",
      entityId: jobId,
    }, {
      to: "client",
      type: NOTIFY.bookingReceived,
      title: job.type === "delivery" ?
        "Delivery request received" :
        "Pickup booking received",
      body: `We've got your ${kind(job)} for ${jobWhen(job)} (${ref}). ` +
        "We'll confirm it shortly.",
      entityType: "job",
      entityId: jobId,
    }];
  }
  return [{
    to: "admins",
    type: adminType,
    title: `${capitalise(kind(job))} awaiting a driver — ${ref}`,
    body: `${who}${itemCount(job)} · ${jobWhen(job)}`,
    entityType: "job",
    entityId: jobId,
  }];
}

/** Statuses in which a date change is news to the client and driver. */
const RESCHEDULABLE = new Set(["scheduled", "assigned", "inProgress"]);

/**
 * Messages for a job update: confirmed or declined, driver (re)assigned or
 * taken off, rescheduled, contract sent / signed, on the way, arrived,
 * collected, received into storage, completed or cancelled. Unit statuses
 * are settled by the app in the same transaction as the job
 * (JobRepository) — this only notifies.
 * @param {object} before
 * @param {object} after
 * @param {string} jobId
 * @param {{driverName?: string}} context who is driving, for the client
 * @return {Array<object>}
 */
function jobUpdatedMessages(before, after, jobId, context = {}) {
  const out = [];
  const ref = jobReference(after, jobId);
  const type = after.type;
  const what = itemCount(after);
  const closed = after.status === "completed" || after.status === "cancelled";
  const pairedSupply = type === "supplyDrop" && after.linkedJobId;

  if (after.driverId && after.driverId !== before.driverId && !closed) {
    out.push(assignedMessage(after, jobId));
  }
  // The driver who had it is taken off (given to someone else or
  // unassigned) — so it doesn't sit on their list.
  if (before.driverId && after.driverId !== before.driverId && !closed) {
    out.push({
      to: "driver",
      userId: before.driverId,
      type: NOTIFY.jobReassigned,
      title: `${capitalise(kind(after))} ${ref} taken off your list`,
      body: `${jobWhen(after)} · ${place(after)} — it's been given to ` +
        "another driver.",
      entityType: "job",
      entityId: jobId,
    });
  }

  const client = (fields) => ({
    to: "client",
    entityType: "job",
    entityId: jobId,
    ...fields,
  });

  // Ops moved the date or the time window of a job that is on.
  const moved = (millis(before.scheduledDate) !== millis(after.scheduledDate) ||
      before.timeWindow !== after.timeWindow) && after.scheduledDate &&
    before.status === after.status && RESCHEDULABLE.has(after.status);
  // A paired supply drop-off can now move on its own (it must stay a day
  // before its pickup), so the client hears about either half.
  if (moved) {
    out.push(client({
      type: NOTIFY.jobRescheduled,
      title: `Your ${kind(after)} has moved`,
      body: `${capitalise(kind(after))} ${ref} is now ${jobWhen(after)}. ` +
        "Contact us if that doesn't suit you.",
    }));
  }
  if (moved && after.driverId && after.driverId === before.driverId) {
    out.push({
      to: "driver",
      userId: after.driverId,
      type: NOTIFY.jobRescheduled,
      title: `${capitalise(kind(after))} ${ref} moved to ${jobWhen(after)}`,
      body: [place(after),
        type === "supplyDrop" ? "supplies" : what].filter(Boolean).join(" · "),
      entityType: "job",
      entityId: jobId,
    });
  }

  // The pickup contract: the driver sent it to the client's phone, then
  // the client signed it there — the driver countersigns and finishes.
  if (newlySet(before, after, "contractSentAt") &&
      after.status === "inProgress" && !after.clientSignedAt) {
    out.push(client({
      type: NOTIFY.contractToSign,
      title: "Please sign your storage contract",
      body: `Your driver has sent the contract for ${ref} to your phone. ` +
        "Check the items and sign it in the app.",
    }));
  }
  // The items changed at the door after it was sent or signed (amendPickup
  // resets it): the client signs the new list.
  if ((before.contractSentAt || before.clientSignedAt) &&
      !after.contractSentAt && !after.clientSignedAt &&
      after.status === "inProgress") {
    out.push(client({
      type: NOTIFY.pickupChanged,
      title: "Your pickup list changed",
      body: `The items on ${ref} were updated, so your contract was reset. ` +
        "Your driver will go through the new list with you to sign again.",
    }));
  }
  if (newlySet(before, after, "clientSignedAt") &&
      after.clientSignedOn === "clientPhone" && after.driverId) {
    out.push({
      to: "driver",
      userId: after.driverId,
      type: NOTIFY.contractSigned,
      title: "The client has signed",
      body: `${after.clientName || "The client"} signed the contract for ` +
        `${ref}. Countersign and finish the sign-off.`,
      entityType: "job",
      entityId: jobId,
    });
  }

  // Driver check-ins — the client sees who is coming and their E-ID.
  if (newlySet(before, after, "departedAt") && after.status === "inProgress") {
    const badge = after.driverId ? ` (E-ID ${staffRef(after.driverId)})` : "";
    const who = context.driverName ?
      `${context.driverName}${badge}` :
      `Your driver${badge}`;
    out.push(client({
      type: NOTIFY.driverEnRoute,
      title: type === "delivery" ?
        "Your delivery is on its way" :
        "Your driver is on the way",
      body: `${who} is on the way for your ${kind(after)} (${ref}). ` +
        "Check the E-ID on their badge when they arrive.",
    }));
  }
  if (newlySet(before, after, "arrivedAt") && after.status === "inProgress") {
    out.push(client({
      type: NOTIFY.driverArrived,
      title: "Your driver has arrived",
      body: `Your driver is at ${place(after) || "your address"} ` +
        `for ${ref}.`,
    }));
  }

  if (before.status === after.status) return out;

  // A cancelled job's driver (if any) is stood down.
  const standDown = () => {
    const driverId = after.driverId || before.driverId;
    return driverId ? {
      to: "driver",
      userId: driverId,
      type: NOTIFY.jobCancelled,
      title: `${capitalise(kind(after))} ${ref} cancelled`,
      body: `${jobWhen(after)} · ${place(after)}`,
      entityType: "job",
      entityId: jobId,
    } : null;
  };

  // The client cancelled it themselves (cancelOrder): confirm it to them
  // and tell ops. A paired supply drop-off goes with its pickup — one set.
  if (after.status === "cancelled" && after.cancelledBy === "client") {
    if (!pairedSupply) {
      out.push(client({
        type: NOTIFY.jobCancelled,
        priority: PRIORITY.normal, // they did it themselves
        title: `Your ${kind(after)} is cancelled`,
        body: `${capitalise(kind(after))} ${ref} (${jobWhen(after)}) is ` +
          "cancelled, as you asked." +
          (type === "pickup" && after.suppliesFirst ?
            " Your supply drop-off is cancelled too." : ""),
      }));
      out.push({
        to: "admins",
        type: NOTIFY.jobCancelled,
        title: `Client cancelled ${kind(after)} ${ref}`,
        body: [`${capitalise(what)} · ${jobWhen(after)}`,
          after.cancelReason ? `“${after.cancelReason}”` : ""]
            .filter(Boolean).join(" · "),
        entityType: "job",
        entityId: jobId,
      });
    }
    const driver = standDown();
    if (driver) out.push(driver);
    return out;
  }

  // A visit that couldn't be finished (nobody home, no access…) was
  // rebooked by ops for another day (JobRepository.reschedule): back from
  // inProgress to assigned / scheduled.
  if (before.status === "inProgress" &&
    (after.status === "scheduled" || after.status === "assigned")) {
    // Told even for a paired supply drop-off: only that half moved.
    out.push(client({
      type: NOTIFY.jobRescheduled,
      title: `Your ${kind(after)} is rebooked`,
      body: `We couldn't finish ${kind(after)} ${ref} today. It's now ` +
        `booked for ${jobWhen(after)}. Contact us if that doesn't suit ` +
        "you.",
    }));
    if (after.driverId) {
      out.push({
        to: "driver",
        userId: after.driverId,
        type: NOTIFY.jobRescheduled,
        title: `${capitalise(kind(after))} ${ref} rebooked for ` +
          jobWhen(after),
        body: [place(after), what].filter(Boolean).join(" · "),
        entityType: "job",
        entityId: jobId,
      });
    }
    return out;
  }

  if (before.status === "pendingConfirmation" &&
    (after.status === "scheduled" || after.status === "assigned")) {
    out.push(client({
      type: NOTIFY.bookingConfirmed,
      title: `Your ${kind(after)} is confirmed`,
      body: `${capitalise(kind(after))} ${ref} is booked for ` +
        `${jobWhen(after)}.` +
        (type === "pickup" ? " Print your labels from the order while " +
          "you pack." : ""),
    }));
    return out;
  }
  if (before.status === "pendingConfirmation" &&
    after.status === "cancelled") {
    if (pairedSupply) return out;
    const reason = after.cancelReason ? ` ${after.cancelReason}` : "";
    out.push(client({
      type: NOTIFY.bookingDeclined,
      title: `We couldn't confirm your ${kind(after)}`,
      body: `${ref} (${jobWhen(after)}) wasn't confirmed.${reason} ` +
        "Contact us and we'll find a time that works.",
    }));
    return out;
  }

  switch (after.status) {
    case "collected": {
      const collected = (after.scannedUnitIds || []).length;
      const missing = (after.notCollectedUnitIds || []).length;
      const got = `${collected} ${collected === 1 ? "item" : "items"}`;
      out.push(client({
        type: NOTIFY.pickupConfirmed,
        title: "Your items are collected",
        body: `${capitalise(got)} collected and on the way to secure ` +
          `storage (${ref}).`,
      }));
      out.push({
        to: "admins",
        type: NOTIFY.pickupConfirmed,
        title: `Pickup ${ref} signed for`,
        body: [`${capitalise(got)} collected`,
          missing > 0 ? `${missing} not there` : "",
          after.recipientName ? `signed by ${after.recipientName}` : "",
        ].filter(Boolean).join(" · ") + ". On its way to the facility.",
        entityType: "job",
        entityId: jobId,
      });
      break;
    }
    case "completed":
      out.push(client(type === "pickup" ? {
        type: NOTIFY.unitsReceived,
        title: "Your items are in storage",
        body: `${capitalise(what)} checked in at our facility (${ref}). ` +
          "See photos and details under My Storage.",
      } : type === "supplyDrop" ? {
        type: NOTIFY.suppliesDelivered,
        title: "Your packing supplies are here",
        body: "Pack and label your boxes with the printed QR labels " +
          `before your pickup (${ref}).`,
      } : {
        type: NOTIFY.deliveryCompleted,
        title: "Delivery complete",
        body: `${capitalise(what)} delivered and signed for` +
          (after.recipientName ? ` by ${after.recipientName}` : "") +
          ` (${ref}).`,
      }));
      out.push({
        to: "admins",
        type: NOTIFY.jobCompleted,
        title: `${capitalise(kind(after))} ${ref} completed`,
        // A pickup completes when its last item is checked in at the
        // facility — the client signed earlier, at collection.
        body: type === "pickup" ?
          `${capitalise(what)} · all checked in at the facility.` :
          `${capitalise(what)} · signed for by the client` +
            (after.recipientName ? ` (${after.recipientName})` : "") + ".",
        entityType: "job",
        entityId: jobId,
      });
      break;
    case "cancelled": {
      const reason = after.cancelReason ? ` Reason: ${after.cancelReason}` : "";
      if (!pairedSupply) out.push(client({
        type: NOTIFY.jobCancelled,
        title: `Your ${kind(after)} was cancelled`,
        body: `${ref} (${jobWhen(after)}) was cancelled.${reason} ` +
          "Contact us if you need to rebook.",
      }));
      const driver = standDown();
      if (driver) out.push(driver);
      break;
    }
    default:
      break;
  }
  return out;
}

/**
 * Where tapping a notification takes [role]. Everyone opens the job
 * itself — for admins, the jobs list with that job's sheet open, so a
 * booking to confirm is one tap away.
 * @param {string} role UserRole
 * @param {{entityType?: string, entityId?: string}} n
 * @return {string}
 */
function routeFor(role, n) {
  const id = n.entityId;
  switch (role) {
    case "admin":
      if (n.entityType === "job") {
        return id ? `/admin/jobs?job=${encodeURIComponent(id)}` : "/admin/jobs";
      }
      if (n.entityType === "client" && id) return `/admin/clients/${id}`;
      if (n.entityType === "clients") return "/admin/clients";
      if (n.entityType === "unit" && id) return `/admin/inventory/${id}`;
      if (n.entityType === "qr") return "/admin/qr";
      if (n.entityType === "settings") return "/admin/settings";
      if (n.entityType === "issue") return "/admin/issues";
      return "/admin/notifications";
    case "driver":
      if (n.entityType === "job" && id) return `/driver/jobs/${id}`;
      if (n.entityType === "schedule") return "/driver/jobs";
      return "/driver/notifications";
    default:
      // Straight to the contract: the driver is waiting at the door.
      if (n.type === NOTIFY.contractToSign && id) {
        return `/client/orders/${id}/contract`;
      }
      if (n.entityType === "job") {
        return id ? `/client/orders/${id}` : "/client/orders";
      }
      if (n.entityType === "invoice" || n.entityType === "priceNotice") {
        return "/client/subscription";
      }
      if (n.entityType === "unit" && id) return `/client/storage/${id}`;
      if (n.entityType === "account") return "/client/account";
      return "/client/notifications";
  }
}

/**
 * NotificationPrefs key that gates the email for each type, with the
 * app's defaults (app/lib/core/models/value_objects.dart). Types not listed
 * here are push / in-app only.
 */
const EMAIL_PREF = {
  [NOTIFY.bookingReceived]: "bookingUpdatesEmail",
  [NOTIFY.bookingConfirmed]: "bookingUpdatesEmail",
  [NOTIFY.bookingDeclined]: "bookingUpdatesEmail",
  [NOTIFY.jobRescheduled]: "bookingUpdatesEmail",
  [NOTIFY.jobReminder]: "bookingUpdatesEmail",
  [NOTIFY.jobStarted]: "pickupStartedEmail",
  [NOTIFY.driverEnRoute]: "pickupStartedEmail",
  [NOTIFY.unitsReceived]: "deliveryCompletedEmail",
  [NOTIFY.suppliesDelivered]: "deliveryCompletedEmail",
  [NOTIFY.pickupConfirmed]: "deliveryCompletedEmail",
  [NOTIFY.deliveryCompleted]: "deliveryCompletedEmail",
  [NOTIFY.invoiceReady]: "invoiceReadyEmail",
  [NOTIFY.invoicePaid]: "invoiceReadyEmail",
  [NOTIFY.invoiceOverdue]: "invoiceReadyEmail",
  [NOTIFY.storageThreshold]: "storageThresholdEmail",
};
const EMAIL_PREF_DEFAULTS = {
  bookingUpdatesEmail: true,
  pickupStartedEmail: true,
  deliveryCompletedEmail: true,
  invoiceReadyEmail: true,
  storageThresholdEmail: true,
};

/** Whether [user] wants this notification by email. Clients only. */
function wantsEmail(user, type) {
  if (!user || user.role !== "client" || !user.email) return false;
  const key = EMAIL_PREF[type];
  if (!key) return false;
  const prefs = user.notificationPrefs || {};
  return prefs[key] ?? EMAIL_PREF_DEFAULTS[key];
}

function escapeHtml(text) {
  return String(text)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
}

/** A short branded email: heading, paragraphs, one button. */
function renderEmail({ heading, paragraphs, cta, url }) {
  const text = [heading, "", ...paragraphs, "", `${cta}: ${url}`, "",
    "— StrongBox Logistics"].join("\n");
  const html = `<!doctype html><html><body style="margin:0;background:#F4F8FD;` +
    `font-family:Inter,Arial,sans-serif;color:#10203A">` +
    `<div style="max-width:560px;margin:0 auto;padding:32px 16px">` +
    `<p style="font-weight:700;font-size:18px;margin:0 0 24px">StrongBox</p>` +
    `<div style="background:#FFFFFF;border-radius:12px;padding:24px">` +
    `<h1 style="font-size:22px;margin:0 0 16px">${escapeHtml(heading)}</h1>` +
    paragraphs.map((p) => `<p style="font-size:14px;line-height:1.5;` +
      `color:#4A5A72;margin:0 0 12px">${escapeHtml(p)}</p>`).join("") +
    `<a href="${escapeHtml(url)}" style="display:inline-block;margin-top:12px;` +
    `background:#1D6FE0;color:#FFFFFF;text-decoration:none;font-weight:600;` +
    `padding:12px 20px;border-radius:12px">${escapeHtml(cta)}</a>` +
    `</div></div></body></html>`;
  return { subject: heading, text, html };
}

/** Email for a notification [n] sent to a client. */
function notificationEmail(n, route) {
  return renderEmail({
    heading: n.title,
    paragraphs: [n.body],
    cta: n.entityType === "invoice" ? "View billing" : "Open StrongBox",
    url: `${APP_URL}${route}`,
  });
}

/** Welcome email for a new client account. */
function welcomeEmail(client) {
  const name = (client.displayName || "").split(" ")[0];
  return renderEmail({
    heading: name ? `Welcome to StrongBox, ${name}` : "Welcome to StrongBox",
    paragraphs: [
      "Your account is ready. Book a pickup and we'll collect your boxes, " +
        "store them securely and bring them back whenever you ask.",
      "You pay per box or item each month, only for what we're storing — " +
        "no minimum term, cancel any time.",
    ],
    cta: "Go to your account",
    url: `${APP_URL}/client/dashboard`,
  });
}

module.exports = {
  sastDay,
  priorityFor,
  jobReference,
  staffRef,
  jobWhen,
  jobCreatedMessages,
  jobUpdatedMessages,
  routeFor,
  wantsEmail,
  notificationEmail,
  welcomeEmail,
  renderEmail,
  escapeHtml,
};
