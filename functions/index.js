/**
 * StrongBox Cloud Functions (Stage 7).
 *
 *   onJobCreated / onJobUpdated  job events → notifications; a pickup
 *                                signed for → its first invoice and the
 *                                signed contract (PDF, emailed)
 *   onIssueReported              driver issue report → admin notification
 *   onNotificationCreated        notification → FCM push (+ email for clients)
 *   onClientCreated              welcome email
 *   onInvoiceCreated             files the invoice PDF and emails it
 *   onInvoiceUpdated             paid/voided → client status; paid → the
 *                                receipt PDF, emailed
 *   dailyInvoices                06:00 daily: renews units whose paid month
 *                                has run out (the first invoice is raised by
 *                                onJobUpdated when a pickup is signed for)
 *   dailyBillingSweep            overdue invoices → client pastDue; due-soon
 *                                and overdue notices
 *   dailyReminders               17:00: tomorrow's visit to each client, and
 *                                each driver's run
 *   createInvoicePayment         client callable: Paystack checkout for an
 *                                open invoice
 *   paystackWebhook              Paystack → confirmed charge settles the
 *                                invoice
 *   weeklyUnlinkedQrSweep        flags QR labels never attached to a unit
 *   inviteDriver / resendInvite  admin callables: driver login + setup link
 *   onMailCreated                sends each `mail` doc over SMTP (off
 *                                until SMTP is set up — see below)
 *   announcePriceChange          admin callable: preview, or send, notices
 *                                of the new price list to clients with
 *                                items stored at older rates
 *   onPriceNoticeCreated         files the notice PDF, tells the client and
 *                                emails it
 *   bookPickup                   client callable: quote → pickup (+ supply
 *                                drop-off) awaiting confirmation
 *   requestDelivery              client callable: stored units → delivery
 *                                awaiting confirmation
 *   cancelOrder                  client callable: cancel a pickup or
 *                                delivery before the driver starts
 *   amendPickup                  client / driver / admin callable: add,
 *                                remove or re-size a pickup's items before
 *                                the client signs
 *   signContract                 client callable: sign a pickup's storage
 *                                contract on their own phone
 *   requestAccountClosure /      client or admin callables: close an
 *   cancelAccountClosure /       account in 30 days, cancel it, or (admin)
 *   closeAccountNow              close a pending one now
 *   dailyClosureSweep            closes accounts whose date has come;
 *                                purges records past retention
 *
 * Billing is invoice-led: clients pay an invoice online through Paystack
 * (secret PAYSTACK_SECRET_KEY, src/payments.js) or by EFT, which an admin
 * marks paid in the app. Anything that emails writes a doc to `mail`, which
 * onMailCreated sends over SMTP (secret SMTP_URL) — see functions/README.md.
 */
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");
const { getAuth } = require("firebase-admin/auth");
const { getStorage, getDownloadURL } = require("firebase-admin/storage");
const { setGlobalOptions } = require("firebase-functions/v2");
const {
  onDocumentCreated,
  onDocumentUpdated,
} = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onCall, onRequest } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
// Email is off until SMTP is set up — see the email section below.
// const { defineString } = require("firebase-functions/params");
const logger = require("firebase-functions/logger");

const {
  COL,
  NOTIFY,
  TIME_ZONE,
  QR_UNLINKED_DAYS,
} = require("./src/constants");
const billing = require("./src/billing");
const messages = require("./src/messages");
const { createStore, NOT_FOUND } = require("./src/store");
const { createInvites } = require("./src/invites");
const { createBooking } = require("./src/booking");
const { createDelivery } = require("./src/delivery");
const { createOrders } = require("./src/orders");
const { createClosure } = require("./src/closure");
const { createPayments } = require("./src/payments");
const { createAmend } = require("./src/amend");
const { createContract } = require("./src/contract");
const { createFiling } = require("./src/filing");
const { createRepricing } = require("./src/repricing");
const { pushMessage } = require("./src/push");
// const mailer = require("./src/mailer");

initializeApp();
// Firestore is in nam5, so triggers run in us-central1.
setGlobalOptions({ region: "us-central1", maxInstances: 10 });

const db = getFirestore();
const store = createStore(db);
const invites = createInvites(db, getAuth());
const booking = createBooking(db);
const delivery = createDelivery(db);
const repricing = createRepricing(db);
const orders = createOrders(db);
const amend = createAmend(db);
const contract = createContract(db, {
  upload: async (path, bytes) => {
    const file = getStorage().bucket().file(path);
    await file.save(bytes, { contentType: "image/png", resumable: false });
    return getDownloadURL(file);
  },
});
// The bucket is resolved when a purge runs, not at load.
const closure = createClosure(db, getAuth(),
    { deleteFiles: (options) => getStorage().bucket().deleteFiles(options) },
    store);
const { notificationData, createOnce, deliver, recomputeBillingStatus } = store;
// Invoices, receipts and contracts as PDFs in Storage (src/filing.js).
const filing = createFiling(db, {
  save: (path, bytes, contentType) => getStorage().bucket().file(path)
      .save(bytes, { contentType, resumable: false }),
  download: async (path) => (await getStorage().bucket().file(path)
      .download())[0],
}, store);

/** Paystack secret key (sk_test_… / sk_live_…) — see functions/README.md. */
const PAYSTACK_SECRET_KEY = defineSecret("PAYSTACK_SECRET_KEY");
const payments = createPayments(db,
    { secretKey: () => PAYSTACK_SECRET_KEY.value() });


/** FCM errors that mean a token will never work again. */
const DEAD_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/invalid-argument",
]);

// ---------------------------------------------------------- job events

exports.onJobCreated = onDocumentCreated(`${COL.jobs}/{jobId}`,
    async (event) => {
      const job = event.data.data();
      const client = job.clientId ?
        await db.collection(COL.clients).doc(job.clientId).get() :
        null;
      const clientName = client && client.exists ?
        client.get("displayName") :
        "";
      await deliver(job.tenantId,
          messages.jobCreatedMessages(job, event.params.jobId, clientName),
          job.clientId);
    });

exports.onJobUpdated = onDocumentUpdated(`${COL.jobs}/{jobId}`,
    async (event) => {
      const before = event.data.before.data();
      const after = event.data.after.data();
      // The client is told who is coming when the driver sets off.
      let driverName = "";
      if (!before.departedAt && after.departedAt && after.driverId) {
        const driver = await db.collection(COL.users).doc(after.driverId).get();
        driverName = driver.exists ? driver.get("name") || "" : "";
      }
      await deliver(after.tenantId,
          messages.jobUpdatedMessages(before, after, event.params.jobId,
              { driverName }),
          after.clientId);
      // The client has signed for a pickup: what was collected is now in
      // our care, so its first month and the once-off charges fall due.
      // (Missed here, the daily run bills it once it is received.)
      if (after.type === "pickup" && before.status !== "collected" &&
          after.status === "collected") {
        await store.issueCollectionInvoice(event.params.jobId, after,
            new Date());
        // The signed contract: both signatures and when, filed and emailed.
        try {
          await filing.fileContract(event.params.jobId, after);
        } catch (error) {
          logger.error("Contract not filed", { jobId: event.params.jobId,
            error: String(error) });
        }
      }
    });

exports.onIssueReported = onDocumentCreated(`${COL.issueReports}/{reportId}`,
    async (event) => {
      const report = event.data.data();
      const type = String(report.issueType || "other")
          .replace(/([A-Z])/g, " $1").toLowerCase();
      const description = String(report.description || "").slice(0, 140);
      await deliver(report.tenantId, [{
        to: "admins",
        type: NOTIFY.issueReported,
        priority: report.isUrgent ? "high" : "normal",
        title: `${report.isUrgent ? "Urgent: " : ""}Driver reported ${type}`,
        body: description || "Open the alert centre for details.",
        entityType: report.jobId ? "job" : "issue",
        entityId: report.jobId || event.params.reportId,
      }]);
    });

// ------------------------------------------------- push + email fan-out

/** Sends [n] to [user]'s devices and prunes tokens FCM has retired. */
async function push(userRef, user, n, notificationId, route) {
  const tokens = [...new Set(user.fcmTokens || [])];
  if (tokens.length === 0) return;
  const result = await getMessaging().sendEachForMulticast(
      pushMessage(n, { tokens, notificationId, route }));
  const dead = tokens.filter((_, i) => {
    const error = result.responses[i].error;
    return error && DEAD_TOKEN_CODES.has(error.code);
  });
  if (dead.length > 0) {
    await userRef.update({ fcmTokens: FieldValue.arrayRemove(...dead) });
  }
  if (result.failureCount > dead.length) {
    // Failed push is logged, never retried into a duplicate (doc 22).
    logger.warn("Some pushes failed", {
      notificationId, failed: result.failureCount - dead.length,
    });
  }
}

exports.onNotificationCreated = onDocumentCreated(
    `${COL.notifications}/{notificationId}`,
    async (event) => {
      const n = event.data.data();
      const notificationId = event.params.notificationId;
      if (n.isDeleted) return;

      let users;
      if (n.userId) {
        const snap = await db.collection(COL.users).doc(n.userId).get();
        users = snap.exists ? [snap] : [];
      } else {
        const snap = await db.collection(COL.users)
            .where("tenantId", "==", n.tenantId)
            .where("role", "==", "admin")
            .get();
        users = snap.docs;
      }

      // Saved for the in-app inbox, which opens the same place on tap.
      // Broadcasts only ever reach admins.
      if (!n.route) {
        const role = n.userId ?
          (users[0] && users[0].get("role")) || "client" :
          "admin";
        try {
          await event.data.ref.update({ route: messages.routeFor(role, n) });
        } catch (error) {
          if (error.code !== NOT_FOUND) throw error; // removed meanwhile
          return;
        }
      }

      await Promise.all(users.map(async (snap) => {
        const user = snap.data();
        if (user.isDeleted || user.isActive === false) return;
        const route = messages.routeFor(user.role, n);

        const work = [push(snap.ref, user, n, notificationId, route)];
        if (!n.emailSeparately && messages.wantsEmail(user, n.type)) {
          work.push(createOnce(
              db.collection(COL.mail).doc(`notification-${notificationId}`),
              {
                to: user.email,
                message: messages.notificationEmail(n, route),
                tenantId: n.tenantId,
                createdAt: FieldValue.serverTimestamp(),
              }));
        }
        const results = await Promise.allSettled(work);
        for (const r of results) {
          if (r.status === "rejected") {
            logger.error("Notification delivery step failed", {
              notificationId, uid: snap.id, error: String(r.reason),
            });
          }
        }
      }));
    });

exports.onClientCreated = onDocumentCreated(`${COL.clients}/{clientId}`,
    async (event) => {
      const client = event.data.data();
      // Records an admin creates for someone without a login get no welcome.
      if (!client.email || !client.primaryUserId || client.isDeleted) return;
      await createOnce(
          db.collection(COL.mail).doc(`welcome-${event.params.clientId}`),
          {
            to: client.email,
            message: messages.welcomeEmail(client),
            tenantId: client.tenantId,
            createdAt: FieldValue.serverTimestamp(),
          });
    });

// ------------------------------------------------------------- billing

exports.onInvoiceCreated = onDocumentCreated(`${COL.invoices}/{invoiceId}`,
    async (event) => {
      await filing.fileInvoice(event.params.invoiceId, event.data.data());
    });

exports.onInvoiceUpdated = onDocumentUpdated(`${COL.invoices}/{invoiceId}`,
    async (event) => {
      const before = event.data.before.data();
      const after = event.data.after.data();
      if (before.status === after.status) return;

      await recomputeBillingStatus(after.clientId);
      if (after.status === "paid") {
        const drafts = [{
          to: "client",
          type: NOTIFY.invoicePaid,
          title: "Payment received — thank you",
          body: `${billing.formatZar(after.amount)} for ` +
            `${after.description} (${after.reference}).`,
          entityType: "invoice",
          entityId: event.params.invoiceId,
          emailSeparately: true, // the receipt email, below
        }];
        // Paid online: ops didn't record it themselves, so tell them.
        if (after.paidBy === "paystack") {
          const client = await db.collection(COL.clients)
              .doc(after.clientId).get();
          const name = client.exists ? client.get("displayName") || "" : "";
          drafts.push({
            to: "admins",
            type: NOTIFY.paymentReceived,
            title: `${billing.formatZar(after.amount)} paid online`,
            body: [name, after.reference, after.paymentNote]
                .filter(Boolean).join(" · "),
            entityType: "client",
            entityId: after.clientId,
          });
        }
        await deliver(after.tenantId, drafts, after.clientId);
        await filing.fileReceipt(event.params.invoiceId, after);
      }
    });

exports.dailyInvoices = onSchedule({
  schedule: "0 6 * * *",
  timeZone: TIME_ZONE,
  timeoutSeconds: 540,
  memory: "512MiB",
}, async () => {
  await store.runDailyInvoices(new Date());
});

exports.dailyReminders = onSchedule({
  schedule: "0 17 * * *",
  timeZone: TIME_ZONE,
  timeoutSeconds: 300,
}, async () => {
  await store.runReminders(new Date());
});

exports.dailyBillingSweep = onSchedule({
  schedule: "0 7 * * *",
  timeZone: TIME_ZONE,
}, async () => {
  await store.runBillingSweep(new Date());
});

// ------------------------------------------------------ online payments
// See src/payments.js. The webhook is public — Paystack calls it — and
// trusts nothing but Paystack's signature and its own verify call.

exports.createInvoicePayment = onCall({ secrets: [PAYSTACK_SECRET_KEY] },
    (request) => payments.createInvoicePayment(request));

exports.paystackWebhook = onRequest({
  secrets: [PAYSTACK_SECRET_KEY],
  invoker: "public",
}, (req, res) => payments.handleWebhook(req, res));

// ------------------------------------------------------------------ QR

exports.weeklyUnlinkedQrSweep = onSchedule({
  schedule: "0 7 * * 1",
  timeZone: TIME_ZONE,
}, async () => {
  const cutoff = Date.now() - QR_UNLINKED_DAYS * 24 * 60 * 60 * 1000;
  const snap = await db.collection(COL.qrCodes)
      .where("isLinked", "==", false)
      .get();
  const byTenant = new Map();
  for (const doc of snap.docs) {
    const createdAt = doc.get("createdAt");
    if (!createdAt || createdAt.toMillis() > cutoff) continue;
    const tenantId = doc.get("tenantId");
    byTenant.set(tenantId, (byTenant.get(tenantId) || 0) + 1);
  }

  const week = billing.billingPeriod(new Date()).key +
    `-${new Date().getUTCDate()}`;
  for (const [tenantId, count] of byTenant) {
    logger.info("Unlinked QR codes", { tenantId, count });
    await createOnce(
        db.collection(COL.notifications).doc(`qr-unlinked-${tenantId}-${week}`),
        notificationData(tenantId, {
          type: NOTIFY.qrUnlinkedAlert,
          title: `${count} QR label${count === 1 ? "" : "s"} unused for ` +
            `${QR_UNLINKED_DAYS}+ days`,
          body: "Printed labels that were never attached to a unit. " +
            "Use them up or reprint in QR Management.",
          entityType: "qr",
        }, null));
  }
});

// ------------------------------------------------- price changes

exports.announcePriceChange = onCall({ timeoutSeconds: 300 }, (request) =>
  repricing.announcePriceChange(request));

exports.onPriceNoticeCreated = onDocumentCreated(
    `${COL.priceNotices}/{noticeId}`, async (event) => {
      await filing.filePriceNotice(event.params.noticeId, event.data.data());
    });

// -------------------------------------------------------------- invites

exports.inviteDriver = onCall((request) => invites.inviteDriver(request));
exports.resendInvite = onCall((request) => invites.resendInvite(request));

// -------------------------------------------------------------- booking

exports.bookPickup = onCall((request) => booking.bookPickup(request));
exports.requestDelivery = onCall((request) =>
  delivery.requestDelivery(request));
exports.cancelOrder = onCall((request) => orders.cancelOrder(request));
exports.amendPickup = onCall((request) => amend.amendPickup(request));
exports.signContract = onCall((request) => contract.signContract(request));

// ------------------------------------------------------ account closure
// See src/closure.js: what is cleared at closing, what is kept and for how
// long, and what blocks a closure.

exports.requestAccountClosure = onCall((request) =>
  closure.requestAccountClosure(request));
exports.cancelAccountClosure = onCall((request) =>
  closure.cancelAccountClosure(request));
exports.closeAccountNow = onCall({ timeoutSeconds: 300 }, (request) =>
  closure.closeAccountNow(request));

exports.dailyClosureSweep = onSchedule({
  schedule: "30 7 * * *",
  timeZone: TIME_ZONE,
  timeoutSeconds: 540,
}, async () => {
  await closure.runClosureSweep(new Date());
});

// ---------------------------------------------------------------- email
// Off until SMTP is set up. Declaring the SMTP_URL secret blocks every
// functions deploy until that secret exists, so it's commented out. Until
// then `mail` docs queue unsent. To switch on: uncomment this section and
// the `params` / `mailer` requires at the top, then follow
// docs/EMAIL_SETUP.md (set SMTP_URL, deploy).

// /** SMTP connection, e.g. smtps://user:password@smtp-relay.brevo.com:465. */
// const SMTP_URL = defineSecret("SMTP_URL");
// const MAIL_FROM = defineString("MAIL_FROM", {
//   default: "StrongBox <info@strongbox.co.za>",
//   description: "From address — must be a sender your SMTP provider allows",
// });
// const MAIL_REPLY_TO = defineString("MAIL_REPLY_TO", {
//   default: "info@strongbox.co.za",
// });
//
// let transport;
// let transportUrl;
//
// exports.onMailCreated = onDocumentCreated({
//   document: `${COL.mail}/{mailId}`,
//   secrets: [SMTP_URL],
// }, async (event) => {
//   const mail = event.data.data();
//   if (mail.delivery) return; // already handled (event redelivered)
//
//   const url = SMTP_URL.value();
//   if (url !== transportUrl) {
//     transport = mailer.transportFor(url);
//     transportUrl = url;
//   }
//   const startTime = FieldValue.serverTimestamp();
//   const result = await mailer.sendMail(mail, {
//     transport,
//     from: MAIL_FROM.value(),
//     replyTo: MAIL_REPLY_TO.value(),
//     // PDFs attached by src/filing.js, read from Storage.
//     download: async (path) =>
//       (await getStorage().bucket().file(path).download())[0],
//   });
//   if (result.state === "ERROR") {
//     logger.error("Email not sent", { mailId: event.params.mailId,
//       error: result.error });
//   }
//   try {
//     await event.data.ref.update({
//       delivery: {
//         ...result,
//         attempts: 1,
//         startTime,
//         endTime: FieldValue.serverTimestamp(),
//       },
//     });
//   } catch (error) {
//     if (error.code !== NOT_FOUND) throw error; // doc removed meanwhile
//   }
// });
