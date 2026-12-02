/**
 * Firestore-side helpers and the billing jobs, bound to a database so the
 * emulator suite can run them directly (functions/test-emulator).
 */
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const logger = require("firebase-functions/logger");

const { HttpsError } = require("firebase-functions/v2/https");
const { COL, NOTIFY, AUDIT, SYSTEM_ACTOR } = require("./constants");
const billing = require("./billing");
const messages = require("./messages");
const reminders = require("./reminders");

/** gRPC status codes surfaced by Firestore writes. */
const NOT_FOUND = 5;
/** A deterministic doc id was already written. */
const ALREADY_EXISTS = 6;

/**
 * Why [client] may not place a new order, or null when they may. Pure.
 * Business rules: a past-due account can see its items and pay, but not
 * book pickups or request deliveries until it has settled; a cancelled or
 * closed one cannot order at all.
 * @param {object|undefined} user the caller's users doc
 * @param {object|undefined} client their clients doc
 * @return {{code: string, message: string}|null}
 */
function orderBlock(user, client) {
  if (!user || user.role !== "client" || !user.clientId ||
      user.isDeleted === true) {
    return { code: "permission-denied",
      message: "Orders are placed from a client account." };
  }
  if (!client || client.isDeleted === true) {
    return { code: "failed-precondition",
      message: "This account is closed — contact us to reopen it." };
  }
  if (client.subscriptionStatus === "cancelled") {
    return { code: "failed-precondition",
      message: "This account is closed — contact us to reopen it." };
  }
  if (client.subscriptionStatus === "pastDue") {
    return { code: "failed-precondition",
      message: "You have an overdue invoice. Pay it under Billing and " +
        "you can place new orders straight away." };
  }
  return null;
}

/**
 * The signed-in client placing an order, or an HttpsError saying why not.
 * @param {FirebaseFirestore.Firestore} db
 * @param {object} request a callable request
 * @return {Promise<{uid: string, clientId: string, tenantId: string}>}
 */
async function orderingClient(db, request) {
  const uid = request.auth && request.auth.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
  const userSnap = await db.collection(COL.users).doc(uid).get();
  const user = userSnap.exists ? userSnap.data() : undefined;
  if (user && user.role === "client" && !user.clientId) {
    throw new HttpsError("failed-precondition",
        "Your account is still being set up — try again in a moment.");
  }
  const clientSnap = user && user.clientId ?
    await db.collection(COL.clients).doc(user.clientId).get() : null;
  const block = orderBlock(user,
      clientSnap && clientSnap.exists ? clientSnap.data() : undefined);
  if (block) throw new HttpsError(block.code, block.message);
  return { uid, clientId: user.clientId, tenantId: user.tenantId };
}

/**
 * @param {FirebaseFirestore.Firestore} db
 */
function createStore(db) {
  function auditEvent(tenantId, action, entityType, entityId, metadata = {}) {
    return {
      tenantId,
      actorId: SYSTEM_ACTOR,
      actorRole: "admin",
      action,
      entityType,
      entityId,
      metadata,
      timestamp: FieldValue.serverTimestamp(),
    };
  }

  /**
   * An AppNotification doc. [userId] null = broadcast to the tenant's
   * admins. Its priority comes from messages.priorityFor().
   */
  function notificationData(tenantId, message, userId) {
    return {
      tenantId,
      type: message.type,
      priority: messages.priorityFor({
        ...message,
        to: message.to || (userId ? undefined : "admins"),
      }),
      title: message.title,
      body: message.body,
      userId: userId || null,
      entityType: message.entityType || null,
      entityId: message.entityId || null,
      // Its email goes out separately, with the document attached
      // (src/filing.js) — onNotificationCreated doesn't send a second.
      ...(message.emailSeparately ? { emailSeparately: true } : {}),
      isRead: false,
      isDeleted: false,
      createdAt: FieldValue.serverTimestamp(),
    };
  }

  /**
   * The uid that receives a client's notifications — none once the account
   * is closed (src/closure.js).
   */
  async function clientUserId(clientId) {
    if (!clientId) return null;
    const snap = await db.collection(COL.clients).doc(clientId).get();
    if (!snap.exists || snap.get("isDeleted")) return null;
    return snap.get("primaryUserId") || null;
  }

  /**
   * Writes [drafts] (from src/messages.js) as notification docs, resolving
   * `to: "client"` via [clientId]. Drafts without a recipient are dropped.
   */
  async function deliver(tenantId, drafts, clientId) {
    if (drafts.length === 0) return;
    const needsClient = drafts.some((draft) => draft.to === "client");
    const clientUid = needsClient ? await clientUserId(clientId) : null;

    const batch = db.batch();
    let count = 0;
    for (const draft of drafts) {
      let userId = null;
      if (draft.to === "client") userId = clientUid;
      if (draft.to === "driver") userId = draft.userId;
      if (draft.to !== "admins" && !userId) continue;
      batch.create(db.collection(COL.notifications).doc(),
          notificationData(tenantId, draft, userId));
      count++;
    }
    if (count > 0) await batch.commit();
  }

  /**
   * Writes one draft as a notification with a fixed [id], once — for
   * scheduled runs that may repeat (reminders, overdue notices). Resolves
   * `to: "client"` via [clientId]; returns whether it was new.
   */
  async function deliverOnce(tenantId, draft, id, clientId) {
    let userId = null;
    if (draft.to === "client") userId = await clientUserId(clientId);
    if (draft.to === "driver") userId = draft.userId;
    if (draft.to !== "admins" && !userId) return false;
    return createOnce(db.collection(COL.notifications).doc(id),
        notificationData(tenantId, draft, userId));
  }

  /** Creates a doc with a fixed id, treating "already exists" as done. */
  async function createOnce(ref, data) {
    try {
      await ref.create(data);
      return true;
    } catch (error) {
      if (error.code === ALREADY_EXISTS) return false;
      throw error;
    }
  }

  /**
   * Recomputes a client's billing status from their invoices; writes it with
   * an audit event when it changes (rule 7).
   */
  async function recomputeBillingStatus(clientId, now = new Date()) {
    const clientRef = db.collection(COL.clients).doc(clientId);
    // A transaction, so an invoice trigger and the daily sweep running at
    // once cannot both record the same change.
    const change = await db.runTransaction(async (tx) => {
      const client = await tx.get(clientRef);
      if (!client.exists || client.get("isDeleted")) return null;
      const tenantId = client.get("tenantId");
      const current = client.get("subscriptionStatus") || "incomplete";

      const snap = await tx.get(db.collection(COL.invoices)
          .where("tenantId", "==", tenantId)
          .where("clientId", "==", clientId));
      const invoices = snap.docs.map((doc) => ({
        status: doc.get("status"),
        isDeleted: doc.get("isDeleted"),
        dueAt: doc.get("dueAt") ? doc.get("dueAt").toDate() : null,
      }));
      const next = billing.billingStatusFor(current, invoices, now);
      if (next === current) return null;

      tx.update(clientRef, {
        subscriptionStatus: next,
        updatedAt: FieldValue.serverTimestamp(),
      });
      tx.create(db.collection(COL.auditEvents).doc(), auditEvent(
          tenantId, AUDIT.subscriptionUpdated, "client", clientId,
          { from: current, to: next }));
      return { from: current, to: next };
    });
    if (change) logger.info("Billing status changed", { clientId, ...change });
  }

  /** How many units one invoice carries — a transaction is ≤ 500 writes. */
  const MAX_UNITS_PER_INVOICE = 400;

  /**
   * Invoices what [clientDoc] owes now: units whose billed period has run
   * out (or that were never billed), each for its next month, plus once-off
   * charges not billed yet. With [job] — the pickup the client has just
   * signed for — the units scanned on it start their first month here.
   * One transaction: the invoice, each unit's `billedThrough`, and each
   * charged job's `invoicedIn` land together or not at all, so nothing is
   * billed twice and nothing billed is left unstamped.
   * @param {FirebaseFirestore.DocumentSnapshot} clientDoc
   * @param {Object<string, number>} rates from billing.ratesFrom()
   * @param {Date} now
   * @param {{id: string, scannedUnitIds?: string[]}} [job]
   * @return {Promise<object|null>} the invoice, or null (nothing to bill)
   */
  async function issueDueInvoice(clientDoc, rates, now, job) {
    const client = { id: clientDoc.id, ...clientDoc.data() };
    const id = billing.invoiceId(client.id, now, job && job.id);
    const invoiceRef = db.collection(COL.invoices).doc(id);

    const invoice = await db.runTransaction(async (txn) => {
      // All reads before any write.
      if ((await txn.get(invoiceRef)).exists) return null; // already issued
      const units = await txn.get(db.collection(COL.storageUnits)
          .where("tenantId", "==", client.tenantId)
          .where("clientId", "==", client.id)
          .where("isDeleted", "==", false));
      const jobs = await txn.get(db.collection(COL.jobs)
          .where("tenantId", "==", client.tenantId)
          .where("clientId", "==", client.id)
          .where("isDeleted", "==", false));

      const due = billing.dueUnits(
          units.docs.map((doc) => ({ id: doc.id, ...doc.data() })),
          now, job ? job.scannedUnitIds || [] : [])
          .sort((a, b) => String(a.qrCodeId).localeCompare(String(b.qrCodeId)))
          // The rest are picked up by the next daily run.
          .slice(0, MAX_UNITS_PER_INVOICE);
      const built = billing.buildInvoice(client, due, rates, now,
          jobs.docs.map((doc) => ({ id: doc.id, ...doc.data() })),
          job && job.id);
      if (!built) return null;

      const stamp = FieldValue.serverTimestamp();
      for (const line of built.lines) {
        txn.update(db.collection(COL.storageUnits).doc(line.unitId), {
          billingStart: Timestamp.fromDate(line.billingStart),
          billedThrough: Timestamp.fromDate(line.periodEnd),
          // A noticed price change has started: it's the unit's rate now.
          ...(line.rateChanged ? { monthlyRateZar: line.rateZar,
            rateChange: FieldValue.delete() } : {}),
          updatedAt: stamp,
        });
      }
      // Stamp each billed job so its once-off charges are never billed
      // twice (a job can have several lines) — and the pickup just signed
      // for, so its order shows the invoice it started.
      const stamped = new Set(built.charges.map((c) => c.jobId));
      if (job && job.id) stamped.add(job.id);
      for (const jobId of stamped) {
        txn.update(db.collection(COL.jobs).doc(jobId), {
          invoicedIn: id,
          updatedAt: stamp,
        });
      }
      txn.create(invoiceRef, {
        ...built,
        lines: built.lines.map((line) => ({
          unitId: line.unitId,
          qrCodeId: line.qrCodeId,
          label: line.label,
          priceKey: line.priceKey,
          rateZar: line.rateZar,
          periodStart: Timestamp.fromDate(line.periodStart),
          periodEnd: Timestamp.fromDate(line.periodEnd),
        })),
        periodStart: Timestamp.fromDate(built.periodStart),
        periodEnd: Timestamp.fromDate(built.periodEnd),
        dueAt: Timestamp.fromDate(built.dueAt),
        createdAt: stamp,
        updatedAt: stamp,
      });
      txn.create(db.collection(COL.auditEvents).doc(), auditEvent(
          client.tenantId, AUDIT.invoiceIssued, "client", client.id,
          { invoiceId: id, amount: built.amount, units: built.unitCount }));
      if (client.primaryUserId) {
        const due = messages.sastDay(built.dueAt, { weekday: false });
        const forWhat = built.unitCount > 0 ?
          `${built.unitCount} ${built.unitCount === 1 ? "item" : "items"}` +
            (built.charges.length > 0 ? " plus once-off charges" : "") :
          "once-off charges";
        txn.create(db.collection(COL.notifications).doc(), notificationData(
            client.tenantId, {
              type: NOTIFY.invoiceReady,
              title: "Your invoice is ready",
              body: `${billing.formatZar(built.amount)} for ${forWhat} — ` +
                `due ${due}. Pay online in the app, or by EFT with ` +
                `reference ${built.reference}.`,
              entityType: "invoice",
              entityId: id,
              emailSeparately: true, // with the PDF: onInvoiceCreated
            }, client.primaryUserId));
      }
      return built;
    });

    if (invoice) await recomputeBillingStatus(client.id);
    return invoice;
  }

  /** The tenant's monthly rates, read once per run. */
  async function ratesFor(tenantId, cache) {
    if (!cache.has(tenantId)) {
      const list = await db.collection(COL.priceLists).doc(tenantId).get();
      cache.set(tenantId,
          billing.ratesFrom(list.exists ? list.data() : undefined));
    }
    return cache.get(tenantId);
  }

  /**
   * The first invoice: raised when the client signs for [job] (a pickup),
   * for the units the driver scanned plus the job's once-off charges.
   * @param {string} jobId
   * @param {object} job the job doc as collected
   * @param {Date} now
   */
  async function issueCollectionInvoice(jobId, job, now) {
    if (!job.clientId) return null;
    const clientDoc = await db.collection(COL.clients).doc(job.clientId).get();
    if (!clientDoc.exists) return null;
    const rates = await ratesFor(clientDoc.get("tenantId"), new Map());
    const invoice = await issueDueInvoice(clientDoc, rates, now,
        { id: jobId, scannedUnitIds: job.scannedUnitIds || [] });
    if (invoice) {
      logger.info("Collection invoice issued", { jobId,
        clientId: job.clientId, amount: invoice.amount });
    }
    return invoice;
  }

  /**
   * Renews every client's units whose paid-for month has run out, and
   * sweeps up anything a sign-off left unbilled (dailyInvoices).
   */
  async function runDailyInvoices(now) {
    const clients = await db.collection(COL.clients)
        .where("isDeleted", "==", false)
        .get();

    const rates = new Map();
    const summary = new Map(); // tenantId → { count, total, unpriced, failed }
    for (const clientDoc of clients.docs) {
      const tenantId = clientDoc.get("tenantId");
      const totals = summary.get(tenantId) ||
        { count: 0, total: 0, unpriced: 0, failed: 0 };
      summary.set(tenantId, totals);
      try {
        const invoice = await issueDueInvoice(
            clientDoc, await ratesFor(tenantId, rates), now);
        if (invoice) {
          totals.count++;
          totals.total += invoice.amount;
          totals.unpriced += invoice.unpricedUnitCount;
        }
      } catch (error) {
        // One bad client must not stop everyone else's invoice.
        totals.failed++;
        logger.error("Invoice failed", { clientId: clientDoc.id, error });
      }
    }

    const day = billing.invoiceId("", now).slice(1);
    for (const [tenantId, totals] of summary) {
      if (totals.count === 0 && totals.failed === 0) continue;
      const notes = [];
      if (totals.unpriced > 0) {
        notes.push(`${totals.unpriced} unit${totals.unpriced === 1 ? "" : "s"}` +
          " had no size and were not billed.");
      }
      if (totals.failed > 0) {
        notes.push(`${totals.failed} failed — see the function logs.`);
      }
      await createOnce(
          db.collection(COL.notifications).doc(`invoices-${tenantId}-${day}`),
          notificationData(tenantId, {
            type: NOTIFY.invoiceReady,
            title: "Renewal invoices issued",
            body: [`${totals.count} ` +
              `${totals.count === 1 ? "client" : "clients"} · ` +
              `${billing.formatZar(totals.total)} billed.`, ...notes].join(" "),
            entityType: "invoice",
          }, null));
      logger.info("Daily invoices issued", { tenantId, day, ...totals });
    }
  }

  /** Overdue → pastDue, settled → active (dailyBillingSweep). */
  async function runBillingSweep(now) {
    const clientIds = new Set();
    // Single-field queries only, so no composite index is needed.
    const open = await db.collection(COL.invoices)
        .where("status", "==", "open")
        .get();
    const today = reminders.sastDayBounds(now).key;
    const newlyOverdue = new Map(); // tenantId → { count, total }
    for (const doc of open.docs) {
      const dueAt = doc.get("dueAt");
      if (dueAt && dueAt.toDate() < now) clientIds.add(doc.get("clientId"));
      // Due in two days, or overdue: tell the client — once each.
      const notice = reminders.invoiceNotice(doc.data(), doc.id, now);
      if (!notice) continue;
      try {
        const fresh = await deliverOnce(doc.get("tenantId"), notice.draft,
            `invoice-${notice.kind}-${doc.id}`, doc.get("clientId"));
        if (fresh && notice.kind === "overdue") {
          const tally = newlyOverdue.get(doc.get("tenantId")) ||
            { count: 0, total: 0 };
          tally.count++;
          tally.total += Number(doc.get("amount")) || 0;
          newlyOverdue.set(doc.get("tenantId"), tally);
        }
      } catch (error) {
        logger.error("Invoice notice failed", { invoiceId: doc.id, error });
      }
    }
    for (const [tenantId, { count, total }] of newlyOverdue) {
      await deliverOnce(tenantId, reminders.overdueSummary(count, total),
          `invoices-overdue-${tenantId}-${today}`);
    }
    const pastDue = await db.collection(COL.clients)
        .where("subscriptionStatus", "==", "pastDue")
        .get();
    for (const doc of pastDue.docs) clientIds.add(doc.id);

    for (const clientId of clientIds) {
      try {
        await recomputeBillingStatus(clientId, now);
      } catch (error) {
        logger.error("Billing status sweep failed", { clientId, error });
      }
    }
  }

  /**
   * The evening before (dailyReminders): each client with a job tomorrow,
   * and each driver's run. Fixed ids, so a re-run sends nothing twice.
   */
  async function runReminders(now) {
    const tomorrow = reminders.sastDayBounds(now, 1);
    // A single-field range — no composite index needed.
    const snap = await db.collection(COL.jobs)
        .where("scheduledDate", ">=", Timestamp.fromDate(tomorrow.start))
        .where("scheduledDate", "<", Timestamp.fromDate(tomorrow.end))
        .get();
    const byTenant = new Map();
    for (const doc of snap.docs) {
      const list = byTenant.get(doc.get("tenantId")) || [];
      list.push({ id: doc.id, data: doc.data() });
      byTenant.set(doc.get("tenantId"), list);
    }
    for (const [tenantId, jobs] of byTenant) {
      const settings = await db.collection(COL.tenants).doc(tenantId).get();
      const hours = settings.exists ? settings.data() : {};
      for (const { id, data } of jobs) {
        // A paired supply drop-off is the pickup's first visit: both remind.
        const draft = reminders.clientReminder(data, id, hours);
        if (!draft) continue;
        try {
          await deliverOnce(tenantId, draft,
              `reminder-${id}-${tomorrow.key}`, data.clientId);
        } catch (error) {
          logger.error("Client reminder failed", { jobId: id, error });
        }
      }
      for (const draft of reminders.driverRuns(jobs, hours)) {
        await deliverOnce(tenantId, draft,
            `reminder-driver-${draft.userId}-${tomorrow.key}`);
      }
    }
  }

  return {
    auditEvent,
    notificationData,
    clientUserId,
    createOnce,
    deliver,
    deliverOnce,
    recomputeBillingStatus,
    issueDueInvoice,
    issueCollectionInvoice,
    runDailyInvoices,
    runBillingSweep,
    runReminders,
  };
}

module.exports = { createStore, orderBlock, orderingClient, NOT_FOUND,
  ALREADY_EXISTS };
